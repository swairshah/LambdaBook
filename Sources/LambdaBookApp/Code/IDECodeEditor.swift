import AppKit
import LambdaCore
import SwiftUI

/// Full mini-IDE code editor backed by NSTextView:
/// - Line number gutter
/// - Live monochrome syntax highlighting
/// - Smart auto-indentation & bracket pairing
/// - Floating autocomplete popup (type-ahead + ⌃Space)
/// - VS Code-style editing shortcuts:
///     ⌘↩ Run · ⌘S Save · ⌘/ Toggle Comment · ⌥↑/⌥↓ Move Line · ⇧⌥↓ Duplicate Line
///     ⇧⌘K Delete Line · ⌘D Select Word · Tab/⇧Tab Indent/Outdent
struct IDECodeEditor: NSViewRepresentable {
    @Binding var text: String
    let language: ProgrammingLanguage
    let workspaceSources: () -> [String]
    var fontSize: CGFloat = 13
    var focusToken: Int = 0
    var onRun: () -> Void
    var onSave: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let storage = NSTextStorage()
        let layout = NSLayoutManager()
        storage.addLayoutManager(layout)
        let container = NSTextContainer(size: NSSize(width: 420, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        container.lineFragmentPadding = 6
        layout.addTextContainer(container)

        let tv = IDETextView(frame: NSRect(x: 0, y: 0, width: 420, height: 400), textContainer: container)
        tv.delegate = context.coordinator
        tv.ideCoordinator = context.coordinator
        tv.language = language
        tv.fontSize = fontSize
        tv.isEditable = true
        tv.isSelectable = true
        tv.allowsUndo = true
        tv.isRichText = false
        tv.importsGraphics = false
        tv.usesFindBar = true
        tv.isIncrementalSearchingEnabled = true
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.isAutomaticTextReplacementEnabled = false
        tv.isAutomaticSpellingCorrectionEnabled = false
        tv.isContinuousSpellCheckingEnabled = false
        tv.font = Ink.monoNS(fontSize)
        tv.textColor = Ink.primaryNS
        tv.insertionPointColor = Ink.primaryNS
        tv.typingAttributes = [
            .font: Ink.monoNS(fontSize),
            .foregroundColor: Ink.primaryNS,
        ]
        tv.drawsBackground = true
        tv.backgroundColor = Ink.pageNS
        tv.textContainerInset = NSSize(width: 6, height: 10)
        tv.minSize = NSSize(width: 0, height: 0)
        tv.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        tv.isVerticallyResizable = true
        tv.isHorizontallyResizable = false
        tv.autoresizingMask = [.width]

        let scroll = IDEScrollView(frame: NSRect(x: 0, y: 0, width: 460, height: 400))
        scroll.documentView = tv
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        scroll.drawsBackground = true
        scroll.backgroundColor = Ink.pageNS
        scroll.findBarPosition = .aboveContent

        let ruler = LineNumberRulerView(textView: tv)
        scroll.verticalRulerView = ruler
        scroll.hasVerticalRuler = true
        scroll.rulersVisible = true

        context.coordinator.textView = tv
        context.coordinator.ruler = ruler

        storage.setAttributedString(NSAttributedString(string: text, attributes: tv.typingAttributes))
        context.coordinator.applyHighlighting(to: tv)
        tv.undoManager?.removeAllActions()
        context.coordinator.updateParenMatching(in: tv)

        if focusToken > 0 {
            context.coordinator.lastFocusToken = focusToken
            DispatchQueue.main.async {
                tv.window?.makeFirstResponder(tv)
            }
        }

        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let tv = scroll.documentView as? IDETextView else { return }
        let langChanged = tv.language != language
        context.coordinator.parent = self
        tv.language = language
        tv.fontSize = fontSize

        if tv.string != text || langChanged {
            context.coordinator.completionController.dismiss()
            context.coordinator.isUpdatingProgrammatically = true
            let sel = tv.selectedRange()
            if tv.string != text {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: Ink.monoNS(fontSize),
                    .foregroundColor: Ink.primaryNS,
                ]
                tv.typingAttributes = attrs
                tv.textStorage?.setAttributedString(NSAttributedString(string: text, attributes: attrs))
                tv.undoManager?.removeAllActions()
            }
            let clamped = min(sel.location, (text as NSString).length)
            tv.setSelectedRange(NSRange(location: clamped, length: 0))
            context.coordinator.applyHighlighting(to: tv)
            context.coordinator.updateParenMatching(in: tv)
            context.coordinator.isUpdatingProgrammatically = false
            context.coordinator.ruler?.needsDisplay = true
        }

        if focusToken != context.coordinator.lastFocusToken {
            context.coordinator.lastFocusToken = focusToken
            DispatchQueue.main.async {
                tv.window?.makeFirstResponder(tv)
            }
        }
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: IDECodeEditor
        var lastFocusToken: Int = 0
        var isUpdatingProgrammatically: Bool = false
        weak var textView: IDETextView?
        weak var ruler: LineNumberRulerView?
        let completionController = CompletionPopupController()

        init(_ parent: IDECodeEditor) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard !isUpdatingProgrammatically, let tv = notification.object as? IDETextView else { return }
            parent.text = tv.string
            applyHighlighting(to: tv)
            updateParenMatching(in: tv)
            ruler?.needsDisplay = true
            updateCompletions(in: tv, explicit: false)
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            if let tv = notification.object as? IDETextView {
                updateParenMatching(in: tv)
            }
            ruler?.needsDisplay = true
        }

