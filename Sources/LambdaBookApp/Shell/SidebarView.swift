import LambdaCore
import SwiftUI

/// Minimalistic Gwern + Tiro sidebar: zero icon clutter, crisp hierarchy, subtle Ink.margin surface.
struct SidebarView: View {
    @Bindable var model: AppModel
    @State private var settingsOpen = false

    static let width: CGFloat = 258

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Room for macOS traffic lights + window dragging
            WindowDragArea()
                .frame(height: 44)

            // Book title header
            VStack(alignment: .leading, spacing: 2) {
                Text("λ  LAMBDABOOK")
                    .font(Ink.sans(11.5, weight: .semibold))
                    .tracking(1.6)
                    .foregroundStyle(Ink.primary)
                Text("First Principles of FP")
                    .font(Ink.serif(12))
                    .italic()
                    .foregroundStyle(Ink.faint)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 14)

            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 18) {
                    // Preface
                    if let welcome = model.book.chapter(id: "welcome") {
                        chapterBlock(welcome)
                    }

                    // Parts I - IV
                    ForEach(BookPart.allCases, id: \.self) { part in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text("PART \(part.numeral)")
                                    .font(Ink.sans(10, weight: .semibold))
                                    .tracking(1.2)
                                    .foregroundStyle(Ink.faint)
                                Text("·")
                                    .foregroundStyle(Ink.faint)
                                Text(part.title)
                                    .font(Ink.sans(11, weight: .medium))
                                    .foregroundStyle(Ink.secondary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.bottom, 4)

                            ForEach(model.book.chapters.filter { $0.part == part }) { chapter in
                                chapterBlock(chapter)
                            }
                        }
                    }

                    // Practice section (same structure as SearchBook's Code section)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("PRACTICE")
                            .font(Ink.sans(10, weight: .semibold))
                            .tracking(1.2)
                            .foregroundStyle(Ink.faint)
                            .padding(.horizontal, 10)
                            .padding(.bottom, 4)

                        SidebarRow(
                            title: "Exercises",
                            trailing: "\(model.passedExercises.count)/\(model.orderedExercises.count)",
                            selected: model.route == .exercises
                        ) {
                            model.navigate(to: .exercises)
                        }

                        SidebarRow(
                            title: "Workspace IDE",
                            trailing: "⌘J",
                            selected: model.route == .repl
                        ) {
                            model.navigate(to: .repl)
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 16)
            }
            .scrollIndicators(.never)

            Rectangle()
                .fill(Ink.border)
                .frame(height: 1)

            footer
        }
        .frame(width: Self.width)
        .frame(maxHeight: .infinity)
        .background(Ink.margin)
    }

    @ViewBuilder
    private func chapterBlock(_ chapter: ChapterEntry) -> some View {
        let isSelected = model.route == .chapter(chapter.id)
        let isDone = model.isCompleted(chapter.id)
        let prefix = chapter.number.map { String(format: "%02d", $0) }

        SidebarRow(
            prefix: prefix,
            title: chapter.title,
            trailing: isDone ? "✓" : nil,
            selected: isSelected
        ) {
            model.navigate(to: .chapter(chapter.id))
        }

        // Expand section headings under the active chapter (Gwern floating TOC meets SearchBook subpages)
        if isSelected, let doc = model.documents[chapter.id], !doc.headings.isEmpty {
            VStack(alignment: .leading, spacing: 1) {
                ForEach(doc.headings.filter { $0.level == 2 }) { h in
                    Button {
                        model.scrollToHeadingID = h.id
                    } label: {
                        Text(h.title)
                            .font(Ink.sans(11.5))
                            .foregroundStyle(Ink.secondary)
                            .lineLimit(1)
                            .padding(.leading, 30)
                            .padding(.trailing, 10)
                            .padding(.vertical, 3.5)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.bottom, 4)
        }
    }

    private var footer: some View {
        let percent = Int((model.completionFraction * 100).rounded())
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("Progress")
                    Spacer()
                    Text("\(percent)%").monospacedDigit()
                }
                .font(Ink.sans(11, weight: .medium))
                .foregroundStyle(Ink.secondary)

                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Ink.fillStrong)
                        Capsule()
                            .fill(Ink.primary)
                            .frame(width: max(0, g.size.width * model.completionFraction))
                    }
                }
                .frame(height: 3)
            }

            Button {
                settingsOpen.toggle()
            } label: {
                Text("Aa")
                    .font(Ink.serif(13, weight: .medium))
                    .foregroundStyle(Ink.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Ink.fill))
            }
            .buttonStyle(Press())
            .help("Reading settings")
            .popover(isPresented: $settingsOpen, arrowEdge: .top) {
                ReadingSettingsPopover(model: model)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

private struct SidebarRow: View {
    var prefix: String? = nil
    let title: String
    var trailing: String? = nil
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let prefix {
                    Text(prefix)
                        .font(Ink.mono(10.5))
                        .foregroundStyle(selected ? Ink.secondary : Ink.faint)
                        .frame(width: 18, alignment: .trailing)
                }
                Text(title)
                    .font(Ink.sans(12.5, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Ink.primary : Ink.secondary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if let trailing {
                    Text(trailing)
                        .font(Ink.mono(10.5))
                        .foregroundStyle(Ink.faint)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(selected ? Ink.fillStrong : (hovering ? Ink.fill : .clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

private struct ReadingSettingsPopover: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("TEXT SIZE")
                    .font(Ink.sans(10, weight: .semibold))
                    .tracking(1.1)
                    .foregroundStyle(Ink.faint)
                HStack(spacing: 8) {
                    QuietButton(title: "A−") { model.adjustTextScale(by: -1) }
                    Text("\(Int((model.textScale * 100).rounded()))%")
                        .font(Ink.mono(12))
                        .foregroundStyle(Ink.primary)
                        .frame(width: 44)
                    QuietButton(title: "A+") { model.adjustTextScale(by: 1) }
                    Spacer()
                    GhostTextButton(label: "Reset") { model.textScale = 1.0 }
                }
            }

            Rectangle().fill(Ink.border).frame(height: 1)

            VStack(alignment: .leading, spacing: 8) {
                Text("PAPER")
                    .font(Ink.sans(10, weight: .semibold))
                    .tracking(1.1)
                    .foregroundStyle(Ink.faint)
                HStack(spacing: 6) {
                    ForEach(AppTheme.allCases) { t in
                        QuietButton(title: t.label, active: model.theme == t) {
                            model.theme = t
                        }
                    }
                }
            }

            Rectangle().fill(Ink.border).frame(height: 1)

            VStack(alignment: .leading, spacing: 5) {
                Text("SHORTCUTS")
                    .font(Ink.sans(10, weight: .semibold))
                    .tracking(1.1)
                    .foregroundStyle(Ink.faint)
                shortcutRow("Scroll", keys: ["j", "k"])
                shortcutRow("Next / Prev chapter", keys: ["⌃j", "⌃k"])
                shortcutRow("History", keys: ["⌘<", "⌘>"])
                shortcutRow("Toggle IDE", keys: ["⌘J", "⇧⌘R"])
                shortcutRow("Toggle Sidebar", keys: ["⌘\\"])
            }

            Rectangle().fill(Ink.border).frame(height: 1)

            VStack(alignment: .leading, spacing: 5) {
                Text("IDE SHORTCUTS (WHEN OPEN)")
                    .font(Ink.sans(10, weight: .semibold))
                    .tracking(1.1)
                    .foregroundStyle(Ink.faint)
                shortcutRow("Run project", keys: ["⌘↩"])
                shortcutRow("Autocomplete", keys: ["⌃Space"])
                shortcutRow("Toggle comment", keys: ["⌘/"])
                shortcutRow("Move / Dup line", keys: ["⌥↑↓", "⇧⌥↓"])
                shortcutRow("Quick open / New", keys: ["⌘P", "⌘N"])
                shortcutRow("Files / Close tab", keys: ["⌘B", "⌘W"])
            }
        }
        .padding(16)
        .frame(width: 270)
    }

    private func shortcutRow(_ label: String, keys: [String]) -> some View {
        HStack {
            Text(label)
                .font(Ink.sans(11.5))
                .foregroundStyle(Ink.secondary)
            Spacer()
            HStack(spacing: 3) {
                ForEach(keys, id: \.self) { KeyChip($0) }
            }
        }
    }
}
