import SwiftUI

/// Окно: слева ссылка и видео, справа колонка загрузок или панель настроек.
struct ContentView: View {
    @Environment(AppState.self) private var state
    @State private var showSide = true
    @State private var dropTargeted = false

    var body: some View {
        HStack(spacing: 0) {
            Group {
                if state.showsVideo { VideoPane() } else { EmptyStateView(dropTargeted: dropTargeted) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .dropDestination(for: String.self) { items, _ in
                guard let text = items.first else { return false }
                state.receive(text)
                return true
            } isTargeted: { dropTargeted = $0 }

            // Справа — отдельная белая карточка, как в Loopra.
            if state.settingsOpen {
                SettingsInspector()
                    .frame(width: 380)
                    .frame(maxHeight: .infinity)
                    .card()
                    .clipShape(RoundedRectangle(cornerRadius: 24))
                    .padding([.trailing, .bottom], 20)
            } else if showSide {
                DownloadsSidebar()
                    .frame(width: 340)
                    .frame(maxHeight: .infinity)
                    .card()
                    .clipShape(RoundedRectangle(cornerRadius: 24))
                    .padding([.trailing, .bottom], 20)
            }
        }
        .padding(.top, 4)
        .background(P.mist)
        .containerBackground(P.mist, for: .window)
        .toolbar {
            ToolbarItem(placement: .navigation) {
                HStack(spacing: 10) {
                    AppMark()
                    Text("Загрузчик").font(.nunito(22)).foregroundStyle(P.ink)
                }
                .padding(.leading, 4)
            }
            if #available(macOS 26.0, *) {
                // Без него кнопки прижимаются к названию, а не к правому краю.
                ToolbarSpacer(.flexible)
            }
            ToolbarItemGroup(placement: .automatic) {
                if !state.version.isEmpty {
                    Text("yt-dlp \(state.version)").font(.mulish(12, .bold)).foregroundStyle(P.secondary)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(P.subtle, in: Capsule())
                }
                Button {
                    state.settingsOpen.toggle()
                } label: {
                    // Открытые настройки — чёрная «пилюля», как выбранный фильтр в Loopra.
                    Label("Настройки", systemImage: "slider.horizontal.3").labelStyle(.titleAndIcon)
                        .font(.mulish(13, .bold))
                        .foregroundStyle(state.settingsOpen ? P.onInverse : P.ink)
                        .padding(.horizontal, 12).padding(.vertical, 5)
                        .background(state.settingsOpen ? P.inverse : .clear, in: Capsule())
                }
                .help("Настройки загрузки")
                .keyboardShortcut(",", modifiers: [.command, .shift])
                Button {
                    if state.settingsOpen { state.settingsOpen = false; showSide = true } else { showSide.toggle() }
                } label: {
                    Image(systemName: "sidebar.right")
                }
                .help("Показать или скрыть загрузки")
            }
        }
        .toolbarBackground(.hidden, for: .windowToolbar)
        .onChange(of: state.options) { state.saveOptions() }
        .font(.mulish(14))
        .foregroundStyle(P.ink)
        .tint(P.brand)
    }
}
