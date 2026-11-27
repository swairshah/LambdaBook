import Foundation

public struct DocumentFrontmatter: Equatable, Sendable {
    public var title: String
    public var subtitle: String?
    public var description: String?
    public var tags: [String]
    public var era: String?
    public var languages: [String]
    public var status: String?
    public var difficulty: String?
    public var dropcap: Bool

    public init(
        title: String = "Untitled",
        subtitle: String? = nil,
        description: String? = nil,
        tags: [String] = [],
        era: String? = nil,
        languages: [String] = [],
        status: String? = nil,
        difficulty: String? = nil,
        dropcap: Bool = true
    ) {
        self.title = title
        self.subtitle = subtitle
        self.description = description
        self.tags = tags
        self.era = era
        self.languages = languages
        self.status = status
        self.difficulty = difficulty
        self.dropcap = dropcap
    }
}

public enum InlineNode: Equatable, Sendable {
    case text(String)
    case strong([InlineNode])
    case emphasis([InlineNode])
    case code(String)
    case math(String)
    case link(label: [InlineNode], url: String)
    case footnoteRef(id: String, number: Int)

    public var plainText: String {
        switch self {
        case .text(let s): s
        case .strong(let xs), .emphasis(let xs): xs.map(\.plainText).joined()
        case .code(let s): s
        case .math(let s): s
        case .link(let label, _): label.map(\.plainText).joined()
        case .footnoteRef(_, let n): "[\(n)]"
        }
    }
}

public struct TableData: Equatable, Sendable {
    public enum Alignment: Equatable, Sendable { case leading, center, trailing }
    public var headers: [[InlineNode]]
    public var alignments: [Alignment]
    public var rows: [[[InlineNode]]]

    public init(headers: [[InlineNode]], alignments: [Alignment], rows: [[[InlineNode]]]) {
        self.headers = headers
        self.alignments = alignments
        self.rows = rows
    }
}

public enum AdmonitionKind: String, Equatable, Sendable {
    case note, tip, warning
}

public enum BlockNode: Equatable, Sendable {
    case heading(level: Int, id: String, title: [InlineNode])
    case paragraph([InlineNode], isIntro: Bool)
    case abstractBlock([BlockNode])
    case epigraph(quote: [BlockNode], attribution: String?)
    case admonition(kind: AdmonitionKind, title: String?, body: [BlockNode])
    case collapse(summary: String, body: [BlockNode])
    case blockquote([BlockNode])
    case codeBlock(language: String?, caption: String?, code: String)
    case displayMath(String)
    case list(ordered: Bool, items: [[InlineNode]])
    case table(TableData)
    case sectionBreak(variant: Int)
    case exercise(id: String)
}

public struct FootnoteDefinition: Identifiable, Equatable, Sendable {
    public let id: String
    public let number: Int
    public let body: [InlineNode]
}

public struct HeadingTOCItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let level: Int
    public let title: String
}

public struct GwerndownDocument: Equatable, Sendable {
    public var frontmatter: DocumentFrontmatter
    public var blocks: [BlockNode]
    public var footnotes: [FootnoteDefinition]
    public var headings: [HeadingTOCItem]
    public var exerciseIDs: [String]

    public func footnote(id: String) -> FootnoteDefinition? {
        footnotes.first { $0.id == id }
    }
}

