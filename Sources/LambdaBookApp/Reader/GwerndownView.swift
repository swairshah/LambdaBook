import LambdaCore
import SwiftUI

/// Renders a parsed GwerndownDocument in Gwern.net's monochrome ink-on-paper style.
struct GwerndownView: View {
    let document: GwerndownDocument
    let model: AppModel
    @Environment(\.textScale) private var scale

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 20 * scale) {
            titleAndMetadata

            ForEach(Array(document.blocks.enumerated()), id: \.offset) { _, block in
                BlockView(block: block, document: document, model: model)
            }

            if !document.footnotes.isEmpty {
                endnotesSection
            }
        }
    }

    // MARK: - Centered Small-Caps Title & Epistemic Metadata (Gwern signature)

    private var titleAndMetadata: some View {
        let fm = document.frontmatter
        return VStack(spacing: 8 * scale) {
            Text(fm.title.uppercased())
                .font(Ink.serif(28 * scale, weight: .regular))
                .tracking(2.4)
                .multilineTextAlignment(.center)
                .foregroundStyle(Ink.primary)

            if let subtitle = fm.subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(Ink.serif(16 * scale, italic: true))
                    .foregroundStyle(Ink.secondary)
                    .multilineTextAlignment(.center)
            }

            Rectangle()
                .fill(Ink.rule)
                .frame(height: 1)
                .padding(.top, 10 * scale)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 8 * scale)
    }

    // MARK: - Endnotes

    private var endnotesSection: some View {
        VStack(alignment: .leading, spacing: 12 * scale) {
            Rectangle().fill(Ink.rule).frame(height: 1).padding(.top, 20 * scale)
            Text("NOTES")
                .font(Ink.sans(11 * scale, weight: .semibold))
                .tracking(1.6)
                .foregroundStyle(Ink.secondary)

            ForEach(document.footnotes) { fn in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(fn.number).")
                        .font(Ink.mono(12 * scale))
                        .foregroundStyle(Ink.faint)
                        .frame(width: 22, alignment: .trailing)
                    InlineText(nodes: fn.body, document: document, model: model, fontSize: 14.5)
                }
            }
        }
    }
}

// MARK: - Block View

private struct BlockView: View {
    let block: BlockNode
    let document: GwerndownDocument
    let model: AppModel
    @Environment(\.textScale) private var scale

    var body: some View {
        switch block {
        case .heading(let level, let id, let title):
            headingView(level: level, id: id, title: title)

        case .paragraph(let inlines, let isIntro):
            InlineText(nodes: inlines, document: document, model: model, isIntroDropcap: isIntro)

        case .abstractBlock(let inner):
            VStack(alignment: .leading, spacing: 12 * scale) {
                Text("ABSTRACT")
                    .font(Ink.sans(10.5 * scale, weight: .semibold))
                    .tracking(1.6)
                    .foregroundStyle(Ink.faint)
                ForEach(Array(inner.enumerated()), id: \.offset) { _, b in
                    BlockView(block: b, document: document, model: model)
                }
            }
            .padding(18 * scale)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Ink.shade)
            .overlay(Rectangle().strokeBorder(Ink.border, lineWidth: 1))

        case .epigraph(let quote, let attribution):
            VStack(alignment: .trailing, spacing: 8 * scale) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(quote.enumerated()), id: \.offset) { _, b in
                        if case .paragraph(let inlines, _) = b {
                            InlineText(nodes: inlines, document: document, model: model, fontSize: 16, italicBase: true)
                                .foregroundStyle(Ink.secondary)
                        } else {
                            BlockView(block: b, document: document, model: model)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let attribution {
                    Text("— \(attribution)")
                        .font(Ink.serif(14 * scale))
                        .italic()
                        .foregroundStyle(Ink.faint)
                }
            }
            .padding(.horizontal, 28 * scale)
            .padding(.vertical, 6 * scale)

        case .admonition(let kind, let title, let body):
            HStack(alignment: .top, spacing: 0) {
                Rectangle()
                    .fill(kind == .warning ? Ink.primary : Ink.ruleStrong)
                    .frame(width: 2.5)
                VStack(alignment: .leading, spacing: 8 * scale) {
                    if let title {
                        Text(title.uppercased())
                            .font(Ink.sans(11 * scale, weight: .semibold))
                            .tracking(1.1)
                            .foregroundStyle(Ink.primary)
                    }
                    ForEach(Array(body.enumerated()), id: \.offset) { _, b in
                        BlockView(block: b, document: document, model: model)
                    }
                }
                .padding(.vertical, 12 * scale)
                .padding(.horizontal, 16 * scale)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Ink.shade)

        case .collapse(let summary, let body):
            CollapseBlockView(summary: summary, blocks: body, document: document, model: model)

        case .blockquote(let inner):
            VStack(alignment: .leading, spacing: 10 * scale) {
                ForEach(Array(inner.enumerated()), id: \.offset) { _, b in
                    BlockView(block: b, document: document, model: model)
                }
            }
            .padding(14 * scale)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Ink.shade)
            .overlay(Rectangle().strokeBorder(Ink.border, lineWidth: 1))

