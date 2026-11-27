import AppKit
import LambdaCore
import SwiftUI

/// Renders inline Gwerndown nodes (prose, bold, italic, inline code, inline SwiftMath LaTeX, links, footnote refs).
struct InlineText: View {
    let nodes: [InlineNode]
    let document: GwerndownDocument
    let model: AppModel
    var fontSize: CGFloat = 17.5
    var italicBase: Bool = false
    var isIntroDropcap: Bool = false

    @Environment(\.textScale) private var scale
    @State private var activeFootnote: FootnoteDefinition?

    var body: some View {
        let size = fontSize * scale
        Group {
            if isIntroDropcap, let split = splitDropcap(nodes) {
                HStack(alignment: .top, spacing: 9 * scale) {
                    Text(split.firstLetter)
                        .font(Ink.serif(size * 3.05, weight: .regular))
                        .foregroundStyle(Ink.primary)
                        .lineLimit(1)
                        .padding(.top, -4 * scale)
                    renderText(split.rest, size: size)
                }
            } else {
                renderText(nodes, size: size)
            }
        }
        .popover(item: $activeFootnote, arrowEdge: .bottom) { fn in
            VStack(alignment: .leading, spacing: 8) {
                Text("NOTE \(fn.number)")
                    .font(Ink.sans(10, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(Ink.faint)
                buildText(fn.body, size: 14 * scale, bold: false, italic: false)
                    .font(Ink.serif(14 * scale))
                    .foregroundStyle(Ink.primary)
                    .lineSpacing(4)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(width: 340, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private func renderText(_ items: [InlineNode], size: CGFloat) -> some View {
        let rendered = buildText(items, size: size, bold: false, italic: italicBase)
        rendered
            .font(Ink.serif(size))
            .foregroundStyle(Ink.primary)
            .lineSpacing(size * 0.42)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .environment(\.openURL, OpenURLAction { url in
                if url.scheme == "lambdabook-fn", let fid = url.host, let fn = document.footnote(id: fid) {
                    activeFootnote = fn
                    return .handled
                }
                return .systemAction
            })
    }

    private func buildText(_ items: [InlineNode], size: CGFloat, bold: Bool, italic: Bool) -> Text {
        items.reduce(Text("")) { acc, node in
            acc + renderNode(node, size: size, bold: bold, italic: italic)
        }
    }

    private func renderNode(_ node: InlineNode, size: CGFloat, bold: Bool, italic: Bool) -> Text {
        switch node {
        case .text(let s):
            return Text(s).font(Ink.serif(size, weight: bold ? .bold : .regular, italic: italic))

        case .strong(let inner):
            return buildText(inner, size: size, bold: true, italic: italic)

        case .emphasis(let inner):
            return buildText(inner, size: size, bold: bold, italic: true)

        case .code(let code):
            return Text(" \(code) ")
                .font(Ink.mono(size * 0.80))
                .foregroundStyle(Ink.primary)

        case .math(let latex):
            if let rendered = model.math.render(latex: latex, display: false, fontSize: size * 0.96) {
                return Text(Image(nsImage: rendered.image).renderingMode(.template))
                    .baselineOffset(rendered.baselineOffset)
            } else {
                return Text(latex).font(Ink.mono(size * 0.84)).italic()
            }

        case .link(let label, let url):
            var attr = AttributedString(label.map(\.plainText).joined())
            if let u = URL(string: url) { attr.link = u }
            attr.underlineStyle = .single
            return Text(attr)
                .font(Ink.serif(size, weight: bold ? .semibold : .regular))

        case .footnoteRef(let id, let number):
            let display = number > 0 ? "\(number)" : "*"
            var attr = AttributedString(display)
            attr.link = URL(string: "lambdabook-fn://\(id)")
            attr.font = .system(size: size * 0.68, weight: .medium, design: .default)
            return Text(attr)
                .baselineOffset(size * 0.34)
                .foregroundStyle(Ink.secondary)
        }
    }

    private func splitDropcap(_ items: [InlineNode]) -> (firstLetter: String, rest: [InlineNode])? {
        guard let first = items.first, case .text(let str) = first, let ch = str.first, ch.isLetter else {
            return nil
        }
        var rest = Array(items.dropFirst())
        let tail = String(str.dropFirst())
        if !tail.isEmpty {
            rest.insert(.text(tail), at: 0)
        }
        return (String(ch).uppercased(), rest)
    }
}
