import AppKit
import CoreText
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    private var windowController: BookWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        registerBundledFonts()
        NSApp.setActivationPolicy(.regular)
        NSApp.appearance = model.theme.appearance
        installMainMenu()

        let controller = BookWindowController(model: model)
        self.windowController = controller
        controller.show()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    private func registerBundledFonts() {
        var candidates: [URL] = []
        if let resFonts = Bundle.main.resourceURL?.appendingPathComponent("Fonts") {
            candidates.append(resFonts)
        }
        candidates.append(URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("resources/fonts"))

        for dir in candidates where FileManager.default.fileExists(atPath: dir.path) {
            guard let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { continue }
            for file in files where file.pathExtension.lowercased() == "ttf" || file.pathExtension.lowercased() == "otf" {
                CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
            }
            break
        }
    }

    private func installMainMenu() {
        let mainMenu = NSMenu()

        // App menu
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "About LambdaBook", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide LambdaBook", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: "Quit LambdaBook", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)

        // Edit menu
        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redoItem = NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redoItem.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(redoItem)
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
        mainMenu.addItem(editItem)

        // Go menu (SearchBook shortcuts + REPL toggle)
        let goItem = NSMenuItem()
        let goMenu = NSMenu(title: "Go")
        goMenu.addItem(actionItem("Back", key: "<", mods: .command) { [weak self] in self?.model.goBack() })
        goMenu.addItem(actionItem("Forward", key: ">", mods: .command) { [weak self] in self?.model.goForward() })
        goMenu.addItem(.separator())
        goMenu.addItem(actionItem("Previous Chapter", key: "[", mods: .command) { [weak self] in self?.model.goToPreviousChapter() })
        goMenu.addItem(actionItem("Next Chapter", key: "]", mods: .command) { [weak self] in self?.model.goToNextChapter() })
        goMenu.addItem(.separator())
        goMenu.addItem(actionItem("Preface", key: "0", mods: [.command, .shift]) { [weak self] in self?.model.navigate(to: .chapter("welcome")) })
        goMenu.addItem(actionItem("Exercises", key: "e", mods: [.command, .shift]) { [weak self] in self?.model.navigate(to: .exercises) })
        goMenu.addItem(actionItem("Toggle REPL", key: "j", mods: .command) { [weak self] in self?.model.toggleReplDrawer() })
        goMenu.addItem(actionItem("Toggle REPL (Alt)", key: "r", mods: [.command, .shift]) { [weak self] in self?.model.toggleReplDrawer() })
        goItem.submenu = goMenu
        mainMenu.addItem(goItem)

        // View menu
        let viewItem = NSMenuItem()
        let viewMenu = NSMenu(title: "View")
        viewMenu.addItem(actionItem("Toggle Sidebar", key: "\\", mods: .command) { [weak self] in
            withAnimation(.easeOut(duration: 0.14)) { self?.model.sidebarVisible.toggle() }
        })
        viewMenu.addItem(.separator())
        viewMenu.addItem(actionItem("Larger Text", key: "+", mods: .command) { [weak self] in self?.model.adjustTextScale(by: 1) })
        viewMenu.addItem(actionItem("Smaller Text", key: "-", mods: .command) { [weak self] in self?.model.adjustTextScale(by: -1) })
        viewMenu.addItem(actionItem("Actual Size", key: "0", mods: .command) { [weak self] in self?.model.textScale = 1.0 })
        viewItem.submenu = viewMenu
        mainMenu.addItem(viewItem)

        // Window menu
        let winItem = NSMenuItem()
        let winMenu = NSMenu(title: "Window")
        winMenu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        winMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        winItem.submenu = winMenu
        mainMenu.addItem(winItem)

        NSApp.mainMenu = mainMenu
    }

    private func actionItem(
        _ title: String,
        key: String,
        mods: NSEvent.ModifierFlags,
        _ block: @escaping @MainActor () -> Void
    ) -> NSMenuItem {
        let item = ClosureMenuItem(title: title, keyEquivalent: key, block: block)
        item.keyEquivalentModifierMask = mods
        return item
    }
}

@MainActor
final class ClosureMenuItem: NSMenuItem {
    private let block: @MainActor () -> Void

    init(title: String, keyEquivalent: String, block: @escaping @MainActor () -> Void) {
        self.block = block
        super.init(title: title, action: #selector(fire), keyEquivalent: keyEquivalent)
        self.target = self
    }

    required init(coder: NSCoder) { fatalError() }

    @objc private func fire() { block() }
}
