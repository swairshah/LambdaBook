import LambdaCore
import SwiftUI

/// Overview of all interleaved exercises across the book, filterable by language.
struct ExercisesIndexView: View {
    @Bindable var model: AppModel
    @State private var filter: ProgrammingLanguage? = nil
    @Environment(\.textScale) private var scale

    private var filtered: [Exercise] {
        guard let filter else { return model.orderedExercises }
        return model.orderedExercises.filter { $0.language == filter }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("EXERCISES")
                        .font(Ink.serif(26 * scale))
                        .tracking(2.0)
                        .foregroundStyle(Ink.primary)
                    Text("\(model.passedExercises.count) of \(model.orderedExercises.count) exercises completed across Scheme, Racket, Elixir, and Scala 3.")
                        .font(Ink.serif(15 * scale))
                        .italic()
                        .foregroundStyle(Ink.secondary)
                }

                HStack(spacing: 6) {
                    QuietButton(title: "All", active: filter == nil) { filter = nil }
                    ForEach(ProgrammingLanguage.allCases) { lang in
                        QuietButton(title: lang.displayName, active: filter == lang) {
                            filter = lang
                        }
                    }
                }

                Rectangle().fill(Ink.rule).frame(height: 1)

                VStack(spacing: 10) {
                    ForEach(filtered) { ex in
                        let passed = model.passedExercises.contains(ex.id)
                        let chapterTitle = model.book.chapter(id: ex.chapterID)?.title ?? ex.chapterID
                        HStack(alignment: .center, spacing: 14) {
                            Text(ex.language.shortLabel)
                                .font(Ink.mono(10.5, weight: .semibold))
                                .foregroundStyle(Ink.secondary)
                                .frame(width: 48)
                                .padding(.vertical, 4)
                                .background(Ink.fill)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(ex.title)
                                    .font(Ink.sans(14, weight: .semibold))
                                    .foregroundStyle(Ink.primary)
                                Text(chapterTitle)
                                    .font(Ink.serif(13))
                                    .italic()
                                    .foregroundStyle(Ink.faint)
                            }

                            Spacer()

                            if passed {
                                Text("PASSED")
                                    .font(Ink.mono(10, weight: .semibold))
                                    .foregroundStyle(Ink.pass)
                            }

                            QuietButton(title: "Open in Chapter") {
                                model.navigate(to: .chapter(ex.chapterID))
                            }
                        }
                        .padding(14)
                        .background(Ink.shade)
                        .overlay(Rectangle().strokeBorder(Ink.border, lineWidth: 1))
                    }
                }
            }
            .frame(maxWidth: Ink.columnWidth * scale, alignment: .leading)
            .padding(.horizontal, 44)
            .padding(.vertical, 42)
            .frame(maxWidth: .infinity)
        }
        .vimLineScrolling(model: model)
    }
}
