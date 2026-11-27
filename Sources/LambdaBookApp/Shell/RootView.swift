import SwiftUI

struct RootView: View {
    @Bindable var model: AppModel

    var body: some View {
        GeometryReader { geo in
            let sidebarW: CGFloat = model.sidebarVisible ? SidebarView.width : 0
            let room = max(400, geo.size.width - sidebarW)
            let drawerW = min(640, max(460, room * 0.48))

            HStack(spacing: 0) {
                if model.sidebarVisible {
                    SidebarView(model: model)
                    Rectangle()
                        .fill(Ink.border)
                        .frame(width: 1)
                }

                VStack(spacing: 0) {
                    TopBar(model: model)
                    Rectangle()
                        .fill(Ink.border)
                        .frame(height: 1)

                    ZStack(alignment: .trailing) {
                        mainContent
                            .padding(.trailing, model.replDrawerOpen && room - drawerW > 420 ? drawerW + 10 : 0)

                        if model.replDrawerOpen && model.route != .repl {
                            IDEView(model: model, isDrawer: true)
                                .frame(width: drawerW)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(Ink.cardElevated)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .strokeBorder(Ink.border, lineWidth: 1)
                                        )
                                )
                                .padding(.vertical, 10)
                                .padding(.trailing, 10)
                                .transition(.move(edge: .trailing).combined(with: .opacity))
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Ink.page)
            }
        }
        .background(Ink.page)
        .background(VimKeyMonitor(model: model))
        .environment(\.textScale, model.textScale)
        .preferredColorScheme(model.theme.colorScheme)
        .ignoresSafeArea()
    }

    @ViewBuilder
    private var mainContent: some View {
        switch model.route {
        case .chapter(let id):
            if let chapter = model.book.chapter(id: id) {
                ChapterView(model: model, chapter: chapter)
                    .id(id)
            } else {
                Text("Chapter not found: \(id)")
                    .font(Ink.serif(16))
                    .foregroundStyle(Ink.secondary)
            }
        case .exercises:
            ExercisesIndexView(model: model)
        case .repl:
            IDEView(model: model, isDrawer: false)
        }
    }
}
