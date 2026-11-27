import Foundation

/// A clean, self-contained, tail-call-optimized Scheme / Lisp evaluator written in Swift.
/// Powers instant in-process REPL evaluation and exercises for the Lambda Calculus & S-Functions chapters,
/// without requiring any external process startup.
public enum SchemeValue: Equatable, CustomStringConvertible, @unchecked Sendable {
    case nilVal
    case bool(Bool)
    case number(Double)
    case string(String)
    case symbol(String)
    case pair(Box<SchemeValue>, Box<SchemeValue>)
    case builtin(String, @Sendable ([SchemeValue]) throws -> SchemeValue)
    case closure(params: [String], restParam: String?, body: [SchemeValue], env: SchemeEnv)
    case void

    public static func == (lhs: SchemeValue, rhs: SchemeValue) -> Bool {
        switch (lhs, rhs) {
        case (.nilVal, .nilVal), (.void, .void): true
        case (.bool(let a), .bool(let b)): a == b
        case (.number(let a), .number(let b)): a == b
        case (.string(let a), .string(let b)): a == b
        case (.symbol(let a), .symbol(let b)): a == b
        case (.pair(let a1, let d1), .pair(let a2, let d2)): a1.value == a2.value && d1.value == d2.value
        case (.builtin(let n1, _), .builtin(let n2, _)): n1 == n2
        default: false
        }
    }

    public var isTruthy: Bool {
        if case .bool(false) = self { return false }
        return true
    }

    public var description: String {
        switch self {
        case .nilVal: return "()"
        case .bool(let b): return b ? "#t" : "#f"
        case .number(let n):
            if n.rounded() == n && abs(n) < 1e15 {
                return String(Int64(n))
            }
            return String(n)
        case .string(let s): return "\"\(s)\""
        case .symbol(let s): return s
        case .builtin(let name, _): return "#<procedure:\(name)>"
        case .closure: return "#<procedure>"
        case .void: return ""
        case .pair:
            var items: [String] = []
            var cur: SchemeValue = self
            while case .pair(let car, let cdr) = cur {
                items.append(car.value.description)
                cur = cdr.value
            }
            if case .nilVal = cur {
                return "(\(items.joined(separator: " ")))"
            } else {
                return "(\(items.joined(separator: " ")) . \(cur.description))"
            }
        }
    }

    public static func list(_ elements: [SchemeValue]) -> SchemeValue {
        elements.reversed().reduce(.nilVal) { acc, item in
            .pair(Box(item), Box(acc))
        }
    }

    public func toArray() -> [SchemeValue]? {
        var result: [SchemeValue] = []
        var cur = self
        while case .pair(let car, let cdr) = cur {
            result.append(car.value)
            cur = cdr.value
        }
        guard case .nilVal = cur else { return nil }
        return result
    }
}

public final class Box<T>: @unchecked Sendable {
    public var value: T
    public init(_ value: T) { self.value = value }
}

public enum SchemeError: Error, CustomStringConvertible, Sendable {
    case syntax(String)
    case runtime(String)
    case stepLimitExceeded

    public var description: String {
        switch self {
        case .syntax(let m): "Syntax error: \(m)"
        case .runtime(let m): "Runtime error: \(m)"
        case .stepLimitExceeded: "Evaluation exceeded step limit (possible infinite recursion)"
        }
    }
}

public final class SchemeEnv: @unchecked Sendable {
    private var bindings: [String: SchemeValue]
    private let parent: SchemeEnv?

    public init(bindings: [String: SchemeValue] = [:], parent: SchemeEnv? = nil) {
        self.bindings = bindings
        self.parent = parent
    }

    public func lookup(_ name: String) -> SchemeValue? {
        if let v = bindings[name] { return v }
        return parent?.lookup(name)
    }

    public func define(_ name: String, value: SchemeValue) {
        bindings[name] = value
    }

    public func set(_ name: String, value: SchemeValue) throws {
        if bindings[name] != nil {
            bindings[name] = value
        } else if let parent {
            try parent.set(name, value: value)
        } else {
            throw SchemeError.runtime("Unbound variable: \(name)")
        }
    }
}

public final class SchemeEvaluator: @unchecked Sendable {
    public let globalEnv: SchemeEnv
    public private(set) var outputBuffer: [String] = []
    private let maxSteps = 200_000

    public init() {
        self.globalEnv = SchemeEnv()
        installBuiltins()
    }

    public func reset() {
        outputBuffer.removeAll()
        installBuiltins()
    }