public enum GwerndownParser {
    public static func parse(_ source: String) -> GwerndownDocument {
        let normalized = source.replacingOccurrences(of: "\r\n", with: "\n")
        let (frontmatter, body) = parseFrontmatter(normalized)

        // First pass: extract footnote definitions and assign numbers in order of first reference.
        let rawLines = body.components(separatedBy: "\n")
        var footnoteBodies: [String: String] = [:]
        var bodyLines: [String] = []
        var i = 0
        while i < rawLines.count {
            let line = rawLines[i]
            if let match = matchFootnoteDef(line) {
                var content = [match.text]
                i += 1
                while i < rawLines.count && (rawLines[i].hasPrefix("  ") || rawLines[i].hasPrefix("\t")) {
                    content.append(rawLines[i].trimmingCharacters(in: .whitespaces))
                    i += 1
                }
                footnoteBodies[match.id] = content.joined(separator: " ")
            } else {
                bodyLines.append(line)
                i += 1
            }
        }

        let cleanedBody = bodyLines.joined(separator: "\n")
        var fnNumbers: [String: Int] = [:]
        for fid in findFootnoteRefs(in: cleanedBody) where footnoteBodies[fid] != nil {
            if fnNumbers[fid] == nil {
                fnNumbers[fid] = fnNumbers.count + 1
            }
        }
        for fid in footnoteBodies.keys.sorted() where fnNumbers[fid] == nil {
            fnNumbers[fid] = fnNumbers.count + 1
        }

        var state = ParseState(fnNumbers: fnNumbers, dropcapEnabled: frontmatter.dropcap)
        let blocks = parseBlocks(bodyLines, state: &state, topLevel: true)

        let footnotes = footnoteBodies
            .compactMap { fid, text -> FootnoteDefinition? in
                guard let num = fnNumbers[fid] else { return nil }
                return FootnoteDefinition(id: fid, number: num, body: parseInlines(text, fnNumbers: fnNumbers))
            }
            .sorted { $0.number < $1.number }

        return GwerndownDocument(
            frontmatter: frontmatter,
            blocks: blocks,
            footnotes: footnotes,
            headings: state.headings,
            exerciseIDs: state.exerciseIDs
        )
    }

    // MARK: - Frontmatter

