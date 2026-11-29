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
                HStack(spacing: 6) {
                    Image(systemName: "sparkle").font(.system(size: 11, weight: .bold))
                    Text("YouTube, VK, RuTube и ещё тысяча сайтов").font(.mulish(12, .bold))
                }
                .foregroundStyle(P.aiText)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(P.aiSoft, in: Capsule())

                Text("Что скачаем?").font(.nunito(60)).foregroundStyle(P.ink).padding(.top, 16)
                Text("Вставьте ссылку — обложку, качество и размер покажем сразу.")
                    .font(.mulish(16)).foregroundStyle(P.muted).padding(.top, 6)

                // Поле-пилюля с чёрной кнопкой внутри.
                HStack(spacing: 12) {
                    Image(systemName: "link").font(.system(size: 16, weight: .medium)).foregroundStyle(P.muted)
                    TextField("", text: $s.urlText, prompt: Text("Ссылка на видео, плейлист или канал").foregroundStyle(P.muted))
                        .textFieldStyle(.plain)
                        .font(.mulish(16))
                        .focused($fieldFocused)
                        .onSubmit { state.receive(state.urlText) }
                    Button {
                        state.receive(state.urlText)
                    } label: {
                        HStack(spacing: 8) { Text("Открыть"); Kbd(text: "↩", onAccent: true) }
                    }
                    .buttonStyle(InverseButtonStyle(height: 50))
                    .disabled(state.urls.isEmpty || state.executable == nil)
                }
                .padding(.leading, 22).padding(.trailing, 6).frame(height: 62)
                .background(P.paper, in: Capsule())
                .overlay(Capsule().strokeBorder(fieldFocused ? P.brandText : P.line, lineWidth: fieldFocused ? 2 : 1))
                .shadow(color: .black.opacity(0.06), radius: 14, y: 4)
                .padding(.top, 28)

                if let link = state.clipboardLink {
                    Button { state.receive(link) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "doc.on.clipboard").font(.system(size: 15, weight: .medium)).foregroundStyle(P.brandText)
                                .frame(width: 36, height: 36).background(P.paper, in: RoundedRectangle(cornerRadius: 12))
                            VStack(alignment: .leading, spacing: 1) {
                                Text("В буфере обмена").font(.mulish(12)).foregroundStyle(P.muted)
                                Text(link).font(.mulish(14, .bold)).foregroundStyle(P.brandText)
                                    .lineLimit(1).truncationMode(.middle)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Kbd(text: "⇧⌘V")
                            Text("Вставить").font(.mulish(13, .bold)).foregroundStyle(.white)
                                .padding(.horizontal, 16).frame(height: 32)
                                .background(P.brand, in: Capsule())
                        }
                        .padding(.horizontal, 14).padding(.vertical, 12)
                        .background(P.brandSoft, in: RoundedRectangle(cornerRadius: 20))
                        .contentShape(RoundedRectangle(cornerRadius: 20))
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut("v", modifiers: [.command, .shift])
                    .padding(.top, 14)
                }

                VStack(spacing: 6) {
                    Image(systemName: "arrow.down.to.line").font(.system(size: 18, weight: .semibold)).foregroundStyle(P.secondary)
                        .frame(width: 48, height: 48).background(P.paper, in: Circle())
                        .padding(.bottom, 4)
                    Text("Или перетащите ссылку сюда").font(.mulish(16, .bold)).foregroundStyle(P.ink)
                    Text("прямо из адресной строки браузера").font(.mulish(13)).foregroundStyle(P.muted)
                }
                .frame(maxWidth: .infinity, minHeight: 170)
                .background(dropTargeted ? P.brandSoft : P.raised, in: RoundedRectangle(cornerRadius: 24))
                .overlay(RoundedRectangle(cornerRadius: 24)
                    .strokeBorder(dropTargeted ? P.brandText : P.lineStrong, style: StrokeStyle(lineWidth: dropTargeted ? 2 : 1, dash: [6, 6])))
                .padding(.top, 14)

                Text("Можно несколько ссылок через пробел — скачаются по очереди с одними настройками.")
                    .font(.mulish(12)).foregroundStyle(P.muted).multilineTextAlignment(.center)
                    .padding(.top, 14)
            }
            .frame(maxWidth: 640)
            .padding(.horizontal, 24)
            .padding(.top, 50)
            .frame(maxWidth: .infinity)
        }
        .onAppear { state.refreshClipboard() }
        .onReceive(tick) { _ in state.refreshClipboard() }
    }
}
