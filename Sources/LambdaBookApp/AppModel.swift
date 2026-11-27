import AppKit
import Foundation
import LambdaCore
import Observation

enum AppRoute: Equatable, Hashable {
    case chapter(String)
    case exercises
    case repl
}

struct ScrollDeltaRequest: Equatable {
    let id = UUID()
    let delta: CGFloat
}

struct ReplHistoryEntry: Identifiable, Equatable {
    let id = UUID()
    let language: ProgrammingLanguage
    let code: String
    let result: ExecutionResult
}

@MainActor
@Observable
final class AppModel {
    let book: Book = .lambdaBook
    let math = MathRenderer()
    let runner = LanguageRunner()
    let workspace = WorkspaceManager()

    var route: AppRoute = .chapter("welcome")
    var historyBack: [AppRoute] = []
    var historyForward: [AppRoute] = []

    var sidebarVisible: Bool = true
    var replDrawerOpen: Bool = false
    var textScale: Double = 1.0 {
        didSet { UserDefaults.standard.set(textScale, forKey: "lb.textScale") }
    }
    var theme: AppTheme = .system {
        didSet {
            UserDefaults.standard.set(theme.rawValue, forKey: "lb.theme")
            NSApp.appearance = theme.appearance
        }
    }

    var completedChapters: Set<String> = []
    var passedExercises: Set<String> = []
    var exerciseDrafts: [String: String] = [:]

    var lineScrollRequest: ScrollDeltaRequest?
    var scrollToHeadingID: String?

    // Mini-IDE state (per-language multi-file workspace)
    var ideLanguage: ProgrammingLanguage = .scheme
    var ideFiles: [WorkspaceFile] = []
    var ideOpenTabs: [String] = []
    var ideActiveFile: String = ""
    var ideActiveContent: String = ""
    var ideShowFiles: Bool = true
    var ideCreatingFile: Bool = false
    var ideQuickOpenPresented: Bool = false
    var ideRunning: Bool = false
    var ideLastResult: ExecutionResult? = nil
    var ideLastSavedFlash: Bool = false
    var replFocusToken: Int = 0

    var isIdeActive: Bool {
        replDrawerOpen || route == .repl
    }

    // Legacy REPL fields kept for compatibility if referenced
    var replLanguage: ProgrammingLanguage {
        get { ideLanguage }
        set { selectIdeLanguage(newValue) }
    }
    var replCode: String {
        get { ideActiveContent }
        set { updateIdeActiveContent(newValue) }
    }
    var replHistory: [ReplHistoryEntry] = []
    var replRunning: Bool { ideRunning }

    // Loaded content
    private(set) var documents: [String: GwerndownDocument] = [:]
    private(set) var exercises: [String: Exercise] = [:]
    private(set) var orderedExercises: [Exercise] = []

    init() {
        let savedScale = UserDefaults.standard.double(forKey: "lb.textScale")
        if savedScale >= 0.8 && savedScale <= 1.6 { textScale = savedScale }
        if let rawTheme = UserDefaults.standard.string(forKey: "lb.theme"),
           let t = AppTheme(rawValue: rawTheme) {
            theme = t
        }
        if let saved = UserDefaults.standard.array(forKey: "lb.completed") as? [String] {
            completedChapters = Set(saved)
        }
        if let savedEx = UserDefaults.standard.array(forKey: "lb.passedEx") as? [String] {
            passedExercises = Set(savedEx)
        }
        loadContent()
        loadIdeWorkspace(for: ideLanguage)
    }

    // MARK: - Content Loading

    private func loadContent() {
        guard let contentURL = Self.resolveContentURL() else { return }

        // Load chapters
        let chaptersDir = contentURL.appendingPathComponent("chapters")
        for ch in book.chapters {
            let fileURL = chaptersDir.appendingPathComponent(ch.filename)
            if let source = try? String(contentsOf: fileURL, encoding: .utf8) {
                documents[ch.id] = GwerndownParser.parse(source)
            }
        }

        // Load exercises
        let exURL = contentURL.appendingPathComponent("exercises/exercises.json")
        if let data = try? Data(contentsOf: exURL),
           let list = try? JSONDecoder().decode([Exercise].self, from: data) {
            orderedExercises = list
            for ex in list {
                exercises[ex.id] = ex
            }
        }
    }