    private static func parseFrontmatter(_ text: String) -> (DocumentFrontmatter, String) {
        guard text.hasPrefix("---\n") else {
            return (DocumentFrontmatter(), text)
        }
        let afterStart = text.index(text.startIndex, offsetBy: 4)
        guard let endRange = text.range(of: "\n---", range: afterStart..<text.endIndex) else {
            return (DocumentFrontmatter(), text)
        }
        let header = String(text[afterStart..<endRange.lowerBound])
        var remainder = String(text[endRange.upperBound...])
        if remainder.hasPrefix("\n") { remainder.removeFirst() }

        var fm = DocumentFrontmatter()
        for line in header.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty, !trimmed.hasPrefix("#"), let colon = trimmed.firstIndex(of: ":") else {
                continue
            }
            let key = String(trimmed[..<colon]).trimmingCharacters(in: .whitespaces).lowercased()
            var val = String(trimmed[trimmed.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            if (val.hasPrefix("\"") && val.hasSuffix("\"")) || (val.hasPrefix("'") && val.hasSuffix("'")) {
                val = String(val.dropFirst().dropLast())
            }
            switch key {
            case "title": fm.title = val
            case "subtitle": fm.subtitle = val
            case "description": fm.description = val
            case "tags": fm.tags = val.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            case "era", "date": fm.era = val.replacingOccurrences(of: "--", with: "–")
            case "languages": fm.languages = val.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            case "status": fm.status = val
            case "difficulty": fm.difficulty = val
            case "dropcap": fm.dropcap = val.lowercased() != "false"
            default: break
            }
        }
        return (fm, remainder)
    }

    // MARK: - Blocks

    private struct ParseState {
        let fnNumbers: [String: Int]
        let dropcapEnabled: Bool
        var dropcapConsumed = false
        var seenHeading = false
        var hrCount = 0
        var headings: [HeadingTOCItem] = []
        var exerciseIDs: [String] = []
    }

    private static func parseBlocks(_ lines: [String], state: inout ParseState, topLevel: Bool) -> [BlockNode] {
        var out: [BlockNode] = []
        var i = 0
        let n = lines.count

        while i < n {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.isEmpty {
                i += 1
                continue
            }

            // Astronomical section break: --- or ***
            if trimmed == "---" || trimmed == "***" {
                let variant = state.hrCount % 3
                state.hrCount += 1
                out.append(.sectionBreak(variant: variant))
                i += 1
                continue
            }

            // Fenced code block ```lang caption="..."
            if trimmed.hasPrefix("```") {
                let info = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                let (lang, caption) = parseCodeInfo(info)
                i += 1
                var codeLines: [String] = []
                while i < n && !lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                    codeLines.append(lines[i])
                    i += 1
                }
                if i < n { i += 1 }
                out.append(.codeBlock(language: lang, caption: caption, code: codeLines.joined(separator: "\n")))
                continue
            }

            // Display math $$ ... $$
            if trimmed.hasPrefix("$$") {
                if trimmed.count > 4 && trimmed.hasSuffix("$$") {
                    let latex = String(trimmed.dropFirst(2).dropLast(2)).trimmingCharacters(in: .whitespaces)
                    out.append(.displayMath(latex))
                    i += 1
                    continue
                }
                var mathLines: [String] = []
                let rest = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                if !rest.isEmpty { mathLines.append(rest) }
                i += 1
                while i < n {
                    let l = lines[i].trimmingCharacters(in: .whitespaces)
                    if l.hasSuffix("$$") {
                        let before = String(l.dropLast(2)).trimmingCharacters(in: .whitespaces)
                        if !before.isEmpty { mathLines.append(before) }
                        i += 1
                        break
                    }
                    mathLines.append(lines[i])
                    i += 1
                }
                out.append(.displayMath(mathLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)))
                continue
            }

            // Fenced div ::: kind "arg" ... :::
            if trimmed.hasPrefix(":::") {
                let header = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                let (kind, arg) = parseDivHeader(header)

                // Self-closing exercise shorthand: ::: exercise id :::
                if kind == "exercise" {
                    let exID = arg.replacingOccurrences(of: ":::", with: "").trimmingCharacters(in: .whitespaces)
                    if !exID.isEmpty {
                        state.exerciseIDs.append(exID)
                        out.append(.exercise(id: exID))
                    }
                    i += 1
                    // If not closed on same line, consume until :::
                    if !trimmed.hasSuffix(":::") || trimmed == ":::" {
                        while i < n && lines[i].trimmingCharacters(in: .whitespaces) != ":::" {
                            i += 1
                        }
                        if i < n { i += 1 }
                    }
                    continue
                }

                i += 1
                var innerLines: [String] = []
                var depth = 1
                while i < n {
                    let t = lines[i].trimmingCharacters(in: .whitespaces)
                    if t.hasPrefix(":::") && t != ":::" {
                        depth += 1
                    } else if t == ":::" {
                        depth -= 1
                        if depth == 0 {
                            i += 1
                            break
                        }
                    }
                    innerLines.append(lines[i])
                    i += 1
                }

                if kind == "epigraph" {
                    var quoteLines = innerLines
                    var attribution: String? = nil
                    while let last = quoteLines.last, last.trimmingCharacters(in: .whitespaces).isEmpty {
                        quoteLines.removeLast()
                    }
                    if let last = quoteLines.last?.trimmingCharacters(in: .whitespaces),
                       last.hasPrefix("—") || last.hasPrefix("--") || last.hasPrefix("–") {
                        quoteLines.removeLast()
                        var attr = last
                        while attr.hasPrefix("—") || attr.hasPrefix("-") || attr.hasPrefix("–") || attr.hasPrefix(" ") {
                            attr.removeFirst()
                        }
                        attribution = smartTypography(attr)
                    }
                    let qBlocks = parseBlocks(quoteLines, state: &state, topLevel: false)
                    out.append(.epigraph(quote: qBlocks, attribution: attribution))
                } else {
                    let innerBlocks = parseBlocks(innerLines, state: &state, topLevel: false)
                    switch kind {
                    case "abstract":
                        out.append(.abstractBlock(innerBlocks))
                    case "collapse", "details":
                        out.append(.collapse(summary: arg.isEmpty ? "Details" : smartTypography(arg), body: innerBlocks))
                    case "note":
                        out.append(.admonition(kind: .note, title: arg.isEmpty ? nil : smartTypography(arg), body: innerBlocks))
                    case "tip":
                        out.append(.admonition(kind: .tip, title: arg.isEmpty ? nil : smartTypography(arg), body: innerBlocks))
                    case "warning":
                        out.append(.admonition(kind: .warning, title: arg.isEmpty ? nil : smartTypography(arg), body: innerBlocks))
                    default:
                        out.append(contentsOf: innerBlocks)
                    }
                }
                continue
            }

            // Heading ## / ### / ####
            if let heading = parseHeading(trimmed) {
                if topLevel { state.seenHeading = true }
                let inlines = parseInlines(heading.text, fnNumbers: state.fnNumbers)
                let id = slugify(heading.text)
                if topLevel && heading.level >= 2 && heading.level <= 3 {
                    state.headings.append(HeadingTOCItem(id: id, level: heading.level, title: smartTypography(heading.text)))
                }
                out.append(.heading(level: heading.level, id: id, title: inlines))
                i += 1
                continue
            }

            // Blockquote >
            if trimmed.hasPrefix(">") {
                var quoteLines: [String] = []
                while i < n {
                    let t = lines[i].trimmingCharacters(in: .whitespaces)
                    if t.hasPrefix(">") {
                        var stripped = String(t.dropFirst())
                        if stripped.hasPrefix(" ") { stripped.removeFirst() }
                        quoteLines.append(stripped)
                        i += 1
                    } else {
                        break
                    }
                }
                let inner = parseBlocks(quoteLines, state: &state, topLevel: false)
                out.append(.blockquote(inner))
                continue
            }

            // GFM Table
            if trimmed.contains("|"), i + 1 < n, isTableSeparator(lines[i + 1]) {
                let headerCells = splitTableRow(trimmed).map { parseInlines($0, fnNumbers: state.fnNumbers) }
                let alignments = parseTableAlignments(lines[i + 1])
                i += 2
                var rows: [[[InlineNode]]] = []
                while i < n {
                    let rowLine = lines[i].trimmingCharacters(in: .whitespaces)
                    if rowLine.isEmpty || !rowLine.contains("|") { break }
                    let cells = splitTableRow(rowLine).map { parseInlines($0, fnNumbers: state.fnNumbers) }
                    rows.append(cells)
                    i += 1
                }
                out.append(.table(TableData(headers: headerCells, alignments: alignments, rows: rows)))
                continue
            }

            // List (ordered or unordered)
            if let firstItem = parseListItem(trimmed) {
                let ordered = firstItem.ordered
                var items: [[InlineNode]] = [parseInlines(firstItem.text, fnNumbers: state.fnNumbers)]
                i += 1
                while i < n {
                    let t = lines[i].trimmingCharacters(in: .whitespaces)
                    if let next = parseListItem(t), next.ordered == ordered {
                        items.append(parseInlines(next.text, fnNumbers: state.fnNumbers))
                        i += 1
                    } else {
                        break
                    }
                }
                out.append(.list(ordered: ordered, items: items))
                continue
            }

            // Paragraph
            var paraLines: [String] = []
            while i < n {
                let l = lines[i]
                let t = l.trimmingCharacters(in: .whitespaces)
                if t.isEmpty || t.hasPrefix("#") || t.hasPrefix("```") || t.hasPrefix(":::") ||
                   t.hasPrefix("$$") || t.hasPrefix(">") || t == "---" || t == "***" ||
                   parseListItem(t) != nil {
                    break
                }
                if t.contains("|"), i + 1 < n, isTableSeparator(lines[i + 1]) {
                    break
                }
                paraLines.append(t)
                i += 1
            }
            let paraText = paraLines.joined(separator: " ")
            let inlines = parseInlines(paraText, fnNumbers: state.fnNumbers)
            let isIntro = topLevel && state.dropcapEnabled && !state.dropcapConsumed && !state.seenHeading
            if isIntro { state.dropcapConsumed = true }
            out.append(.paragraph(inlines, isIntro: isIntro))
        }

