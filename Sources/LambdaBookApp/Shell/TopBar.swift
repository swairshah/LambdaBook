import LambdaCore
import SwiftUI

/// Quiet paper top bar replacing macOS's heavy toolbar pills.
struct TopBar: View {
    @Bindable var model: AppModel

    var body: some View {
        ZStack {
            WindowDragArea()

            HStack(spacing: 8) {
                // Leave room for traffic lights when sidebar is hidden
                if !model.sidebarVisible {
                    Spacer().frame(width: 66)
                }

                GhostTextButton(label: model.sidebarVisible ? "Hide Index" : "Index", help: "Toggle sidebar (⌘\\)") {
                    withAnimation(.easeOut(duration: 0.16)) {
                        model.sidebarVisible.toggle()
                    }
                }

                HStack(spacing: 2) {
                    GhostTextButton(label: "←", help: "Back (⌘<)", disabled: !model.canGoBack) {
                        model.goBack()
                    }
                    GhostTextButton(label: "→", help: "Forward (⌘>)", disabled: !model.canGoForward) {
                        model.goForward()
                    }
                }

                breadcrumb
                    .padding(.leading, 4)

                Spacer()

                if let ch = model.currentChapter, ch.isCompletable {
                    let done = model.isCompleted(ch.id)
                    GhostTextButton(label: done ? "✓ Read" : "Mark read", help: "Toggle chapter completion") {
                        model.toggleCompleted(ch.id)
                    }
                }

                if model.route != .repl {
                    QuietButton(title: model.replDrawerOpen ? "Close IDE  ⌘J" : "IDE  ⌘J", active: model.replDrawerOpen) {
                        withAnimation(.easeOut(duration: 0.14)) {
                            model.toggleReplDrawer()
                        }
                    }
                    .help("Toggle mini-IDE drawer (⌘J or ⇧⌘R)")
                }
            }
            .padding(.horizontal, 14)
        }
        .frame(height: 44)
        .background(Ink.page)
    }

    @ViewBuilder
    private var breadcrumb: some View {
        HStack(spacing: 6) {
            switch model.route {
            case .exercises:
                Text("Practice").foregroundStyle(Ink.faint)
                Text("·").foregroundStyle(Ink.faint)
                Text("Exercises").foregroundStyle(Ink.primary).fontWeight(.medium)
            case .repl:
                Text("Practice").foregroundStyle(Ink.faint)
                Text("·").foregroundStyle(Ink.faint)
                Text("Multi-Language REPL").foregroundStyle(Ink.primary).fontWeight(.medium)
            case .chapter:
                if let ch = model.currentChapter {
                    if let part = ch.part {
                        Text("Part \(part.numeral)").foregroundStyle(Ink.faint)
                        Text("·").foregroundStyle(Ink.faint)
                    }
                    Text(ch.title)
                        .foregroundStyle(Ink.primary)
                        .fontWeight(.medium)
                        .lineLimit(1)
                    if let pos = model.book.progressPosition(of: ch.id) {
                        Text("\(pos.index)/\(pos.total)")
                            .font(Ink.mono(11))
                            .foregroundStyle(Ink.faint)
                            .padding(.leading, 2)
                    }
                }
            }
        }
        .font(Ink.sans(12.5))
    }
}