    private static func resolveContentURL() -> URL? {
        // 1. Inside .app bundle Contents/Resources/Content
        if let bundled = Bundle.main.resourceURL?.appendingPathComponent("Content"),
           FileManager.default.fileExists(atPath: bundled.path) {
            return bundled
        }
        // 2. Relative to current working directory (swift run)
        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Content")
        if FileManager.default.fileExists(atPath: cwd.path) {
            return cwd
        }
        // 3. Walk up from executable path
        var dir = Bundle.main.bundleURL.deletingLastPathComponent()
        for _ in 0..<6 {
            let candidate = dir.appendingPathComponent("Content")
            if FileManager.default.fileExists(atPath: candidate.path) {
                return candidate
            }
            dir = dir.deletingLastPathComponent()
        }
        return nil
    }

    // MARK: - Navigation

    var currentChapter: ChapterEntry? {
        if case .chapter(let id) = route { return book.chapter(id: id) }
        return nil
    }

    var currentDocument: GwerndownDocument? {
        if case .chapter(let id) = route { return documents[id] }
        return nil
    }

    var canGoBack: Bool { !historyBack.isEmpty }
    var canGoForward: Bool { !historyForward.isEmpty }

    func navigate(to target: AppRoute, recordHistory: Bool = true) {
        guard target != route else { return }
        if recordHistory {
            historyBack.append(route)
            historyForward.removeAll()
        }
        route = target
    }

    func goBack() {
        guard let prev = historyBack.popLast() else { return }
        historyForward.append(route)
        route = prev
    }

    func goForward() {
        guard let next = historyForward.popLast() else { return }
        historyBack.append(route)
        route = next
    }

    func goToNextChapter() {
        guard case .chapter(let id) = route, let next = book.chapter(after: id) else { return }
        navigate(to: .chapter(next.id))
    }

    func goToPreviousChapter() {
        guard case .chapter(let id) = route, let prev = book.chapter(before: id) else { return }
        navigate(to: .chapter(prev.id))
    }

    func scrollLines(_ direction: CGFloat) {
        lineScrollRequest = ScrollDeltaRequest(delta: direction * 96)
    }

    func adjustTextScale(by step: Int) {
        let next = (textScale + Double(step) * 0.1).clamped(to: 0.8...1.5)
        textScale = (next * 10).rounded() / 10
    }

    // MARK: - Progress

    func isCompleted(_ chapterID: String) -> Bool {
        completedChapters.contains(chapterID)
    }

    func toggleCompleted(_ chapterID: String) {
        if completedChapters.contains(chapterID) {
            completedChapters.remove(chapterID)
        } else {
            completedChapters.insert(chapterID)
        }
        UserDefaults.standard.set(Array(completedChapters), forKey: "lb.completed")
    }

    var completedCount: Int {
        book.completableIDs.filter { completedChapters.contains($0) }.count
    }

    var completionFraction: Double {
        let total = book.completableIDs.count
        guard total > 0 else { return 0 }
        return Double(completedCount) / Double(total)
    }

    func markExercisePassed(_ id: String) {
        passedExercises.insert(id)
        UserDefaults.standard.set(Array(passedExercises), forKey: "lb.passedEx")
    }

    func draft(for exercise: Exercise) -> String {
        exerciseDrafts[exercise.id] ?? exercise.starterCode
    }

    func setDraft(_ code: String, for id: String) {
        exerciseDrafts[id] = code
    }

    // MARK: - Mini-IDE Workspace

    func loadIdeWorkspace(for language: ProgrammingLanguage) {
        ideLanguage = language
        let files = workspace.listFiles(for: language)
        ideFiles = files
        if let first = files.first {
            ideOpenTabs = files.prefix(3).map(\.name)
            ideActiveFile = first.name
            ideActiveContent = workspace.readFile(name: first.name, language: language)
        } else {
            ideOpenTabs = []
            ideActiveFile = ""
            ideActiveContent = ""
        }
        ideLastResult = nil
    }

    func selectIdeLanguage(_ lang: ProgrammingLanguage) {
        guard lang != ideLanguage else { return }
        saveIdeActiveFile()
        loadIdeWorkspace(for: lang)
        replFocusToken += 1
    }