        return out
    }

    // MARK: - Inlines

    public static func parseInlines(_ text: String, fnNumbers: [String: Int] = [:]) -> [InlineNode] {
        var nodes: [InlineNode] = []
        var buffer = ""
        let chars = Array(text)
        let count = chars.count
        var i = 0

        func flushBuffer() {
            if !buffer.isEmpty {
                nodes.append(.text(smartTypography(buffer)))
                buffer = ""
            }
        }

        while i < count {
            let c = chars[i]

            // Escaped character
            if c == "\\" && i + 1 < count {
                buffer.append(chars[i + 1])
                i += 2
                continue
            }

            // Inline code `...`
            if c == "`" {
                if let end = findChar("`", in: chars, from: i + 1) {
                    flushBuffer()
                    let code = String(chars[(i + 1)..<end])
                    nodes.append(.code(code))
                    i = end + 1
                    continue
                }
            }

            // Inline math $...$
            if c == "$" && (i + 1 < count && chars[i + 1] != "$" && chars[i + 1] != " ") {
                if let end = findUnescaped("$", in: chars, from: i + 1), chars[end - 1] != " " {
                    flushBuffer()
                    let latex = String(chars[(i + 1)..<end])
                    nodes.append(.math(latex))
                    i = end + 1
                    continue
                }
            }

            // Footnote reference [^id]
            if c == "[" && i + 2 < count && chars[i + 1] == "^" {
                if let end = findChar("]", in: chars, from: i + 2) {
                    let fid = String(chars[(i + 2)..<end])
                    if !fid.isEmpty && !fid.contains(" ") {
                        flushBuffer()
                        let num = fnNumbers[fid] ?? 0
                        nodes.append(.footnoteRef(id: fid, number: num))
                        i = end + 1
                        continue
                    }
                }
            }

            // Link [label](url)
            if c == "[" {
                if let closeBracket = findChar("]", in: chars, from: i + 1),
                   closeBracket + 1 < count && chars[closeBracket + 1] == "(",
                   let closeParen = findChar(")", in: chars, from: closeBracket + 2) {
                    flushBuffer()
                    let labelStr = String(chars[(i + 1)..<closeBracket])
                    let urlStr = String(chars[(closeBracket + 2)..<closeParen])
                    nodes.append(.link(label: parseInlines(labelStr, fnNumbers: fnNumbers), url: urlStr))
                    i = closeParen + 1
                    continue
                }
            }

            // Bold **...**
            if c == "*" && i + 1 < count && chars[i + 1] == "*" {
                if let end = findDouble("*", in: chars, from: i + 2) {
                    flushBuffer()
                    let inner = String(chars[(i + 2)..<end])
                    nodes.append(.strong(parseInlines(inner, fnNumbers: fnNumbers)))
                    i = end + 2
                    continue
                }
            }

            // Italic *...*
            if c == "*" && (i + 1 < count && chars[i + 1] != " ") {
                if let end = findChar("*", in: chars, from: i + 1), chars[end - 1] != " " {
                    flushBuffer()
                    let inner = String(chars[(i + 1)..<end])
                    nodes.append(.emphasis(parseInlines(inner, fnNumbers: fnNumbers)))
                    i = end + 1
                    continue
                }
            }

            buffer.append(c)
            i += 1
        }

        flushBuffer()
        return nodes
    }

    // MARK: - Helpers

    private static func findChar(_ target: Character, in chars: [Character], from start: Int) -> Int? {
        var i = start
        while i < chars.count {
            if chars[i] == target { return i }
            i += 1
        }
        return nil
    }

    private static func findUnescaped(_ target: Character, in chars: [Character], from start: Int) -> Int? {
        var i = start
        while i < chars.count {
            if chars[i] == "\\" {
                i += 2
                continue
            }
            if chars[i] == target { return i }
            i += 1
        }
        return nil
    }

    private static func findDouble(_ target: Character, in chars: [Character], from start: Int) -> Int? {
        var i = start
        while i + 1 < chars.count {
            if chars[i] == target && chars[i + 1] == target { return i }
            i += 1
        }
        return nil
    }

    private static func matchFootnoteDef(_ line: String) -> (id: String, text: String)? {
        guard line.hasPrefix("[^") else { return nil }
        guard let close = line.range(of: "]:") else { return nil }
        let idStart = line.index(line.startIndex, offsetBy: 2)
        let id = String(line[idStart..<close.lowerBound])
        guard !id.isEmpty, !id.contains(" ") else { return nil }
        let text = String(line[close.upperBound...]).trimmingCharacters(in: .whitespaces)
        return (id, text)
    }

    private static func findFootnoteRefs(in text: String) -> [String] {
        var ids: [String] = []
        let chars = Array(text)
        var i = 0
        while i + 2 < chars.count {
            if chars[i] == "[" && chars[i + 1] == "^" {
                if let end = findChar("]", in: chars, from: i + 2) {
                    let isDef = end + 1 < chars.count && chars[end + 1] == ":"
                    if !isDef {
                        let id = String(chars[(i + 2)..<end])
                        if !id.isEmpty && !id.contains(" ") {
                            ids.append(id)
                        }
                    }
                    i = end + 1
                    continue
                }
            }
            i += 1
        }
        return ids
    }

    private static func parseCodeInfo(_ info: String) -> (language: String?, caption: String?) {
        guard !info.isEmpty else { return (nil, nil) }
        var caption: String? = nil
        var rest = info
        if let range = info.range(of: #"caption="([^"]*)""#, options: .regularExpression) {
            let match = String(info[range])
            caption = String(match.dropFirst(9).dropLast(1))
            rest = info.replacingCharacters(in: range, with: "").trimmingCharacters(in: .whitespaces)
        }
        let lang = rest.split(separator: " ").first.map(String.init)
        return (lang, caption)
    }

    private static func parseDivHeader(_ header: String) -> (kind: String, arg: String) {
        let parts = header.split(maxSplits: 1, whereSeparator: { $0 == " " })
        let kind = parts.first.map { String($0).lowercased() } ?? ""
        var arg = parts.count > 1 ? String(parts[1]).trimmingCharacters(in: .whitespaces) : ""
        if (arg.hasPrefix("\"") && arg.hasSuffix("\"")) || (arg.hasPrefix("'") && arg.hasSuffix("'")) {
            arg = String(arg.dropFirst().dropLast())
        }
        return (kind, arg)
    }

    private static func parseHeading(_ line: String) -> (level: Int, text: String)? {
        var level = 0
        for ch in line {
            if ch == "#" { level += 1 } else { break }
        }
        guard level >= 1 && level <= 6 else { return nil }
        let idx = line.index(line.startIndex, offsetBy: level)
        guard idx < line.endIndex && line[idx] == " " else { return nil }
        let text = String(line[line.index(after: idx)...]).trimmingCharacters(in: .whitespaces)
        return (level, text)
    }

    private static func parseListItem(_ line: String) -> (ordered: Bool, text: String)? {
        if line.hasPrefix("- ") || line.hasPrefix("* ") {
            return (false, String(line.dropFirst(2)))
        }
        var digits = 0
        for ch in line {
            if ch.isNumber { digits += 1 } else { break }
        }
        if digits > 0 {
            let idx = line.index(line.startIndex, offsetBy: digits)
            if idx < line.endIndex && (line[idx] == "." || line[idx] == ")") {
                let after = line.index(after: idx)
                if after < line.endIndex && line[after] == " " {
                    return (true, String(line[line.index(after: after)...]))
                }
            }
        }
        return nil
    }

    private static func isTableSeparator(_ line: String) -> Bool {
        let t = line.trimmingCharacters(in: .whitespaces)
        guard t.contains("|"), t.contains("-") else { return false }
        let allowed = CharacterSet(charactersIn: "|-: ")
        return t.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    private static func splitTableRow(_ line: String) -> [String] {
        var s = line.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("|") { s.removeFirst() }
        if s.hasSuffix("|") { s.removeLast() }
        return s.split(separator: "|", omittingEmptySubsequences: false).map {
            $0.trimmingCharacters(in: .whitespaces)
        }
    }

    private static func parseTableAlignments(_ line: String) -> [TableData.Alignment] {
        splitTableRow(line).map { cell in
            let left = cell.hasPrefix(":")
            let right = cell.hasSuffix(":")
            if left && right { return .center }
            if right { return .trailing }
            return .leading
        }
    }

    private static func slugify(_ text: String) -> String {
        let lower = text.lowercased()
        let allowed = lower.map { ch -> Character in
            if ch.isLetter || ch.isNumber { return ch }
            return "-"
        }
        return String(allowed)
            .split(separator: "-")
            .joined(separator: "-")
    }

    public static func smartTypography(_ text: String) -> String {
        var s = text
        s = s.replacingOccurrences(of: "---", with: "—")
        s = s.replacingOccurrences(of: "--", with: "–")
        // Smart double quotes
        var result = ""
        var prev: Character? = nil
        for ch in s {
            if ch == "\"" {
                let open = prev == nil || prev == " " || prev == "(" || prev == "[" || prev == "—"
                result.append(open ? "\u{201C}" : "\u{201D}")
            } else if ch == "'" {
                let open = prev == nil || prev == " " || prev == "(" || prev == "["
                result.append(open ? "\u{2018}" : "\u{2019}")
            } else {
                result.append(ch)
            }
            prev = ch
        }
        return result
    }
}