        func applyHighlighting(to tv: NSTextView) {
            guard let storage = tv.textStorage else { return }
            let source = tv.string
            let fullRange = NSRange(location: 0, length: (source as NSString).length)
            let regularFont = Ink.monoNS(parent.fontSize, weight: .regular)
            let boldFont = Ink.monoNS(parent.fontSize, weight: .semibold)

            // Keep syntax highlighting completely out of the undo stack
            tv.undoManager?.disableUndoRegistration()
            defer { tv.undoManager?.enableUndoRegistration() }

            storage.beginEditing()
            storage.setAttributes([
                .font: regularFont,
                .foregroundColor: Ink.primaryNS,
            ], range: fullRange)

            var offset = 0
            for tok in SyntaxHighlighter.tokenize(source, language: parent.language.rawValue) {
                let len = (tok.text as NSString).length
                let range = NSRange(location: offset, length: len)
                offset += len
                guard range.location + range.length <= fullRange.length else { break }

                switch tok.kind {
                case .keyword:
                    storage.addAttribute(.font, value: boldFont, range: range)
                case .comment:
                    storage.addAttribute(.foregroundColor, value: Ink.faintNS, range: range)
                case .string, .symbol:
                    storage.addAttribute(.foregroundColor, value: Ink.secondaryNS, range: range)
                case .plain, .number:
                    break
                }
            }
            storage.endEditing()
        }

