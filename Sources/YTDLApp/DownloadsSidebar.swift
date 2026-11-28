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
                    Hint(text: "Сейчас ничего не качается.").padding(.top, 8)
                }

                if !rest.isEmpty {
                    SectionTitle(text: hero == nil ? "В работе" : "Дальше").padding(.top, 20).padding(.bottom, 2)
                    ForEach(Array(rest.enumerated()), id: \.element.id) { i, item in
                        if i > 0 { Divider().overlay(P.line) }
                        QueueRow(item: item)
                    }
                }

                if !state.history.isEmpty {
                    HStack {
                        SectionTitle(text: "Недавние")
                        Spacer()
                    }
                    .padding(.top, 20).padding(.bottom, 2)
                    ForEach(Array(state.history.enumerated()), id: \.element.id) { i, e in
                        if i > 0 { Divider().overlay(P.line) }
                        HistoryRow(entry: e)
                    }
                }
            }
            .padding(20)
        }
    }
}

/// Текущая загрузка: обложка закрашивается по мере скачивания.
private struct Hero: View {
    let item: DownloadItem
    @State private var showLog = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                if item.status == .processing {
                    CoverView(url: item.thumbnail).overlay { Stripes() }
                } else {
                    DevelopingCover(url: item.thumbnail, progress: item.progress)
                }
                Text(item.status == .processing ? "Почти" : "\(Int(item.progress * 100))%")
                    .font(.nunito(52))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.35), radius: 8)
                    .padding(.leading, 14).padding(.bottom, 2)
            }
            .frame(height: 169)
            .clipShape(RoundedRectangle(cornerRadius: 16))

            Text(item.title).font(.mulish(15, .semibold)).lineLimit(2).padding(.top, 10)
            HStack(spacing: 8) {
                Text(line).font(.mulish(13)).foregroundStyle(item.notice.isEmpty ? P.muted : P.crimson).lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Button { showLog = true } label: { Image(systemName: "doc.text") }
                    .buttonStyle(.borderless)
                    .help("Журнал yt-dlp")
                    .sheet(isPresented: $showLog) { LogView(item: item, onClose: { showLog = false }) }
                Button("Остановить") { item.cancel() }.buttonStyle(OutlineButtonStyle())
            }
            .padding(.top, 6)
        }
    }

    private var line: String {
        if item.status == .processing { return item.stage.isEmpty ? "Обработка" : item.stage }
        if !item.notice.isEmpty { return item.notice + ". Помогает VPN." }
        let parts = [item.speed, item.eta.isEmpty ? "" : "осталось \(item.eta)", item.position.isEmpty ? "" : "элемент \(item.position)"]
            .filter { !$0.isEmpty }
        return parts.isEmpty ? "Подключаюсь…" : parts.joined(separator: ", ")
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
                Text(item.title).font(.mulish(14, .semibold)).lineLimit(1).truncationMode(.middle)
                Text(item.status == .waiting ? "В очереди" : item.statusLine)
                    .font(.mulish(12.5, item.status == .processing || item.status == .failed ? .semibold : .regular))
                    .foregroundStyle(item.status == .failed ? P.crimson : item.status == .processing ? P.wine : P.muted)
                    .lineLimit(2)
                    .textSelection(.enabled)
            }
            Spacer(minLength: 0)
            if item.status == .failed || item.status == .cancelled {
                Button { state.retry(item) } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.borderless).help("Повторить")
            }
        }
        .padding(.vertical, 9)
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
                .frame(width: 72, height: 42)
                .clipShape(RoundedRectangle(cornerRadius: 9))
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title).font(.mulish(14, .semibold)).lineLimit(1).truncationMode(.middle)
                Text([entry.label, formatBytes(Double(entry.bytes))].filter { !$0.isEmpty }.joined(separator: ", "))
                    .font(.mulish(12.5)).foregroundStyle(P.muted)
            }
            Spacer(minLength: 0)
            Button("Показать") { AppState.reveal([entry.path], fallback: (entry.path as NSString).deletingLastPathComponent) }
                .buttonStyle(LinkButtonStyle())
                .help("Показать в Finder")
        }
        .padding(.vertical, 9)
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
