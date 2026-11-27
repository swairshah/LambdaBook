import LambdaCore
import SwiftUI

/// Multi-language REPL (Scheme built-in, Racket, Elixir, Scala 3).
/// Editor-first layout with a draggable split divider between the code editor and the output console.
struct ReplView: View {
    @Bindable var model: AppModel
    let isDrawer: Bool
    /// Fraction of the workspace height given to the code editor (resizable via drag handle).
    @State private var editorFraction: CGFloat = 0.62

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header + language switcher
            HStack(spacing: 8) {
                Text("REPL")
                    .font(Ink.sans(11, weight: .semibold))
                    .tracking(1.4)
                    .foregroundStyle(Ink.faint)

                HStack(spacing: 4) {
                    ForEach(ProgrammingLanguage.allCases) { lang in
                        QuietButton(title: lang.displayName, active: model.replLanguage == lang) {
                            model.selectReplLanguage(lang)
                        }
                    }
                }

                Spacer()

                if isDrawer {
                    GhostTextButton(label: "×", help: "Close REPL (⌘J or ⇧⌘R)") {
                        withAnimation(.easeOut(duration: 0.14)) {
                            model.replDrawerOpen = false
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Rectangle().fill(Ink.border).frame(height: 1)

            // Runtime status strip
            HStack(spacing: 8) {
                let path = LanguageRunner.executablePath(for: model.replLanguage)
                Text(path != nil ? "Runtime: \(path!)" : "Runtime not found in PATH")
                    .font(Ink.mono(10.5))
                    .foregroundStyle(path != nil ? Ink.faint : Ink.fail)
                    .lineLimit(1)
                Spacer()
                GhostTextButton(label: "Example") {
                    model.replCode = model.replLanguage.defaultSnippet
                }
                if !model.replHistory.isEmpty {
                    GhostTextButton(label: "Clear Output") { model.clearRepl() }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 5)
            .background(Ink.shade)

            Rectangle().fill(Ink.border).frame(height: 1)

            // Resizable Editor (top, large) + Output Console (bottom)
            GeometryReader { geo in
                let totalH = max(240, geo.size.height)
                let barH: CGFloat = 44
                let handleH: CGFloat = 9
                let usableH = max(160, totalH - barH - handleH)
                let effectiveFraction = model.replHistory.isEmpty ? max(editorFraction, 0.76) : editorFraction
                let editorH = max(140, min(usableH - 80, usableH * effectiveFraction))
                let outputH = max(80, usableH - editorH)

                VStack(spacing: 0) {
                    // Large, primary code editor
                    CodeEditor(
                        text: $model.replCode,
                        fontSize: 13,
                        focusToken: model.replFocusToken,
                        onRun: { model.runRepl() }
                    )
                    .frame(height: editorH)
                    .background(Ink.page)

                    // Action bar directly below editor
                    HStack(spacing: 8) {
                        InkButton(title: model.replRunning ? "Running…" : "Evaluate", disabled: model.replRunning) {
                            model.runRepl()
                        }
                        KeyChip("⌘↩")
                        Spacer()
                        Text(model.replHistory.isEmpty ? "Output" : "\(model.replHistory.count) run\(model.replHistory.count == 1 ? "" : "s")")
                            .font(Ink.mono(10.5))
                            .foregroundStyle(Ink.faint)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: barH)
                    .background(Ink.shade)
                    .overlay(alignment: .top) { Rectangle().fill(Ink.border).frame(height: 1) }

                    // Draggable resize handle
                    ZStack {
                        Ink.shade
                        Capsule()
                            .fill(Ink.rule)
                            .frame(width: 32, height: 3)
                    }
                    .frame(height: handleH)
                    .overlay(alignment: .bottom) { Rectangle().fill(Ink.border).frame(height: 1) }
                    .contentShape(Rectangle())
                    .onHover { inside in
                        if inside { NSCursor.resizeUpDown.push() } else { NSCursor.pop() }
                    }
                    .gesture(
                        DragGesture(minimumDistance: 1)
                            .onChanged { value in
                                let nextH = editorH + value.translation.height
                                let frac = nextH / usableH
                                editorFraction = min(max(frac, 0.28), 0.85)
                            }
                    )

                    // Output / transcript console
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 10) {
                                if model.replHistory.isEmpty {
                                    Text("Press Evaluate (⌘↩) to run \(model.replLanguage.displayName). Drag the divider above to resize.")
                                        .font(Ink.serif(13.5, italic: true))
                                        .foregroundStyle(Ink.faint)
                                        .padding(.top, 4)
                                } else {
                                    ForEach(model.replHistory) { entry in
                                        ReplEntryCard(entry: entry)
                                            .id(entry.id)
                                    }
                                }
                            }
                            .padding(12)
                        }
                        .frame(height: outputH)
                        .background(Ink.page)
                        .onChange(of: model.replHistory.count) { _, _ in
                            if let last = model.replHistory.last {
                                withAnimation(.easeOut(duration: 0.12)) {
                                    proxy.scrollTo(last.id, anchor: .bottom)
                                }
                            }
                        }
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: isDrawer ? 10 : 0, style: .continuous))
    }
}

private struct ReplEntryCard: View {
    let entry: ReplHistoryEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(entry.language.shortLabel)
                    .font(Ink.mono(10, weight: .semibold))
                    .foregroundStyle(Ink.faint)
                Spacer()
                Text("\(entry.result.durationMs) ms")
                    .font(Ink.mono(10))
                    .foregroundStyle(Ink.faint)
            }

            Text(entry.result.combinedOutput.isEmpty ? "(ok)" : entry.result.combinedOutput)
                .font(Ink.mono(12))
                .foregroundStyle(entry.result.succeeded ? Ink.primary : Ink.fail)
                .textSelection(.enabled)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Ink.shade)
        .overlay(Rectangle().strokeBorder(Ink.border, lineWidth: 1))
    }
}