    func openIdeFile(_ name: String) {
        saveIdeActiveFile()
        if !ideOpenTabs.contains(name) {
            ideOpenTabs.append(name)
        }
        ideActiveFile = name
        ideActiveContent = workspace.readFile(name: name, language: ideLanguage)
        replFocusToken += 1
    }

    func closeIdeTab(_ name: String) {
        guard ideOpenTabs.count > 1 else { return }
        if name == ideActiveFile { saveIdeActiveFile() }
        if let idx = ideOpenTabs.firstIndex(of: name) {
            ideOpenTabs.remove(at: idx)
            if ideActiveFile == name {
                let nextName = ideOpenTabs[min(idx, ideOpenTabs.count - 1)]
                ideActiveFile = nextName
                ideActiveContent = workspace.readFile(name: nextName, language: ideLanguage)
            }
        }
    }

    func stepIdeTab(_ delta: Int) {
        guard ideOpenTabs.count > 1, let idx = ideOpenTabs.firstIndex(of: ideActiveFile) else { return }
        let next = (idx + delta + ideOpenTabs.count) % ideOpenTabs.count
        openIdeFile(ideOpenTabs[next])
    }

    func createIdeFile(named rawName: String) {
        saveIdeActiveFile()
        guard let created = workspace.createFile(name: rawName, language: ideLanguage) else { return }
        ideFiles = workspace.listFiles(for: ideLanguage)
        openIdeFile(created.name)
    }

    func deleteIdeFile(_ name: String) {
        guard ideFiles.count > 1 else { return }
        workspace.deleteFile(name: name, language: ideLanguage)
        ideOpenTabs.removeAll { $0 == name }
        ideFiles = workspace.listFiles(for: ideLanguage)
        if ideActiveFile == name, let first = ideFiles.first {
            openIdeFile(first.name)
        }
    }

    func resetIdeWorkspace() {
        workspace.resetWorkspace(for: ideLanguage)
        loadIdeWorkspace(for: ideLanguage)
        replFocusToken += 1
    }

    func updateIdeActiveContent(_ text: String) {
        ideActiveContent = text
        guard !ideActiveFile.isEmpty else { return }
        workspace.writeFile(name: ideActiveFile, content: text, language: ideLanguage)
    }

    func saveIdeActiveFile() {
        guard !ideActiveFile.isEmpty else { return }
        workspace.writeFile(name: ideActiveFile, content: ideActiveContent, language: ideLanguage)
        ideLastSavedFlash = true
        Task {
            try? await Task.sleep(for: .milliseconds(900))
            ideLastSavedFlash = false
        }
    }

    func allIdeWorkspaceSources() -> [String] {
        ideFiles.map { file in
            file.name == ideActiveFile ? ideActiveContent : workspace.readFile(name: file.name, language: ideLanguage)
        }
    }

    func runIdeProject() {
        guard !ideActiveFile.isEmpty, !ideRunning else { return }
        saveIdeActiveFile()
        let root = workspace.rootURL(for: ideLanguage)
        let active = ideActiveFile
        let lang = ideLanguage
        ideRunning = true
        Task {
            let result = await runner.runProject(rootURL: root, activeFile: active, language: lang)
            ideLastResult = result
            ideRunning = false
        }
    }

    func selectReplLanguage(_ lang: ProgrammingLanguage) {
        selectIdeLanguage(lang)
    }

    func openInRepl(code: String, language: ProgrammingLanguage) {
        if ideLanguage != language {
            selectIdeLanguage(language)
        }
        let ext = language == .scala ? "sc" : language.fileExtension
        let scratchName = "scratch.\(ext)"
        if let f = workspace.createFile(name: scratchName, language: language, initialContent: code) {
            workspace.writeFile(name: f.name, content: code, language: language)
            ideFiles = workspace.listFiles(for: language)
            openIdeFile(f.name)
        }
        replDrawerOpen = true
        replFocusToken += 1
    }

    func toggleReplDrawer() {
        if route == .repl {
            goBack()
            NSApp.keyWindow?.makeFirstResponder(nil)
        } else {
            replDrawerOpen.toggle()
            if replDrawerOpen {
                replFocusToken += 1
            } else {
                ideQuickOpenPresented = false
                ideCreatingFile = false
                NSApp.keyWindow?.makeFirstResponder(nil)
            }
        }
    }

    func runRepl() {
        runIdeProject()
    }

    func clearRepl() {
        ideLastResult = nil
    }
}

private extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