    public func evalProgram(_ source: String) throws -> (value: SchemeValue, output: String) {
        outputBuffer.removeAll()
        let exprs = try parseAll(source)
        var last: SchemeValue = .void
        var steps = 0
        for expr in exprs {
            last = try eval(expr, env: globalEnv, steps: &steps)
        }
        return (last, outputBuffer.joined())
    }

    // MARK: - Parser

    private enum Token {
        case lparen, rparen, quote, dot
        case string(String)
        case atom(String)
    }

    private func tokenize(_ source: String) throws -> [Token] {
        var tokens: [Token] = []
        let chars = Array(source)
        var i = 0
        let n = chars.count

        while i < n {
            let c = chars[i]
            if c.isWhitespace {
                i += 1
            } else if c == ";" {
                while i < n && chars[i] != "\n" { i += 1 }
            } else if c == "(" || c == "[" {
                tokens.append(.lparen); i += 1
            } else if c == ")" || c == "]" {
                tokens.append(.rparen); i += 1
            } else if c == "'" {
                tokens.append(.quote); i += 1
            } else if c == "\"" {
                i += 1
                var s = ""
                while i < n && chars[i] != "\"" {
                    if chars[i] == "\\" && i + 1 < n {
                        i += 1
                        switch chars[i] {
                        case "n": s.append("\n")
                        case "t": s.append("\t")
                        default: s.append(chars[i])
                        }
                    } else {
                        s.append(chars[i])
                    }
                    i += 1
                }
                guard i < n else { throw SchemeError.syntax("Unterminated string literal") }
                i += 1
                tokens.append(.string(s))
            } else {
                var atom = ""
                while i < n && !chars[i].isWhitespace && chars[i] != "(" && chars[i] != ")" && chars[i] != "[" && chars[i] != "]" && chars[i] != ";" {
                    atom.append(chars[i])
                    i += 1
                }
                if atom == "." {
                    tokens.append(.dot)
                } else {
                    tokens.append(.atom(atom))
                }
            }
        }
        return tokens
    }

    private func parseAll(_ source: String) throws -> [SchemeValue] {
        let tokens = try tokenize(source)
        var idx = 0
        var exprs: [SchemeValue] = []
        while idx < tokens.count {
            exprs.append(try parseExpr(tokens, &idx))
        }
        return exprs
    }

    private func parseExpr(_ tokens: [Token], _ idx: inout Int) throws -> SchemeValue {
        guard idx < tokens.count else { throw SchemeError.syntax("Unexpected end of input") }
        let tok = tokens[idx]
        idx += 1
        switch tok {
        case .rparen:
            throw SchemeError.syntax("Unexpected ')'")
        case .dot:
            throw SchemeError.syntax("Unexpected '.'")
        case .quote:
            let inner = try parseExpr(tokens, &idx)
            return .list([.symbol("quote"), inner])
        case .string(let s):
            return .string(s)
        case .atom(let a):
            if a == "#t" || a == "true" { return .bool(true) }
            if a == "#f" || a == "false" { return .bool(false) }
            if a == "nil" { return .nilVal }
            if let num = Double(a) { return .number(num) }
            return .symbol(a)
        case .lparen:
            var elements: [SchemeValue] = []
            while idx < tokens.count {
                if case .rparen = tokens[idx] {
                    idx += 1
                    return .list(elements)
                }
                if case .dot = tokens[idx] {
                    idx += 1
                    let tail = try parseExpr(tokens, &idx)
                    guard idx < tokens.count, case .rparen = tokens[idx] else {
                        throw SchemeError.syntax("Expected ')' after dotted pair")
                    }
                    idx += 1
                    return elements.reversed().reduce(tail) { acc, item in
                        .pair(Box(item), Box(acc))
                    }
                }
                elements.append(try parseExpr(tokens, &idx))
            }
            throw SchemeError.syntax("Unclosed '('")
        }
    }

    // MARK: - Evaluator (with TCO loop)