        /// Highlights matching `()`, `[]`, `{}` pairs (or flags an unmatched delimiter) via temporary layout attributes.
        func updateParenMatching(in tv: NSTextView) {
            guard let lm = tv.layoutManager else { return }
            let ns = tv.string as NSString
            let fullRange = NSRange(location: 0, length: ns.length)
            lm.removeTemporaryAttribute(.backgroundColor, forCharacterRange: fullRange)
            guard ns.length > 0 else { return }

            let sel = tv.selectedRange()
            guard sel.length == 0 else { return }

            let openToClose: [unichar: unichar] = [40: 41, 91: 93, 123: 125] // () [] {}
            let closeToOpen: [unichar: unichar] = [41: 40, 93: 91, 125: 123]

            // Check character right before caret first, then character at caret
            var anchorIdx: Int? = nil
            if sel.location > 0 {
                let prev = ns.character(at: sel.location - 1)
                if openToClose[prev] != nil || closeToOpen[prev] != nil {
                    anchorIdx = sel.location - 1
                }
            }
            if anchorIdx == nil, sel.location < ns.length {
                let cur = ns.character(at: sel.location)
                if openToClose[cur] != nil || closeToOpen[cur] != nil {
                    anchorIdx = sel.location
                }
            }
            guard let pos = anchorIdx else { return }

            let ch = ns.character(at: pos)
            var matchIdx: Int? = nil

            if let target = openToClose[ch] {
                var depth = 0
                var i = pos + 1
                while i < ns.length {
                    let c = ns.character(at: i)
                    if c == ch { depth += 1 }
                    else if c == target {
                        if depth == 0 { matchIdx = i; break }
                        depth -= 1
                    }
                    i += 1
                }
            } else if let target = closeToOpen[ch] {
                var depth = 0
                var i = pos - 1
                while i >= 0 {
                    let c = ns.character(at: i)
                    if c == ch { depth += 1 }
                    else if c == target {
                        if depth == 0 { matchIdx = i; break }
                        depth -= 1
                    }
                    i -= 1
                }
            }

            let matchColor = NSColor.adaptive(
                light: .rgb(0, 0, 0, 0.14),
                dark: .rgb(1, 1, 1, 0.22)
            )
            let mismatchColor = NSColor.systemRed.withAlphaComponent(0.32)

            if let matchIdx {
                lm.addTemporaryAttribute(.backgroundColor, value: matchColor, forCharacterRange: NSRange(location: pos, length: 1))
                lm.addTemporaryAttribute(.backgroundColor, value: matchColor, forCharacterRange: NSRange(location: matchIdx, length: 1))
            } else {
                lm.addTemporaryAttribute(.backgroundColor, value: mismatchColor, forCharacterRange: NSRange(location: pos, length: 1))
            }
        }

        func updateCompletions(in tv: IDETextView, explicit: Bool) {
            let (prefix, range) = currentWordPrefix(in: tv)
            if !explicit && prefix.count < 2 {
                completionController.dismiss()
                return
            }
            let items = CodeCompletion.suggest(
                prefix: prefix,
                language: parent.language,
                workspaceSources: parent.workspaceSources()
            )
            if items.isEmpty {
                completionController.dismiss()
            } else {
                completionController.show(items: items, in: tv, replacing: range) { [weak self, weak tv] chosen in
                    guard let self, let tv else { return }
                    tv.insertText(chosen.label, replacementRange: range)
                    self.completionController.dismiss()
                }
            }
        }

        private func currentWordPrefix(in tv: NSTextView) -> (String, NSRange) {
            let ns = tv.string as NSString
            let loc = tv.selectedRange().location
            guard loc <= ns.length else { return ("", NSRange(location: loc, length: 0)) }
            let isLisp = parent.language == .scheme || parent.language == .racket
            var start = loc
            while start > 0 {
                let scalar = UnicodeScalar(ns.character(at: start - 1))
                let ch = scalar.map(Character.init)
                let ok = ch.map { c in
                    c.isLetter || c.isNumber || c == "_" || c == "." ||
                    (isLisp && (c == "-" || c == "?" || c == "!" || c == "#"))
                } ?? false
                if !ok { break }
                start -= 1
            }
            let range = NSRange(location: start, length: loc - start)
            return (ns.substring(with: range), range)
        }
    }
}

// MARK: - IDEScrollView (ensures NSTextView always matches contentSize width)

final class IDEScrollView: NSScrollView {
    override func layout() {
        super.layout()
        guard let tv = documentView as? NSTextView else { return }
        let targetWidth = max(contentSize.width, 120)
        let targetHeight = max(tv.frame.height, contentSize.height)
        if abs(tv.frame.width - targetWidth) > 0.5 || tv.frame.height < contentSize.height {
            tv.frame.size = NSSize(width: targetWidth, height: targetHeight)
            tv.textContainer?.containerSize = NSSize(width: targetWidth, height: CGFloat.greatestFiniteMagnitude)
        }
    }
}

// MARK: - IDETextView (VS Code Shortcuts + Auto-Indent + Bracket Pairing)

final class IDETextView: NSTextView {
    weak var ideCoordinator: IDECodeEditor.Coordinator?
    var language: ProgrammingLanguage = .scheme
    var fontSize: CGFloat = 13

