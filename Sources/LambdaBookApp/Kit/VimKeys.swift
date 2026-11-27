import AppKit
import SwiftUI

/// SearchBook's exact Vim-style navigation for the reading window:
///   j / k     scroll page down / up
///   ⌃j / ⌃k   next / previous chapter
/// Ignored whenever a text field or code editor has focus.
enum VimKeyAction: Equatable {
    case scrollDown, scrollUp, nextPage, previousPage

    static func action(characters: String?, modifiers: NSEvent.ModifierFlags) -> VimKeyAction? {
        let mods = modifiers.intersection([.command, .option, .control, .shift])
        guard let c = characters?.lowercased(), c.count == 1 else { return nil }
        switch (c, mods) {
        case ("j", []): return .scrollDown
        case ("k", []): return .scrollUp
        case ("j", [.control]): return .nextPage
        case ("k", [.control]): return .previousPage
        default: return nil
        }
    }

    static func focusTakesText(_ responder: NSResponder?) -> Bool {
        responder is NSText || responder is NSTextField || responder is NSSearchField
    }
}

struct VimKeyMonitor: NSViewRepresentable {
    let model: AppModel

    func makeNSView(context: Context) -> MonitorView {
        let view = MonitorView()
        view.handler = { [weak model] action in
            guard let model else { return }
            switch action {
            case .scrollDown: model.scrollLines(1)
            case .scrollUp: model.scrollLines(-1)
            case .nextPage: model.goToNextChapter()
            case .previousPage: model.goToPreviousChapter()
            }
        }
        return view
    }

    func updateNSView(_ nsView: MonitorView, context: Context) {}

    final class MonitorView: NSView {
        var handler: ((VimKeyAction) -> Void)?
        private var monitor: Any?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self,
                      let window = self.window,
                      event.window === window,
                      window.attachedSheet == nil,
                      !VimKeyAction.focusTakesText(window.firstResponder),
                      let action = VimKeyAction.action(
                        characters: event.charactersIgnoringModifiers,
                        modifiers: event.modifierFlags
                      )
                else { return event }
                self.handler?(action)
                return nil
            }
        }
    }
}

/// Non-observed scroll metrics box so tracking scroll geometry never triggers SwiftUI view body re-renders.
@MainActor
final class ScrollMetricsBox {
    var offset: CGFloat = 0
    var maxOffset: CGFloat = 0
}

struct VimLineScrolling: ViewModifier {
    let model: AppModel
    @State private var position = ScrollPosition(edge: .top)
    @State private var metrics = ScrollMetricsBox()

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onScrollGeometryChange(for: [CGFloat].self) { g in
                [
                    g.contentOffset.y + g.contentInsets.top,
                    max(0, g.contentSize.height - g.containerSize.height + g.contentInsets.top + g.contentInsets.bottom),
                ]
            } action: { _, v in
                metrics.offset = v[0]
                metrics.maxOffset = v[1]
            }
            .onChange(of: model.lineScrollRequest) { _, request in
                guard let request else { return }
                let target = min(max(metrics.offset + request.delta, 0), metrics.maxOffset)
                withAnimation(.easeOut(duration: 0.08)) {
                    position.scrollTo(y: target)
                }
            }
    }
}

extension View {
    func vimLineScrolling(model: AppModel) -> some View {
        modifier(VimLineScrolling(model: model))
    }
}
