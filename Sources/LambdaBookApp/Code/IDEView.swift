import LambdaCore
import SwiftUI

/// Mini-IDE panel with per-language project roots, multi-file explorer & tabs,
/// VS Code-style editor (autocomplete, auto-indent, line numbers), and Result/Error console.
struct IDEView: View {
    @Bindable var model: AppModel
    let isDrawer: Bool

    @State private var editorFraction: CGFloat = 0.68
    @State private var newFileName: String = ""
    @State private var quickOpenQuery: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            topLanguageBar
            Rectangle().fill(Ink.border).frame(height: 1)
            projectPathStrip
            Rectangle().fill(Ink.border).frame(height: 1)

            // Main IDE body: optional file explorer + (tabs + editor + output)
            HStack(spacing: 0) {
                if model.ideShowFiles {
                    fileExplorer
                    Rectangle().fill(Ink.border).frame(width: 1)
                }

                VStack(spacing: 0) {
                    tabBar
                    Rectangle().fill(Ink.border).frame(height: 1)
                    editorAndOutput
                }
            }
        }
        .overlay {
            if model.ideQuickOpenPresented {
                quickOpenOverlay
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: isDrawer ? 10 : 0, style: .continuous))
    }

    // MARK: - Top Language / Project Root Switcher

    private var topLanguageBar: some View {
        HStack(spacing: 6) {
            Text("IDE")
                .font(Ink.sans(10.5, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(Ink.faint)

            HStack(spacing: 4) {
                ForEach(ProgrammingLanguage.allCases) { lang in
                    QuietButton(title: lang.displayName, active: model.ideLanguage == lang) {
                        model.selectIdeLanguage(lang)
                    }
                }
            }

            Spacer()

            GhostTextButton(label: model.ideShowFiles ? "Files" : "Show Files", help: "Toggle files (⌘B)") {
                withAnimation(.easeOut(duration: 0.14)) { model.ideShowFiles.toggle() }
            }

            if isDrawer {
                GhostTextButton(label: "×", help: "Close IDE (⌘J or ⇧⌘R)") {
                    withAnimation(.easeOut(duration: 0.14)) { model.toggleReplDrawer() }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var projectPathStrip: some View {
        HStack(spacing: 8) {
            let rootName = "Workspaces/\(model.ideLanguage.rawValue)/"
            Text(rootName)
                .font(Ink.mono(10.5))
                .foregroundStyle(Ink.faint)
                .lineLimit(1)

            if model.ideLastSavedFlash {
                Text("Saved")
                    .font(Ink.mono(10))
                    .foregroundStyle(Ink.pass)
            }

            Spacer()

            GhostTextButton(label: "+ File", help: "New file (⌘N)") {
                model.ideCreatingFile = true
                model.ideShowFiles = true
            }
            GhostTextButton(label: "Reset Project", help: "Reset starter files for \(model.ideLanguage.displayName)") {
                model.resetIdeWorkspace()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(Ink.shade)
    }

    // MARK: - File Explorer

    private var fileExplorer: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("FILES")
                .font(Ink.sans(9.5, weight: .semibold))
                .tracking(1.1)
                .foregroundStyle(Ink.faint)
                .padding(.horizontal, 10)
                .padding(.top, 8)
                .padding(.bottom, 6)

            if model.ideCreatingFile {
                HStack(spacing: 4) {
                    TextField("name.\(model.ideLanguage == .scala ? "scala" : model.ideLanguage.fileExtension)", text: $newFileName)
                        .textFieldStyle(.plain)
                        .font(Ink.mono(11.5))
                        .padding(5)
                        .background(Ink.page)
                        .overlay(Rectangle().strokeBorder(Ink.rule, lineWidth: 1))
                        .onSubmit {
                            model.createIdeFile(named: newFileName)
                            newFileName = ""
                            model.ideCreatingFile = false
                        }
                        .onExitCommand {
                            newFileName = ""
                            model.ideCreatingFile = false
                        }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 6)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(model.ideFiles) { file in
                        let active = file.name == model.ideActiveFile
                        HStack(spacing: 4) {
                            Button {
                                model.openIdeFile(file.name)
                            } label: {
                                Text(file.name)
                                    .font(Ink.mono(11.5, weight: active ? .semibold : .regular))
                                    .foregroundStyle(active ? Ink.primary : Ink.secondary)
                                    .lineLimit(1)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.vertical, 4.5)
                                    .padding(.leading, 8)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if model.ideFiles.count > 1 {
                                Button("×") {
                                    model.deleteIdeFile(file.name)
                                }
                                .buttonStyle(.plain)
                                .font(Ink.mono(11))
                                .foregroundStyle(Ink.faint)
                                .padding(.trailing, 6)
                                .help("Delete \(file.name)")
                            }
                        }
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(active ? Ink.fillStrong : .clear)
                        )
                    }
                }
                .padding(.horizontal, 6)
            }

            Spacer()
        }
        .frame(width: 146)
        .background(Ink.margin)
    }

    // MARK: - Open File Tabs

    private var tabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                ForEach(model.ideOpenTabs, id: \.self) { name in
                    let active = name == model.ideActiveFile
                    HStack(spacing: 6) {
                        Button {
                            model.openIdeFile(name)
                        } label: {
                            Text(name)
                                .font(Ink.mono(11.5, weight: active ? .semibold : .regular))
                                .foregroundStyle(active ? Ink.primary : Ink.secondary)
                        }
                        .buttonStyle(.plain)

                        if model.ideOpenTabs.count > 1 {
                            Button("×") {
                                model.closeIdeTab(name)
                            }
                            .buttonStyle(.plain)
                            .font(Ink.mono(10.5))
                            .foregroundStyle(Ink.faint)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(active ? Ink.page : Ink.shade)
                    .overlay(alignment: .trailing) { Rectangle().fill(Ink.border).frame(width: 1) }
                }
            }
        }
        .frame(height: 29)
        .background(Ink.shade)
    }

    // MARK: - Editor + Resizable Output

    private var editorAndOutput: some View {
        GeometryReader { geo in
            let totalH = max(240, geo.size.height)
            let barH: CGFloat = 38
            let handleH: CGFloat = 8
            let usableH = max(160, totalH - barH - handleH)
            let effFrac = model.ideLastResult == nil ? max(editorFraction, 0.78) : editorFraction
            let editorH = max(140, min(usableH - 70, usableH * effFrac))
            let outputH = max(70, usableH - editorH)

            VStack(spacing: 0) {
                IDECodeEditor(
                    text: Binding(
                        get: { model.ideActiveContent },
                        set: { model.updateIdeActiveContent($0) }
                    ),
                    language: model.ideLanguage,
                    workspaceSources: { model.allIdeWorkspaceSources() },
                    fontSize: 13,
                    focusToken: model.replFocusToken,
                    onRun: { model.runIdeProject() },
                    onSave: { model.saveIdeActiveFile() }
                )
                .frame(height: editorH)
                .background(Ink.page)
                .clipped()

                // Run / Status Bar
                HStack(spacing: 8) {
                    InkButton(title: model.ideRunning ? "Running…" : "Run", disabled: model.ideRunning) {
                        model.runIdeProject()
                    }
                    KeyChip("⌘↩")

                    if let res = model.ideLastResult {
                        Text(res.succeeded ? "OK · \(res.durationMs) ms" : "Error · \(res.durationMs) ms")
                            .font(Ink.mono(11, weight: .medium))
                            .foregroundStyle(res.succeeded ? Ink.pass : Ink.fail)
                    }

                    Spacer()

                    if model.ideLastResult != nil {
                        GhostTextButton(label: "Clear") { model.ideLastResult = nil }
                    }
                }
                .padding(.horizontal, 12)
                .frame(height: barH)
                .background(Ink.shade)
                .overlay(alignment: .top) { Rectangle().fill(Ink.border).frame(height: 1) }

                // Draggable resize divider
                ZStack {
                    Ink.shade
                    Capsule().fill(Ink.rule).frame(width: 32, height: 3)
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
                            editorFraction = min(max(nextH / usableH, 0.25), 0.86)
                        }
                )

                // Clean Result / Error Output Pane
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        if let res = model.ideLastResult {
                            if !res.succeeded {
                                Text("ERROR")
                                    .font(Ink.mono(10, weight: .semibold))
                                    .tracking(1.0)
                                    .foregroundStyle(Ink.fail)
                            } else {
                                Text("RESULT")
                                    .font(Ink.mono(10, weight: .semibold))
                                    .tracking(1.0)
                                    .foregroundStyle(Ink.faint)
                            }
                            Text(res.combinedOutput.isEmpty ? "(no output)" : res.combinedOutput)
                                .font(Ink.mono(12))
                                .foregroundStyle(res.succeeded ? Ink.primary : Ink.fail)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            Text("Press ⌘↩ to run \(model.ideActiveFile) in \(model.ideLanguage.displayName). Press ⌃Space for autocomplete.")
                                .font(Ink.serif(13.5, italic: true))
                                .foregroundStyle(Ink.faint)
                        }
                    }
                    .padding(12)
                }
                .frame(height: outputH)
                .background(Ink.page)
            }
        }
    }

    // MARK: - Quick Open Overlay (⌘P)

    private var quickOpenOverlay: some View {
        let matches = model.ideFiles.filter {
            quickOpenQuery.isEmpty || $0.name.localizedCaseInsensitiveContains(quickOpenQuery)
        }
        return ZStack(alignment: .top) {
            Color.black.opacity(0.18)
                .onTapGesture { model.ideQuickOpenPresented = false }

            VStack(alignment: .leading, spacing: 0) {
                TextField("Switch file…", text: $quickOpenQuery)
                    .textFieldStyle(.plain)
                    .font(Ink.mono(12.5))
                    .padding(10)
                    .onSubmit {
                        if let first = matches.first {
                            model.openIdeFile(first.name)
                        }
                        quickOpenQuery = ""
                        model.ideQuickOpenPresented = false
                    }
                    .onExitCommand {
                        quickOpenQuery = ""
                        model.ideQuickOpenPresented = false
                    }

                Rectangle().fill(Ink.border).frame(height: 1)

                ForEach(matches) { file in
                    Button {
                        model.openIdeFile(file.name)
                        quickOpenQuery = ""
                        model.ideQuickOpenPresented = false
                    } label: {
                        Text(file.name)
                            .font(Ink.mono(12))
                            .foregroundStyle(Ink.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(Ink.cardElevated)
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Ink.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .frame(width: 280)
            .padding(.top, 48)
        }
    }
}