    private var commentPrefix: String {
        switch language {
        case .scheme, .racket: ";;"
        case .elixir: "#"
        case .scala: "//"
        }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        let key = event.charactersIgnoringModifiers?.lowercased()

        // ⌘Z Undo / ⇧⌘Z Redo
        if flags == .command && key == "z" {
            undoManager?.undo()
            return true
        }
        if flags == [.command, .shift] && key == "z" {
            undoManager?.redo()
            return true
        }
        // ⌘↩ Run
        if flags == .command && (event.keyCode == 36 || key == "\r") {
            ideCoordinator?.completionController.dismiss()
            ideCoordinator?.parent.onRun()
            return true
        }
        // ⌘S Save
        if flags == .command && key == "s" {
            ideCoordinator?.parent.onSave()
            return true
        }
        // ⌘/ Toggle line comment
        if flags == .command && key == "/" {
            toggleLineComment()
            return true
        }
        // ⇧⌘K Delete current line
        if flags == [.command, .shift] && key == "k" {
            deleteCurrentLine()
            return true
        }
        // ⌘D Select current word
        if flags == .command && key == "d" {
            selectCurrentWord()
            return true
        }
        // ⌥↑ / ⌥↓ Move line up / down
        if flags == .option && event.keyCode == 126 {
            moveCurrentLine(direction: -1)
            return true
        }
        if flags == .option && event.keyCode == 125 {
            moveCurrentLine(direction: 1)
            return true
        }
        // ⇧⌥↓ Duplicate current line
        if flags == [.option, .shift] && event.keyCode == 125 {
            duplicateCurrentLine()
            return true
        }
        // ⌃Space Trigger autocomplete
        if flags == .control && (event.keyCode == 49 || key == " ") {
            ideCoordinator?.updateCompletions(in: self, explicit: true)
            return true
        }

        return super.performKeyEquivalent(with: event)
    }

    override func keyDown(with event: NSEvent) {
        // Intercept navigation keys while autocomplete popup is visible
        if let popup = ideCoordinator?.completionController, popup.isVisible {
            switch event.keyCode {
            case 125: popup.moveSelection(1); return      // Down
            case 126: popup.moveSelection(-1); return     // Up
            case 36, 48: popup.acceptSelected(); return   // Return or Tab
            case 53: popup.dismiss(); return              // Esc
            default: break
            }
        }

        // Auto-closing pairs & closing-delimiter skip-over when typing a single character
        let mods = event.modifierFlags.intersection([.command, .control, .option])
        if mods.isEmpty, let ch = event.characters, ch.count == 1, selectedRange().length == 0 {
            let loc = selectedRange().location
            let ns = string as NSString
            // Skip over an already-present closing delimiter
            if (ch == ")" || ch == "]" || ch == "}" || ch == "\""),
               loc < ns.length,
               ns.substring(with: NSRange(location: loc, length: 1)) == ch {
                setSelectedRange(NSRange(location: loc + 1, length: 0))
                return
            }
            let pairs: [String: String] = ["(": ")", "[": "]", "{": "}", "\"": "\""]
            if let closer = pairs[ch] {
                insertText(ch + closer, replacementRange: selectedRange())
                setSelectedRange(NSRange(location: loc + 1, length: 0))
                return
            }
        }

        // Smart backspace: delete both sides of an empty pair like () [] {} ""
        if mods.isEmpty && event.keyCode == 51 && selectedRange().length == 0 {
            let loc = selectedRange().location
            let ns = string as NSString
            if loc > 0 && loc < ns.length {
                let prev = ns.substring(with: NSRange(location: loc - 1, length: 1))
                let next = ns.substring(with: NSRange(location: loc, length: 1))
                if (prev == "(" && next == ")") || (prev == "[" && next == "]") ||
                   (prev == "{" && next == "}") || (prev == "\"" && next == "\"") {
                    insertText("", replacementRange: NSRange(location: loc - 1, length: 2))
                    return
                }
            }
        }

        super.keyDown(with: event)
    }

