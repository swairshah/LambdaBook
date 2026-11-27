import Foundation

public struct CompletionItem: Identifiable, Hashable, Sendable {
    public var id: String { "\(kind.rawValue):\(label)" }
    public let label: String
    public let detail: String
    public let kind: Kind

    public enum Kind: String, Sendable {
        case keyword = "kw"
        case builtin = "fn"
        case symbol = "sym"
        case type = "type"
    }
}

/// Fast, zero-latency autocomplete engine combining language keywords/builtins with
/// symbols scraped live from every file in the current project workspace.
public enum CodeCompletion {
    public static func suggest(
        prefix: String,
        language: ProgrammingLanguage,
        workspaceSources: [String]
    ) -> [CompletionItem] {
        let lowerPrefix = prefix.lowercased()
        var seen = Set<String>()
        var results: [CompletionItem] = []

        func add(_ label: String, detail: String, kind: CompletionItem.Kind) {
            guard !seen.contains(label) else { return }
            if !lowerPrefix.isEmpty && !label.lowercased().hasPrefix(lowerPrefix) { return }
            if label == prefix { return }
            seen.insert(label)
            results.append(CompletionItem(label: label, detail: detail, kind: kind))
        }

        // 1. Project symbols first (highest relevance)
        for source in workspaceSources {
            for sym in extractSymbols(from: source, language: language) {
                add(sym.label, detail: sym.detail, kind: sym.kind)
            }
        }

        // 2. Language builtins & keywords
        for item in standardItems(for: language) {
            add(item.label, detail: item.detail, kind: item.kind)
        }

        return Array(results.sorted { a, b in
            if a.kind == .symbol && b.kind != .symbol { return true }
            if a.kind != .symbol && b.kind == .symbol { return false }
            return a.label.count < b.label.count || (a.label.count == b.label.count && a.label < b.label)
        }.prefix(12))
    }