    private func eval(_ initialExpr: SchemeValue, env initialEnv: SchemeEnv, steps: inout Int) throws -> SchemeValue {
        var expr = initialExpr
        var env = initialEnv

        while true {
            steps += 1
            if steps > maxSteps { throw SchemeError.stepLimitExceeded }

            switch expr {
            case .nilVal, .bool, .number, .string, .builtin, .closure, .void:
                return expr
            case .symbol(let name):
                guard let val = env.lookup(name) else {
                    throw SchemeError.runtime("Unbound symbol: \(name)")
                }
                return val
            case .pair:
                guard let list = expr.toArray(), let head = list.first else {
                    throw SchemeError.syntax("Improper list in application")
                }
                if case .symbol(let op) = head {
                    switch op {
                    case "quote":
                        guard list.count == 2 else { throw SchemeError.syntax("quote takes 1 argument") }
                        return list[1]

                    case "if":
                        guard list.count == 3 || list.count == 4 else { throw SchemeError.syntax("if takes 2 or 3 arguments") }
                        let cond = try eval(list[1], env: env, steps: &steps)
                        if cond.isTruthy {
                            expr = list[2]
                        } else if list.count == 4 {
                            expr = list[3]
                        } else {
                            return .void
                        }
                        continue

                    case "cond":
                        var matched = false
                        for clause in list.dropFirst() {
                            guard let parts = clause.toArray(), parts.count >= 2 else {
                                throw SchemeError.syntax("Invalid cond clause")
                            }
                            if case .symbol("else") = parts[0] {
                                expr = parts.count == 2 ? parts[1] : .list([.symbol("begin")] + Array(parts.dropFirst()))
                                matched = true
                                break
                            }
                            let test = try eval(parts[0], env: env, steps: &steps)
                            if test.isTruthy {
                                expr = parts.count == 2 ? parts[1] : .list([.symbol("begin")] + Array(parts.dropFirst()))
                                matched = true
                                break
                            }
                        }
                        if matched { continue }
                        return .void

                    case "and":
                        if list.count == 1 { return .bool(true) }
                        for item in list.dropFirst().dropLast() {
                            let v = try eval(item, env: env, steps: &steps)
                            if !v.isTruthy { return .bool(false) }
                        }
                        expr = list.last!
                        continue

                    case "or":
                        if list.count == 1 { return .bool(false) }
                        for item in list.dropFirst().dropLast() {
                            let v = try eval(item, env: env, steps: &steps)
                            if v.isTruthy { return v }
                        }
                        expr = list.last!
                        continue

                    case "begin":
                        guard list.count >= 2 else { return .void }
                        for item in list.dropFirst().dropLast() {
                            _ = try eval(item, env: env, steps: &steps)
                        }
                        expr = list.last!
                        continue

                    case "define":
                        guard list.count >= 3 else { throw SchemeError.syntax("Invalid define") }
                        if case .symbol(let name) = list[1] {
                            let val = try eval(list[2], env: env, steps: &steps)
                            env.define(name, value: val)
                            return .void
                        } else if case .pair(let fnNameBox, let paramsBox) = list[1],
                                  case .symbol(let fnName) = fnNameBox.value {
                            let (params, rest) = try extractParams(paramsBox.value)
                            let body = Array(list.dropFirst(2))
                            let fn = SchemeValue.closure(params: params, restParam: rest, body: body, env: env)
                            env.define(fnName, value: fn)
                            return .void
                        }
                        throw SchemeError.syntax("Invalid define form")

                    case "set!":
                        guard list.count == 3, case .symbol(let name) = list[1] else {
                            throw SchemeError.syntax("Invalid set!")
                        }
                        let val = try eval(list[2], env: env, steps: &steps)
                        try env.set(name, value: val)
                        return .void

                    case "lambda", "λ":
                        guard list.count >= 3 else { throw SchemeError.syntax("Invalid lambda") }
                        let (params, rest) = try extractParams(list[1])
                        return .closure(params: params, restParam: rest, body: Array(list.dropFirst(2)), env: env)

                    case "let", "let*":
                        guard list.count >= 3, let bindings = list[1].toArray() else {
                            throw SchemeError.syntax("Invalid \(op)")
                        }
                        let newEnv = SchemeEnv(parent: env)
                        for b in bindings {
                            guard let pair = b.toArray(), pair.count == 2, case .symbol(let name) = pair[0] else {
                                throw SchemeError.syntax("Invalid binding in \(op)")
                            }
                            let val = try eval(pair[1], env: op == "let*" ? newEnv : env, steps: &steps)
                            newEnv.define(name, value: val)
                        }
                        let body = Array(list.dropFirst(2))
                        for item in body.dropLast() {
                            _ = try eval(item, env: newEnv, steps: &steps)
                        }
                        expr = body.last!
                        env = newEnv
                        continue

                    default:
                        break
                    }
                }

                // Function application
                let fn = try eval(head, env: env, steps: &steps)
                let args = try list.dropFirst().map { try eval($0, env: env, steps: &steps) }

                switch fn {
                case .builtin(_, let impl):
                    return try impl(args)
                case .closure(let params, let rest, let body, let closureEnv):
                    let callEnv = SchemeEnv(parent: closureEnv)
                    if let rest {
                        guard args.count >= params.count else {
                            throw SchemeError.runtime("Expected at least \(params.count) arguments, got \(args.count)")
                        }
                        for (p, a) in zip(params, args) { callEnv.define(p, value: a) }
                        callEnv.define(rest, value: .list(Array(args.dropFirst(params.count))))
                    } else {
                        guard args.count == params.count else {
                            throw SchemeError.runtime("Expected \(params.count) arguments, got \(args.count)")
                        }
                        for (p, a) in zip(params, args) { callEnv.define(p, value: a) }
                    }
                    for item in body.dropLast() {
                        _ = try eval(item, env: callEnv, steps: &steps)
                    }
                    expr = body.last!
                    env = callEnv
                    continue
                default:
                    throw SchemeError.runtime("Attempted to call non-procedure: \(fn)")
                }
            }
        }
    }