    override func insertNewline(_ sender: Any?) {
        ideCoordinator?.completionController.dismiss()
        let ns = string as NSString
        let loc = selectedRange().location
        let lineRange = ns.lineRange(for: NSRange(location: loc, length: 0))
        let currentLine = ns.substring(with: NSRange(location: lineRange.location, length: loc - lineRange.location))

        let leadingSpaces = currentLine.prefix { $0 == " " || $0 == "\t" }
        let trimmed = currentLine.trimmingCharacters(in: .whitespaces)

        let opensBlock =
            trimmed.hasSuffix("(") || trimmed.hasSuffix("[") || trimmed.hasSuffix("{") ||
            trimmed.hasSuffix(":") || trimmed.hasSuffix("=") || trimmed.hasSuffix("->") ||
            trimmed.hasSuffix("=>") || trimmed.hasSuffix(" do") || trimmed == "do"

        let extra = opensBlock ? "  " : ""
        insertText("\n" + leadingSpaces + extra, replacementRange: selectedRange())
    }

    override func insertTab(_ sender: Any?) {
        if let popup = ideCoordinator?.completionController, popup.isVisible {
            popup.acceptSelected()
            return
        }
        let sel = selectedRange()
        if sel.length > 0 {
            indentSelectedLines(outdent: false)
        } else {
            insertText("  ", replacementRange: sel)
        }
    }

    override func insertBacktab(_ sender: Any?) {
        indentSelectedLines(outdent: true)
    }

    // MARK: - VS Code Line Operations

    private func indentSelectedLines(outdent: Bool) {
        let ns = string as NSString
        let lineRange = ns.lineRange(for: selectedRange())
        let block = ns.substring(with: lineRange)
        let lines = block.components(separatedBy: "\n")
        let transformed = lines.map { line -> String in
            if line.isEmpty { return line }
            if outdent {
                if line.hasPrefix("  ") { return String(line.dropFirst(2)) }
                if line.hasPrefix("\t") || line.hasPrefix(" ") { return String(line.dropFirst(1)) }
                return line
            } else {
                return "  " + line
            }
        }.joined(separator: "\n")
        insertText(transformed, replacementRange: lineRange)
        setSelectedRange(NSRange(location: lineRange.location, length: (transformed as NSString).length))
    }

    private func toggleLineComment() {
        let ns = string as NSString
        let lineRange = ns.lineRange(for: selectedRange())
        let block = ns.substring(with: lineRange)
        let lines = block.components(separatedBy: "\n")
        let prefix = commentPrefix
        let nonEmpty = lines.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        let allCommented = !nonEmpty.isEmpty && nonEmpty.allSatisfy {
            $0.trimmingCharacters(in: .whitespaces).hasPrefix(prefix)
        }

        let transformed = lines.map { line -> String in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { return line }
            let indent = String(line.prefix { $0 == " " || $0 == "\t" })
            let rest = String(line.dropFirst(indent.count))
            if allCommented {
                if rest.hasPrefix(prefix + " ") { return indent + String(rest.dropFirst(prefix.count + 1)) }
                if rest.hasPrefix(prefix) { return indent + String(rest.dropFirst(prefix.count)) }
                return line
            } else {
                return indent + prefix + " " + rest
            }
        }.joined(separator: "\n")

        insertText(transformed, replacementRange: lineRange)
    }

    private func deleteCurrentLine() {
        let ns = string as NSString
        let lineRange = ns.lineRange(for: selectedRange())
        insertText("", replacementRange: lineRange)
    }

    private func duplicateCurrentLine() {
        let ns = string as NSString
        let lineRange = ns.lineRange(for: selectedRange())
        var line = ns.substring(with: lineRange)
        let needsNewline = !line.hasSuffix("\n")
        if needsNewline { line += "\n" }
        let insertPos = lineRange.location + lineRange.length
        insertText(needsNewline ? "\n" + line.dropLast() : line, replacementRange: NSRange(location: insertPos, length: 0))
    }

