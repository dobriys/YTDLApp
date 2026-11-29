import SwiftUI

/// Правая колонка: текущая загрузка крупно, очередь и «Недавние».
struct DownloadsSidebar: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let visible = state.queue.filter { $0.status != .done }
        let hero = visible.first { $0.isActive }
        let rest = visible.filter { $0.id != hero?.id }

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Загрузки").font(.nunito(26))
                    Spacer()
                    if state.queue.contains(where: \.isFinished) {
                        Button("Очистить") { state.clearFinished() }.buttonStyle(LinkButtonStyle())
                            .help("Убрать завершённые и остановленные")
                    }
                }

                if let hero {
                    Hero(item: hero).padding(.top, 14)
                } else if rest.isEmpty {
                    HStack(spacing: 12) {
                        Image(systemName: "arrow.down.to.line").font(.system(size: 14, weight: .semibold)).foregroundStyle(P.muted)
                            .frame(width: 36, height: 36).background(P.paper, in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Сейчас ничего не качается").font(.mulish(13, .bold))
                            Text("Вставьте ссылку слева").font(.mulish(12)).foregroundStyle(P.muted)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(14)
                    .background(P.raised, in: RoundedRectangle(cornerRadius: 18))
                    .padding(.top, 14)
                }

                if !rest.isEmpty {
                    SectionTitle(text: hero == nil ? "В работе" : "Дальше").padding(.top, 20).padding(.bottom, 2)
                    ForEach(rest) { item in QueueRow(item: item) }
                }

                if !state.history.isEmpty {
                    HStack {
                        SectionTitle(text: "Недавние")
                        Spacer()
                    }
                    .padding(.top, 20).padding(.bottom, 2)
                    ForEach(state.history) { e in HistoryRow(entry: e) }
                }
            }
            .padding(20)
        }
    }
}

/// Текущая загрузка: синяя градиентная карточка, как «главная» карточка в Loopra.
private struct Hero: View {
    let item: DownloadItem
    @State private var showLog = false

    var body: some View {
        let processing = item.status == .processing
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Circle().fill(item.notice.isEmpty ? Color(red: 0.46, green: 0.88, blue: 0.65) : Color(red: 0.99, green: 0.69, blue: 0.13))
                        .frame(width: 7, height: 7)
                    Text(processing ? "Обработка" : "Скачивается").font(.mulish(12, .bold))
                }
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(.white.opacity(0.18), in: Capsule())
                Spacer()
                Button { showLog = true } label: { Image(systemName: "doc.text") }
                    .buttonStyle(CircleIconButtonStyle(size: 30, fill: .white.opacity(0.2), tint: .white))
                    .help("Журнал yt-dlp")
                    .sheet(isPresented: $showLog) { LogView(item: item, onClose: { showLog = false }) }
                Button { item.cancel() } label: { Image(systemName: "xmark") }
                    .buttonStyle(CircleIconButtonStyle(size: 30, fill: .white.opacity(0.2), tint: .white))
                    .help("Остановить")
            }

            Text(item.title).font(.mulish(14, .bold)).lineLimit(1).truncationMode(.middle)

            HStack(alignment: .lastTextBaseline) {
                Text(processing ? "Почти" : "\(Int(item.progress * 100))%").font(.nunito(56))
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    if !item.speed.isEmpty && !processing { Text(item.speed).font(.mulish(13, .bold)) }
                    Text(line).font(.mulish(12)).opacity(0.8).multilineTextAlignment(.trailing).lineLimit(3)
                }
            }

            // Деления прогресса.
            HStack(spacing: 4) {
                ForEach(0..<10, id: \.self) { i in
                    Capsule().fill(.white.opacity(Double(i) < (processing ? 10 : item.progress * 10).rounded() ? 1 : 0.25))
                        .frame(height: 6)
                }
            }
        }
        .foregroundStyle(.white)
        .padding(18)
        .background {
            ZStack(alignment: .topTrailing) {
                P.heroGradient
                Circle().fill(.white.opacity(0.12)).frame(width: 220, height: 220).offset(x: 60, y: -90)
                if processing { Stripes().opacity(0.4) }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .shadow(color: P.brand.opacity(0.35), radius: 16, y: 8)
    }

    private var line: String {
        if item.status == .processing { return item.stage.isEmpty ? "Склеиваю и сохраняю" : item.stage }
        if !item.notice.isEmpty { return item.notice + ". Помогает VPN." }
        let parts = [item.eta.isEmpty ? "" : "ещё \(item.eta)", item.position.isEmpty ? "" : "элемент \(item.position)"]
            .filter { !$0.isEmpty }
        return parts.isEmpty ? (item.speed.isEmpty ? "Подключаюсь…" : "") : parts.joined(separator: " · ")
    }
}

private struct QueueRow: View {
    @Environment(AppState.self) private var state
    let item: DownloadItem
    @State private var showLog = false

    var body: some View {
        HStack(spacing: 12) {
            ItemThumb(item: item)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(.mulish(13, .bold)).lineLimit(1).truncationMode(.middle)
                Text(item.status == .waiting ? "В очереди" : item.statusLine)
                    .font(.mulish(12.5, item.status == .processing || item.status == .failed ? .semibold : .regular))
                    .foregroundStyle(item.status == .failed ? P.danger : item.status == .processing ? P.brandText : P.muted)
                    .lineLimit(2)
                    .textSelection(.enabled)
            }
            Spacer(minLength: 0)
            if item.status == .failed || item.status == .cancelled {
                Button { state.retry(item) } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.borderless).help("Повторить")
            }
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .contextMenu {
            if !item.isFinished { Button("Остановить") { item.cancel() } }
            if item.status == .failed || item.status == .cancelled { Button("Повторить") { state.retry(item) } }
            Button("Журнал yt-dlp") { showLog = true }
            if !item.isActive { Button("Убрать из списка") { state.remove(item) } }
        }
        .sheet(isPresented: $showLog) { LogView(item: item, onClose: { showLog = false }) }
    }
}

private struct HistoryRow: View {
    @Environment(AppState.self) private var state
    let entry: HistoryEntry

    var body: some View {
        HStack(spacing: 12) {
            CoverView(url: entry.thumbnail)
                .frame(width: 60, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title).font(.mulish(13, .bold)).lineLimit(1).truncationMode(.middle)
                Text([entry.label, formatBytes(Double(entry.bytes))].filter { !$0.isEmpty }.joined(separator: ", "))
                    .font(.mulish(12)).foregroundStyle(P.muted)
            }
            Spacer(minLength: 0)
            Button("Показать") { AppState.reveal([entry.path], fallback: (entry.path as NSString).deletingLastPathComponent) }
                .buttonStyle(LinkButtonStyle())
                .help("Показать в Finder")
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { AppState.open(entry.path) }
        .help("Двойной щелчок — открыть")
        .contextMenu {
            Button("Открыть") { AppState.open(entry.path) }
            Button("Показать в Finder") { AppState.reveal([entry.path], fallback: (entry.path as NSString).deletingLastPathComponent) }
            Divider()
            Button("Убрать из списка") { state.forget(entry) }
            Button("Очистить список") { state.clearHistory() }
        }
    }
}
