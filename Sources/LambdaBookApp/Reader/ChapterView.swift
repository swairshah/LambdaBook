import LambdaCore
import SwiftUI

struct ChapterView: View {
    @Bindable var model: AppModel
    let chapter: ChapterEntry
    @Environment(\.textScale) private var scale

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if let doc = model.documents[chapter.id] {
                        GwerndownView(document: doc, model: model)
                    } else {
                        Text("Could not load \(chapter.filename).")
                            .font(Ink.serif(16))
                            .foregroundStyle(Ink.secondary)
                    }

                    chapterFooter
                }
                .frame(maxWidth: Ink.columnWidth * scale, alignment: .leading)
                .padding(.horizontal, 44)
                .padding(.top, 42)
                .padding(.bottom, 72)
                .frame(maxWidth: .infinity)
            }
            .vimLineScrolling(model: model)
            .onChange(of: model.scrollToHeadingID) { _, headingID in
                guard let headingID else { return }
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo(headingID, anchor: .top)
                }
                model.scrollToHeadingID = nil
            }
        }
    }

    private var chapterFooter: some View {
        let prev = model.book.chapter(before: chapter.id)
        let next = model.book.chapter(after: chapter.id)
        let done = model.isCompleted(chapter.id)

        return VStack(spacing: 20) {
            Rectangle().fill(Ink.rule).frame(height: 1)

            HStack(alignment: .center, spacing: 12) {
                if let prev {
                    QuietButton(title: "← \(prev.title)") {
                        model.navigate(to: .chapter(prev.id))
                    }
                }

                Spacer()

                if chapter.isCompletable {
                    QuietButton(title: done ? "✓ Completed" : "Mark as read", active: done) {
                        model.toggleCompleted(chapter.id)
                    }
                }

                if let next {
                    InkButton(title: "\(next.title) →") {
                        model.navigate(to: .chapter(next.id))
                    }
                }
            }
        }
        .padding(.top, 44)
    }
}