    private func moveCurrentLine(direction: Int) {
        let ns = string as NSString
        var lines = string.components(separatedBy: "\n")
        let sel = selectedRange()
        let prefixStr = ns.substring(to: sel.location)
        let lineIdx = prefixStr.filter { $0 == "\n" }.count
        let targetIdx = lineIdx + direction
        guard targetIdx >= 0 && targetIdx < lines.count else { return }
        lines.swapAt(lineIdx, targetIdx)
        let updated = lines.joined(separator: "\n")
        insertText(updated, replacementRange: NSRange(location: 0, length: ns.length))
        // Place caret on moved line
        let newOffset = lines.prefix(targetIdx).reduce(0) { $0 + ($1 as NSString).length + 1 }
        setSelectedRange(NSRange(location: min(newOffset, (updated as NSString).length), length: 0))
    }

    private func selectCurrentWord() {
        let ns = string as NSString
        let loc = selectedRange().location
        let isWord: (unichar) -> Bool = { u in
            guard let s = UnicodeScalar(u) else { return false }
            let c = Character(s)
            return c.isLetter || c.isNumber || c == "_" || c == "-" || c == "?"
        }
        var start = loc
        while start > 0 && isWord(ns.character(at: start - 1)) { start -= 1 }
        var end = loc
        while end < ns.length && isWord(ns.character(at: end)) { end += 1 }
        setSelectedRange(NSRange(location: start, length: end - start))
    }
}

// MARK: - Line Number Gutter

final class LineNumberRulerView: NSRulerView {
    private weak var textView: NSTextView?

    init(textView: NSTextView) {
        self.textView = textView
        super.init(scrollView: textView.enclosingScrollView, orientation: .verticalRuler)
        self.clientView = textView
        self.clipsToBounds = true
        self.ruleThickness = 36
    }

    required init(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }

    override func drawHashMarksAndLabels(in rect: NSRect) {
        guard let tv = textView, let lm = tv.layoutManager, let tc = tv.textContainer else { return }

        Ink.pageNS.setFill()
        rect.fill()

        NSColor.separatorColor.withAlphaComponent(0.22).setStroke()
        let borderPath = NSBezierPath()
        borderPath.move(to: NSPoint(x: bounds.width - 0.5, y: rect.minY))
        borderPath.line(to: NSPoint(x: bounds.width - 0.5, y: rect.maxY))
        borderPath.stroke()

        let ns = tv.string as NSString
        guard ns.length > 0 else { return }
        lm.ensureLayout(for: tc)
        let totalGlyphs = lm.numberOfGlyphs
        guard totalGlyphs > 0 else { return }

        let visibleRect = scrollView?.contentView.bounds ?? tv.visibleRect
        let glyphRange = lm.glyphRange(forBoundingRect: visibleRect, in: tc)
        let clampedEnd = min(NSMaxRange(glyphRange), totalGlyphs)
        guard glyphRange.location < clampedEnd else { return }

        let font = NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.tertiaryLabelColor,
        ]

        var lineNumber = 1
        var charIndex = 0
        let startChar = min(lm.characterIndexForGlyph(at: glyphRange.location), ns.length)
        while charIndex < startChar {
            if ns.character(at: charIndex) == 10 { lineNumber += 1 }
            charIndex += 1
        }

        var glyphIndex = glyphRange.location
        while glyphIndex < clampedEnd {
            let charIdx = lm.characterIndexForGlyph(at: glyphIndex)
            guard charIdx < ns.length else { break }
            let lineRange = ns.lineRange(for: NSRange(location: charIdx, length: 0))
            let lineGlyphRange = lm.glyphRange(forCharacterRange: lineRange, actualCharacterRange: nil)
            guard lineGlyphRange.length > 0, lineGlyphRange.location < totalGlyphs else {
                glyphIndex += 1
                continue
            }
            let lineRect = lm.lineFragmentRect(forGlyphAt: lineGlyphRange.location, effectiveRange: nil)
            let y = lineRect.minY + tv.textContainerInset.height - visibleRect.minY

            let label = "\(lineNumber)" as NSString
            let size = label.size(withAttributes: attrs)
            label.draw(at: NSPoint(x: ruleThickness - size.width - 8, y: y + (lineRect.height - size.height) / 2), withAttributes: attrs)

            lineNumber += 1
            glyphIndex = max(glyphIndex + 1, NSMaxRange(lineGlyphRange))
        }
    }
}

