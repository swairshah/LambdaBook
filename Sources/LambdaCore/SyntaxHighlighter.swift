import Foundation

/// Monochrome / restrained syntax tokenizer for Scheme, Racket, Elixir, and Scala 3.
public enum SyntaxHighlighter {
    public enum TokenKind: Equatable, Sendable {
        case plain
        case keyword
        case string
        case number
        case comment
        case symbol
    }

    public struct Token: Equatable, Sendable {
        public let text: String
        public let kind: TokenKind
    }

    private static let lispKeywords: Set<String> = [
        "define", "lambda", "λ", "let", "let*", "letrec", "if", "cond", "else", "begin",
        "quote", "and", "or", "not", "set!", "require", "provide", "struct", "match",
        "delay", "force", "reset", "shift", "call/cc", "module", "#lang", "racket"
    ]

    private static let elixirKeywords: Set<String> = [
        "def", "defp", "defmodule", "defstruct", "defprotocol", "defimpl", "do", "end",
        "fn", "case", "cond", "with", "if", "else", "unless", "when", "receive", "after",
        "spawn", "send", "use", "import", "alias", "require", "true", "false", "nil", "and", "or", "not", "in"
    ]

    private static let scalaKeywords: Set<String> = [
        "def", "val", "var", "lazy", "type", "enum", "case", "class", "trait", "object",
        "extends", "with", "match", "if", "then", "else", "for", "yield", "given", "using",
        "extension", "opaque", "sealed", "final", "abstract", "override", "import", "package",
        "return", "throw", "try", "catch", "true", "false", "null", "new", "derives", "transparent", "inline"
    ]

    public static func tokenize(_ code: String, language: String?) -> [Token] {
        let lang = (language ?? "").lowercased()
        let isLisp = lang == "scheme" || lang == "scm" || lang == "racket" || lang == "rkt" || lang == "lisp"
        let isElixir = lang == "elixir" || lang == "ex" || lang == "exs"
        let isScala = lang == "scala" || lang == "sc"

        let keywords: Set<String>
        if isLisp { keywords = lispKeywords }
        else if isElixir { keywords = elixirKeywords }
        else if isScala { keywords = scalaKeywords }
        else { keywords = [] }

        var tokens: [Token] = []
        let chars = Array(code)
        let n = chars.count
        var i = 0

        while i < n {
            let c = chars[i]

            // Comments
            if (isLisp && c == ";") || (isElixir && c == "#") || (isScala && c == "/" && i + 1 < n && chars[i + 1] == "/") {
                let start = i
                while i < n && chars[i] != "\n" { i += 1 }
                tokens.append(Token(text: String(chars[start..<i]), kind: .comment))
                continue
            }

            // Strings
            if c == "\"" {
                let start = i
                i += 1
                while i < n && chars[i] != "\"" {
                    if chars[i] == "\\" && i + 1 < n { i += 2 } else { i += 1 }
                }
                if i < n { i += 1 }
                tokens.append(Token(text: String(chars[start..<i]), kind: .string))
                continue
            }

            // Elixir atoms :foo
            if isElixir && c == ":" && i + 1 < n && (chars[i + 1].isLetter || chars[i + 1] == "_") {
                let start = i
                i += 1
                while i < n && (chars[i].isLetter || chars[i].isNumber || chars[i] == "_" || chars[i] == "?") { i += 1 }
                tokens.append(Token(text: String(chars[start..<i]), kind: .symbol))
                continue
            }

            // Numbers
            if c.isNumber && (i == 0 || !chars[i - 1].isLetter) {
                let start = i
                while i < n && (chars[i].isNumber || chars[i] == ".") { i += 1 }
                tokens.append(Token(text: String(chars[start..<i]), kind: .number))
                continue
            }

            // Words / identifiers
            if c.isLetter || c == "_" || c == "#" || c == "λ" {
                let start = i
                i += 1
                while i < n && (chars[i].isLetter || chars[i].isNumber || chars[i] == "_" || chars[i] == "#" ||
                                (isLisp && (chars[i] == "-" || chars[i] == "?" || chars[i] == "!" || chars[i] == "*" || chars[i] == "/"))) {
                    i += 1
                }
                let word = String(chars[start..<i])
                tokens.append(Token(text: word, kind: keywords.contains(word) ? .keyword : .plain))
                continue
            }

            // Plain punctuation / whitespace
            let start = i
            i += 1
            while i < n {
                let ch = chars[i]
                if ch.isLetter || ch.isNumber || ch == "_" || ch == "\"" || ch == ";" || ch == "#" || ch == "/" || ch == ":" || ch == "λ" {
                    break
                }
                i += 1
            }
            tokens.append(Token(text: String(chars[start..<i]), kind: .plain))
        }
        return tokens
    }
}