    private func extractParams(_ val: SchemeValue) throws -> ([String], String?) {
        if case .nilVal = val { return ([], nil) }
        if case .symbol(let s) = val { return ([], s) }
        var params: [String] = []
        var cur = val
        while case .pair(let car, let cdr) = cur {
            guard case .symbol(let s) = car.value else {
                throw SchemeError.syntax("Parameter must be a symbol")
            }
            params.append(s)
            cur = cdr.value
        }
        if case .nilVal = cur { return (params, nil) }
        if case .symbol(let rest) = cur { return (params, rest) }
        throw SchemeError.syntax("Invalid parameter list")
    }

    // MARK: - Builtins

    private func installBuiltins() {
        @Sendable func num(_ v: SchemeValue) throws -> Double {
            guard case .number(let n) = v else { throw SchemeError.runtime("Expected number, got \(v)") }
            return n
        }

        globalEnv.define("+", value: .builtin("+") { args in
            .number(try args.reduce(0.0) { $0 + (try num($1)) })
        })
        globalEnv.define("*", value: .builtin("*") { args in
            .number(try args.reduce(1.0) { $0 * (try num($1)) })
        })
        globalEnv.define("-", value: .builtin("-") { args in
            guard let first = args.first else { throw SchemeError.runtime("- requires at least 1 argument") }
            if args.count == 1 { return .number(-(try num(first))) }
            return .number(try args.dropFirst().reduce(try num(first)) { $0 - (try num($1)) })
        })
        globalEnv.define("/", value: .builtin("/") { args in
            guard args.count >= 2 else { throw SchemeError.runtime("/ requires at least 2 arguments") }
            return .number(try args.dropFirst().reduce(try num(args[0])) { acc, v in
                let d = try num(v)
                guard d != 0 else { throw SchemeError.runtime("Division by zero") }
                return acc / d
            })
        })
        globalEnv.define("modulo", value: .builtin("modulo") { args in
            guard args.count == 2 else { throw SchemeError.runtime("modulo takes 2 arguments") }
            return .number(Double(Int64(try num(args[0])) % Int64(try num(args[1]))))
        })
        globalEnv.define("=", value: .builtin("=") { args in
            guard args.count == 2 else { throw SchemeError.runtime("= takes 2 arguments") }
            return .bool(try num(args[0]) == num(args[1]))
        })
        globalEnv.define("<", value: .builtin("<") { args in
            guard args.count == 2 else { throw SchemeError.runtime("< takes 2 arguments") }
            return .bool(try num(args[0]) < num(args[1]))
        })
        globalEnv.define(">", value: .builtin(">") { args in
            guard args.count == 2 else { throw SchemeError.runtime("> takes 2 arguments") }
            return .bool(try num(args[0]) > num(args[1]))
        })
        globalEnv.define("<=", value: .builtin("<=") { args in
            guard args.count == 2 else { throw SchemeError.runtime("<= takes 2 arguments") }
            return .bool(try num(args[0]) <= num(args[1]))
        })
        globalEnv.define(">=", value: .builtin(">=") { args in
            guard args.count == 2 else { throw SchemeError.runtime(">= takes 2 arguments") }
            return .bool(try num(args[0]) >= num(args[1]))
        })
        globalEnv.define("not", value: .builtin("not") { args in
            guard args.count == 1 else { throw SchemeError.runtime("not takes 1 argument") }
            return .bool(!args[0].isTruthy)
        })

        // McCarthy's 7 primitives: cons, car, cdr, atom?, eq?
        globalEnv.define("cons", value: .builtin("cons") { args in
            guard args.count == 2 else { throw SchemeError.runtime("cons takes 2 arguments") }
            return .pair(Box(args[0]), Box(args[1]))
        })
        globalEnv.define("car", value: .builtin("car") { args in
            guard args.count == 1, case .pair(let a, _) = args[0] else {
                throw SchemeError.runtime("car expects a non-empty pair")
            }
            return a.value
        })
        globalEnv.define("cdr", value: .builtin("cdr") { args in
            guard args.count == 1, case .pair(_, let d) = args[0] else {
                throw SchemeError.runtime("cdr expects a non-empty pair")
            }
            return d.value
        })
        globalEnv.define("list", value: .builtin("list") { args in .list(args) })
        globalEnv.define("null?", value: .builtin("null?") { args in
            guard args.count == 1 else { throw SchemeError.runtime("null? takes 1 argument") }
            return .bool(args[0] == .nilVal)
        })
        globalEnv.define("pair?", value: .builtin("pair?") { args in
            guard args.count == 1 else { throw SchemeError.runtime("pair? takes 1 argument") }
            if case .pair = args[0] { return .bool(true) }
            return .bool(false)
        })
        globalEnv.define("atom?", value: .builtin("atom?") { args in
            guard args.count == 1 else { throw SchemeError.runtime("atom? takes 1 argument") }
            if case .pair = args[0] { return .bool(false) }
            return .bool(true)
        })
        globalEnv.define("eq?", value: .builtin("eq?") { args in
            guard args.count == 2 else { throw SchemeError.runtime("eq? takes 2 arguments") }
            return .bool(args[0] == args[1])
        })
        globalEnv.define("equal?", value: .builtin("equal?") { args in
            guard args.count == 2 else { throw SchemeError.runtime("equal? takes 2 arguments") }
            return .bool(args[0] == args[1])
        })
        globalEnv.define("length", value: .builtin("length") { args in
            guard args.count == 1, let arr = args[0].toArray() else {
                throw SchemeError.runtime("length expects a proper list")
            }
            return .number(Double(arr.count))
        })
        globalEnv.define("append", value: .builtin("append") { args in
            var all: [SchemeValue] = []
            for arg in args {
                guard let arr = arg.toArray() else { throw SchemeError.runtime("append expects lists") }
                all.append(contentsOf: arr)
            }
            return .list(all)
        })
        globalEnv.define("display", value: .builtin("display") { [weak self] args in
            guard args.count == 1 else { throw SchemeError.runtime("display takes 1 argument") }
            if case .string(let s) = args[0] {
                self?.outputBuffer.append(s)
            } else {
                self?.outputBuffer.append(args[0].description)
            }
            return .void
        })
        globalEnv.define("newline", value: .builtin("newline") { [weak self] _ in
            self?.outputBuffer.append("\n")
            return .void
        })
        globalEnv.define("displayln", value: .builtin("displayln") { [weak self] args in
            guard args.count == 1 else { throw SchemeError.runtime("displayln takes 1 argument") }
            let text: String
            if case .string(let s) = args[0] { text = s } else { text = args[0].description }
            self?.outputBuffer.append(text + "\n")
            return .void
        })

        // Standard prelude in Scheme itself
        let prelude = """
        (define (cadr x) (car (cdr x)))
        (define (caddr x) (car (cdr (cdr x))))
        (define (cddr x) (cdr (cdr x)))
        (define (caar x) (car (car x)))
        (define (cdar x) (cdr (car x)))
        (define (map f xs)
          (if (null? xs) '() (cons (f (car xs)) (map f (cdr xs)))))
        (define (filter pred xs)
          (cond ((null? xs) '())
                ((pred (car xs)) (cons (car xs) (filter pred (cdr xs))))
                (else (filter pred (cdr xs)))))
        (define (foldl f acc xs)
          (if (null? xs) acc (foldl f (f acc (car xs)) (cdr xs))))
        (define (foldr f acc xs)
          (if (null? xs) acc (f (car xs) (foldr f acc (cdr xs)))))
        (define (compose f g) (lambda (x) (f (g x))))
        (define (identity x) x)
        (define (zero? n) (= n 0))
        (define (even? n) (= (modulo n 2) 0))
        (define (odd? n) (not (even? n)))
        """
        _ = try? evalProgram(prelude)
    }
}
