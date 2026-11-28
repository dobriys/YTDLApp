import SwiftUI

/// Пустое окно: поле ссылки, ссылка из буфера обмена и место, куда её можно перетащить.
struct EmptyStateView: View {
    @Environment(AppState.self) private var state
    let dropTargeted: Bool
    @FocusState private var fieldFocused: Bool
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        @Bindable var s = state
        ScrollView {
            VStack(spacing: 0) {
                if state.executable == nil {
                    ErrorBox(text: "yt-dlp не найден. Установите его в Терминале: brew install yt-dlp ffmpeg deno")
                        .padding(.bottom, 24)
                }
                Text("Что скачаем?").font(.nunito(48)).foregroundStyle(P.ink)

                HStack(spacing: 10) {
                    TextField("", text: $s.urlText, prompt: Text("Ссылка на видео, плейлист или канал").foregroundStyle(P.muted))
                        .textFieldStyle(.plain)
                        .font(.mulish(17))
                        .focused($fieldFocused)
                        .padding(.horizontal, 18)
                        .frame(height: 56)
                        .background(P.paper, in: RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(fieldFocused ? P.crimson : P.line, lineWidth: 1.5))
                        .onSubmit { state.receive(state.urlText) }
                    Button {
                        state.receive(state.urlText)
                    } label: {
                        HStack(spacing: 10) { Text("Открыть"); Kbd(text: "↩", onAccent: true) }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(state.urls.isEmpty || state.executable == nil)
                }
                .padding(.top, 30)

                if let link = state.clipboardLink {
                    Button { state.receive(link) } label: {
                        HStack(spacing: 12) {
                            (Text("В буфере обмена: ").foregroundColor(P.wine) + Text(link).bold().foregroundColor(P.wine))
                                .font(.mulish(15))
                                .lineLimit(1).truncationMode(.middle)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("Вставить").font(.mulish(15, .bold)).foregroundStyle(P.crimson)
                            Kbd(text: "⇧⌘V")
                        }
                        .padding(.horizontal, 18).frame(height: 50)
                        .background(P.blush, in: RoundedRectangle(cornerRadius: 14))
                        .contentShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut("v", modifiers: [.command, .shift])
                    .padding(.top, 14)
                }

                VStack(spacing: 4) {
                    Text("Или перетащите ссылку сюда").font(.nunito(26)).foregroundStyle(P.ink)
                    Text("из адресной строки браузера").font(.mulish(14)).foregroundStyle(P.muted)
                }
                .frame(maxWidth: .infinity, minHeight: 150)
                .background(dropTargeted ? P.blush : .clear, in: RoundedRectangle(cornerRadius: 20))
                .overlay(RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(dropTargeted ? P.crimson : P.line, style: StrokeStyle(lineWidth: 2, dash: [7, 6])))
                .padding(.top, 24)

                Hint(text: "Можно несколько ссылок через пробел — скачаются по очереди с одними настройками.")
                    .padding(.top, 14)
            }
            .frame(maxWidth: 620)
            .padding(.horizontal, 32)
            .padding(.top, 60)
            .frame(maxWidth: .infinity)
        }
        .onAppear { state.refreshClipboard() }
        .onReceive(tick) { _ in state.refreshClipboard() }
    }
}