        case .codeBlock(let lang, let caption, let code):
            GwernCodeBlock(language: lang, caption: caption, code: code, model: model)

        case .displayMath(let latex):
            DisplayMathBlock(latex: latex, model: model)

        case .list(let ordered, let items):
            VStack(alignment: .leading, spacing: 8 * scale) {
                ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                    HStack(alignment: .firstTextBaseline, spacing: 10 * scale) {
                        Text(ordered ? "\(idx + 1)." : "—")
                            .font(Ink.serif(16 * scale))
                            .foregroundStyle(Ink.faint)
                            .frame(minWidth: 18 * scale, alignment: .trailing)
                        InlineText(nodes: item, document: document, model: model)
                    }
                }
            }
            .padding(.leading, 4 * scale)

        case .table(let data):
            GwernTable(data: data, document: document, model: model)

        case .sectionBreak(let variant):
            let ornament = ["✦   ✦   ✦", "·  ☽  ·", "·  ☀  ·"][variant % 3]
            Text(ornament)
                .font(Ink.serif(13 * scale))
                .foregroundStyle(Ink.faint)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 12 * scale)

        case .exercise(let id):
            if let exercise = model.exercises[id] {
                InlineExerciseView(exercise: exercise, model: model)
            } else {
                Text("Missing exercise: \(id)")
                    .font(Ink.mono(12))
                    .foregroundStyle(Ink.fail)
            }
        }
    }

    @ViewBuilder
    private func headingView(level: Int, id: String, title: [InlineNode]) -> some View {
        let plain = title.map(\.plainText).joined()
        if level == 2 {
            // Gwern signature: right-aligned small-caps top heading with solid bottom rule
            VStack(alignment: .trailing, spacing: 6 * scale) {
                Text(plain.uppercased())
                    .font(Ink.serif(20 * scale, weight: .regular))
                    .tracking(2.0)
                    .foregroundStyle(Ink.primary)
                    .multilineTextAlignment(.trailing)
                Rectangle()
                    .fill(Ink.ruleStrong)
                    .frame(height: 1)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.top, 20 * scale)
            .id(id)
        } else if level == 3 {
            // Gwern signature: uppercase subheading with dotted bottom rule
            VStack(alignment: .leading, spacing: 5 * scale) {
                Text(plain.uppercased())
                    .font(Ink.sans(13.5 * scale, weight: .semibold))
                    .tracking(1.4)
                    .foregroundStyle(Ink.primary)
                DottedRule()
                    .stroke(Ink.rule, style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                    .frame(height: 1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 14 * scale)
            .id(id)
        } else {
            Text(plain)
                .font(Ink.serif(17 * scale, weight: .semibold))
                .foregroundStyle(Ink.primary)
                .padding(.top, 8 * scale)
                .id(id)
        }
    }
}

private struct DottedRule: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.width, y: rect.midY))
        return p
    }
}

private struct CollapseBlockView: View {
    let summary: String
    let blocks: [BlockNode]
    let document: GwerndownDocument
    let model: AppModel
    @State private var open = false
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeOut(duration: 0.16)) { open.toggle() }
            } label: {
                HStack(spacing: 10) {
                    Text(open ? "−" : "+")
                        .font(Ink.mono(13 * scale, weight: .semibold))
                        .foregroundStyle(Ink.secondary)
                        .frame(width: 14)
                    Text(summary)
                        .font(Ink.sans(13 * scale, weight: .medium))
                        .foregroundStyle(Ink.primary)
                    Spacer()
                    Text(open ? "Collapse" : "Expand")
                        .font(Ink.sans(11 * scale))
                        .foregroundStyle(Ink.faint)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Ink.shade)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if open {
                Rectangle().fill(Ink.border).frame(height: 1)
                VStack(alignment: .leading, spacing: 14 * scale) {
                    ForEach(Array(blocks.enumerated()), id: \.offset) { _, b in
                        BlockView(block: b, document: document, model: model)
                    }
                }
                .padding(16 * scale)
                .background(Ink.page)
            }
        }
        .overlay(Rectangle().strokeBorder(Ink.border, lineWidth: 1))
    }
}