// MARK: - Floating Autocomplete Popup

@MainActor
final class CompletionPopupController {
    private var panel: NSPanel?
    private var items: [CompletionItem] = []
    private var selectedIndex: Int = 0
    private var onAccept: ((CompletionItem) -> Void)?

    var isVisible: Bool { panel?.isVisible == true }

    func show(
        items: [CompletionItem],
        in textView: NSTextView,
        replacing range: NSRange,
        onAccept: @escaping (CompletionItem) -> Void
    ) {
        self.items = items
        self.selectedIndex = 0
        self.onAccept = onAccept

        guard let window = textView.window,
              let lm = textView.layoutManager,
              let tc = textView.textContainer else { return }

        let nsLen = (textView.string as NSString).length
        guard nsLen > 0 else { return }
        lm.ensureLayout(for: tc)
        guard lm.numberOfGlyphs > 0 else { return }
        let safeCharIdx = min(range.location, nsLen - 1)
        let glyphIdx = min(lm.glyphIndexForCharacter(at: safeCharIdx), lm.numberOfGlyphs - 1)
        var rect = lm.boundingRect(forGlyphRange: NSRange(location: glyphIdx, length: 1), in: tc)
        rect.origin.x += textView.textContainerOrigin.x
        rect.origin.y += textView.textContainerOrigin.y
        let inWindow = textView.convert(rect, to: nil)
        let onScreen = window.convertToScreen(inWindow)

        let rowH: CGFloat = 24
        let height = min(200, CGFloat(items.count) * rowH + 8)
        let width: CGFloat = 240
        let frame = NSRect(x: onScreen.minX, y: onScreen.minY - height - 4, width: width, height: height)

        if panel == nil {
            let p = NSPanel(
                contentRect: frame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            p.level = .floating
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = true
            self.panel = p
        }

        refreshView()
        panel?.setFrame(frame, display: true)
        if panel?.parent != window {
            window.addChildWindow(panel!, ordered: .above)
        }
        panel?.orderFront(nil)
    }

    func moveSelection(_ delta: Int) {
        guard !items.isEmpty else { return }
        selectedIndex = (selectedIndex + delta + items.count) % items.count
        refreshView()
    }

    func acceptSelected() {
        guard items.indices.contains(selectedIndex) else { return }
        onAccept?(items[selectedIndex])
    }

    func dismiss() {
        if let p = panel {
            p.parent?.removeChildWindow(p)
            p.orderOut(nil)
        }
    }

    private func refreshView() {
        let view = CompletionListView(items: items, selectedIndex: selectedIndex) { [weak self] item in
            self?.onAccept?(item)
        }
        panel?.contentView = NSHostingView(rootView: view)
    }
}

private struct CompletionListView: View {
    let items: [CompletionItem]
    let selectedIndex: Int
    let onSelect: (CompletionItem) -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 1) {
                ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                    Button { onSelect(item) } label: {
                        HStack(spacing: 8) {
                            Text(item.kind.rawValue)
                                .font(Ink.mono(9.5, weight: .semibold))
                                .foregroundStyle(Ink.faint)
                                .frame(width: 28, alignment: .leading)
                            Text(item.label)
                                .font(Ink.mono(11.5, weight: idx == selectedIndex ? .semibold : .regular))
                                .foregroundStyle(Ink.primary)
                                .lineLimit(1)
                            Spacer()
                            Text(item.detail)
                                .font(Ink.sans(10.5))
                                .foregroundStyle(Ink.faint)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 8)
                        .frame(height: 24)
                        .background(idx == selectedIndex ? Ink.fillStrong : .clear)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
        }
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Ink.cardElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Ink.border, lineWidth: 1)
                )
        )
    }
}
