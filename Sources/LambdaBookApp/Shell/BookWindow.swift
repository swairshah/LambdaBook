import AppKit
import SwiftUI

/// Borderless paper-to-the-edges window, inspired by Tiro's LibraryWindow.
/// Handles core navigation and REPL toggle shortcuts directly so they work even when a code editor has focus.
@MainActor
final class BookWindowController: NSObject, NSWindowDelegate {
    private let model: AppModel
    private var window: BookWindow?

    init(model: AppModel) {
        self.model = model
    }

    func show() {
        if window == nil {
            let win = BookWindow(model: model)
            let hosting = NSHostingView(rootView: RootView(model: model))
            hosting.sizingOptions = []
            win.contentView = hosting
            win.delegate = self
            win.contentMinSize = NSSize(width: 920, height: 600)
            let visible = NSScreen.main?.visibleFrame.size ?? CGSize(width: 1440, height: 900)
            win.setContentSize(NSSize(width: min(1320, visible.width - 80), height: min(860, visible.height - 60)))
            win.center()
            win.setFrameAutosaveName("LambdaBookMainWindow")
            self.window = win
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

final class BookWindow: NSWindow {
    private let model: AppModel

    init(model: AppModel) {
        self.model = model
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 1280, height: 840),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        title = "LambdaBook"
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isReleasedWhenClosed = false
        backgroundColor = Ink.pageNS
        tabbingMode = .disallowed
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        let key = event.charactersIgnoringModifiers?.lowercased()

        // Always-available toggles: ⌘J or ⇧⌘R toggles the IDE drawer; ⌘\ toggles book sidebar
        if (flags == .command && key == "j") || (flags == [.command, .shift] && key == "r") {
            model.toggleReplDrawer()
            return true
        }
        if flags == .command && key == "\\" {
            withAnimation(.easeOut(duration: 0.14)) { model.sidebarVisible.toggle() }
            return true
        }

        // VS Code-like IDE shortcuts — ONLY active while the IDE is open!
        if model.isIdeActive {
            if flags == .command && key == "p" {
                model.ideQuickOpenPresented.toggle()
                return true
            }
            if flags == .command && key == "b" {
                withAnimation(.easeOut(duration: 0.14)) { model.ideShowFiles.toggle() }
                return true
            }
            if flags == .command && key == "n" {
                model.ideShowFiles = true
                model.ideCreatingFile = true
                return true
            }
            if flags == .command && key == "w" {
                model.closeIdeTab(model.ideActiveFile)
                return true
            }
            if flags == .command && key == "s" {
                model.saveIdeActiveFile()
                return true
            }
            if flags == [.command, .option] && event.keyCode == 123 { // ⌥⌘←
                model.stepIdeTab(-1)
                return true
            }
            if flags == [.command, .option] && event.keyCode == 124 { // ⌥⌘→
                model.stepIdeTab(1)
                return true
            }
        }

        return super.performKeyEquivalent(with: event)
    }
}