private struct DisplayMathBlock: View {
    let latex: String
    let model: AppModel
    @Environment(\.textScale) private var scale

    var body: some View {
        Group {
            if let rendered = model.math.render(latex: latex, display: true, fontSize: 19 * scale) {
                ScrollView(.horizontal, showsIndicators: false) {
                    Image(nsImage: rendered.image)
                        .renderingMode(.template)
                        .foregroundStyle(Ink.primary)
                        .padding(.vertical, 6 * scale)
                        .frame(minWidth: Ink.columnWidth * scale, alignment: .center)
                }
            } else {
                Text(latex)
                    .font(Ink.mono(13 * scale))
                    .foregroundStyle(Ink.secondary)
                    .padding(10)
                    .frame(maxWidth: .infinity)
                    .background(Ink.shade)
            }
        }
        .padding(.vertical, 4 * scale)
    }
}

private struct GwernCodeBlock: View {
    let language: String?
    let caption: String?
    let code: String
    let model: AppModel
    @Environment(\.textScale) private var scale

    private var runnableLanguage: ProgrammingLanguage? {
        switch (language ?? "").lowercased() {
        case "scheme", "scm": .scheme
        case "racket", "rkt": .racket
        case "elixir", "ex", "exs": .elixir
        case "scala", "sc": .scala
        default: nil
        }
    }

    private var highlighted: AttributedString {
        var out = AttributedString()
        for tok in SyntaxHighlighter.tokenize(code, language: language) {
            var run = AttributedString(tok.text)
            run.foregroundColor = Ink.syntaxColor(for: tok.kind)
            run.font = Ink.mono(12.5 * scale, weight: Ink.syntaxWeight(for: tok.kind))
            out += run
        }
        return out
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6 * scale) {
            VStack(alignment: .leading, spacing: 0) {
                if let lang = language {
                    HStack {
                        Text(lang.uppercased())
                            .font(Ink.mono(10 * scale, weight: .semibold))
                            .tracking(1.0)
                            .foregroundStyle(Ink.faint)
                        Spacer()
                        if let runLang = runnableLanguage {
                            Button("Try in REPL") {
                                model.openInRepl(code: code, language: runLang)
                            }
                            .buttonStyle(.plain)
                            .font(Ink.sans(11 * scale, weight: .medium))
                            .foregroundStyle(Ink.secondary)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Ink.shadeDeep.opacity(0.65))
                    Rectangle().fill(Ink.border).frame(height: 1)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    Text(highlighted)
                        .lineSpacing(3.5 * scale)
                        .textSelection(.enabled)
                        .padding(14 * scale)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .background(Ink.shade)
            .overlay(Rectangle().strokeBorder(Ink.border, lineWidth: 1))

            if let caption {
                Text(caption)
                    .font(Ink.sans(12 * scale))
                    .foregroundStyle(Ink.secondary)
            }
        }
    }
}

private struct GwernTable: View {
    let data: TableData
    let document: GwerndownDocument
    let model: AppModel
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Ink.ruleStrong).frame(height: 1.5)
            Grid(alignment: .leading, horizontalSpacing: 16 * scale, verticalSpacing: 0) {
                GridRow {
                    ForEach(Array(data.headers.enumerated()), id: \.offset) { _, cell in
                        InlineText(nodes: cell, document: document, model: model, fontSize: 13.5)
                            .fontWeight(.semibold)
                            .padding(.vertical, 8 * scale)
                    }
                }
                Rectangle().fill(Ink.rule).frame(height: 1).gridCellUnsizedAxes(.horizontal)
                ForEach(Array(data.rows.enumerated()), id: \.offset) { idx, row in
                    GridRow {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                            InlineText(nodes: cell, document: document, model: model, fontSize: 14)
                                .padding(.vertical, 7 * scale)
                        }
                    }
                    .background(idx % 2 == 1 ? Ink.shade.opacity(0.6) : .clear)
                }
            }
            .padding(.horizontal, 6)
            Rectangle().fill(Ink.ruleStrong).frame(height: 1.5)
        }
        .padding(.vertical, 4 * scale)
    }
}