    private static func extractSymbols(from source: String, language: ProgrammingLanguage) -> [CompletionItem] {
        var out: [CompletionItem] = []
        let lines = source.components(separatedBy: "\n")

        switch language {
        case .scheme, .racket:
            let pattern = #"\(define\s+\(?([A-Za-z0-9_\-\?\!\*/+=<>]+)"#
            if let regex = try? NSRegularExpression(pattern: pattern) {
                for line in lines {
                    let ns = line as NSString
                    for m in regex.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                        let name = ns.substring(with: m.range(at: 1))
                        out.append(CompletionItem(label: name, detail: "define", kind: .symbol))
                    }
                }
            }
        case .elixir:
            let modPattern = #"defmodule\s+([A-Z][A-Za-z0-9_\.]*)"#
            let defPattern = #"defp?\s+([a-z_][A-Za-z0-9_\?!]*)"#
            if let r1 = try? NSRegularExpression(pattern: modPattern),
               let r2 = try? NSRegularExpression(pattern: defPattern) {
                for line in lines {
                    let ns = line as NSString
                    let range = NSRange(location: 0, length: ns.length)
                    for m in r1.matches(in: line, range: range) {
                        out.append(CompletionItem(label: ns.substring(with: m.range(at: 1)), detail: "module", kind: .type))
                    }
                    for m in r2.matches(in: line, range: range) {
                        out.append(CompletionItem(label: ns.substring(with: m.range(at: 1)), detail: "def", kind: .symbol))
                    }
                }
            }
        case .scala:
            let defPattern = #"\b(?:def|val|lazy\s+val|given)\s+([A-Za-z_][A-Za-z0-9_]*)"#
            let typePattern = #"\b(?:trait|enum|case\s+class|class|object|type)\s+([A-Z][A-Za-z0-9_]*)"#
            if let r1 = try? NSRegularExpression(pattern: defPattern),
               let r2 = try? NSRegularExpression(pattern: typePattern) {
                for line in lines {
                    let ns = line as NSString
                    let range = NSRange(location: 0, length: ns.length)
                    for m in r1.matches(in: line, range: range) {
                        out.append(CompletionItem(label: ns.substring(with: m.range(at: 1)), detail: "member", kind: .symbol))
                    }
                    for m in r2.matches(in: line, range: range) {
                        out.append(CompletionItem(label: ns.substring(with: m.range(at: 1)), detail: "type", kind: .type))
                    }
                }
            }
        }
        return out
    }

    private static func standardItems(for language: ProgrammingLanguage) -> [CompletionItem] {
        let raw: [(String, String, CompletionItem.Kind)]
        switch language {
        case .scheme:
            raw = [
                ("define", "special form", .keyword), ("lambda", "anonymous fn", .keyword),
                ("let", "local binding", .keyword), ("let*", "sequential let", .keyword),
                ("cond", "multi-branch", .keyword), ("if", "conditional", .keyword),
                ("begin", "sequence", .keyword), ("quote", "quoted datum", .keyword),
                ("cons", "(cons a d)", .builtin), ("car", "(car pair)", .builtin),
                ("cdr", "(cdr pair)", .builtin), ("list", "(list ...)", .builtin),
                ("null?", "(null? x)", .builtin), ("pair?", "(pair? x)", .builtin),
                ("atom?", "(atom? x)", .builtin), ("eq?", "(eq? a b)", .builtin),
                ("equal?", "(equal? a b)", .builtin), ("map", "(map f xs)", .builtin),
                ("filter", "(filter p xs)", .builtin), ("foldl", "(foldl f acc xs)", .builtin),
                ("foldr", "(foldr f acc xs)", .builtin), ("append", "(append xs ys)", .builtin),
                ("length", "(length xs)", .builtin), ("displayln", "(displayln x)", .builtin),
                ("compose", "(compose f g)", .builtin), ("identity", "(identity x)", .builtin),
            ]

        case .racket:
            raw = [
                ("#lang racket", "language header", .keyword), ("require", "import module", .keyword),
                ("provide", "export bindings", .keyword), ("define", "binding", .keyword),
                ("lambda", "anonymous fn", .keyword), ("let", "local binding", .keyword),
                ("match", "pattern match", .keyword), ("struct", "record type", .keyword),
                ("cond", "branch", .keyword), ("reset", "delimiter (control)", .keyword),
                ("shift", "capture k (control)", .keyword), ("delay", "lazy promise", .builtin),
                ("force", "eval promise", .builtin), ("append-map", "flatMap", .builtin),
                ("displayln", "print line", .builtin), ("map", "map list", .builtin),
                ("filter", "filter list", .builtin), ("foldl", "left fold", .builtin),
                ("foldr", "right fold", .builtin), ("racket/control", "delimited cont", .type),
            ]

        case .elixir:
            raw = [
                ("defmodule", "define module", .keyword), ("def", "public fn", .keyword),
                ("defp", "private fn", .keyword), ("defstruct", "struct", .keyword),
                ("defprotocol", "protocol", .keyword), ("defimpl", "implementation", .keyword),
                ("case", "pattern match", .keyword), ("with", "monadic pipeline", .keyword),
                ("cond", "conditionals", .keyword), ("receive", "mailbox match", .keyword),
                ("spawn", "start process", .builtin), ("send", "send message", .builtin),
                ("self()", "current pid", .builtin), ("Enum.map", "transform", .builtin),
                ("Enum.filter", "select", .builtin), ("Enum.reduce", "fold", .builtin),
                ("Stream.unfold", "lazy stream", .builtin), ("Stream.map", "lazy map", .builtin),
                ("Map.merge", "merge maps", .builtin), ("Map.put", "insert key", .builtin),
                ("IO.puts", "print string", .builtin), ("IO.inspect", "debug print", .builtin),
            ]

        case .scala:
            raw = [
                ("enum", "ADT sum type", .keyword), ("case", "pattern / branch", .keyword),
                ("case class", "product type", .keyword), ("trait", "interface / typeclass", .keyword),
                ("given", "typeclass instance", .keyword), ("using", "context parameter", .keyword),
                ("extension", "extension method", .keyword), ("match", "pattern match", .keyword),
                ("def", "method / fn", .keyword), ("val", "immutable value", .keyword),
                ("lazy val", "call-by-need", .keyword), ("@main", "entry point", .keyword),
                ("for", "for-comprehension", .keyword), ("yield", "for result", .keyword),
                ("summon", "summon[T]", .builtin), ("println", "print line", .builtin),
                ("List", "immutable list", .type), ("Option", "Some | None", .type),
                ("Either", "Left | Right", .type), ("LazyList", "memoized stream", .type),
                ("boundary", "direct-style break", .builtin),
            ]
        }
        return raw.map { CompletionItem(label: $0.0, detail: $0.1, kind: $0.2) }
    }
}
