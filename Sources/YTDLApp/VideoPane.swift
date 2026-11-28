import AppKit
import SwiftUI

/// Ссылка открыта: обложка, «билеты» качества, быстрые настройки и кнопка «Скачать».
struct VideoPane: View {
    @Environment(AppState.self) private var state

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    content
                }
                .padding(.horizontal, 32)
                .padding(.top, 6)
                .padding(.bottom, 24)
            }
            BottomBar()
        }
    }

    @ViewBuilder private var header: some View {
        if state.isAnalyzing {
            HStack(spacing: 26) {
                RoundedRectangle(cornerRadius: 18).fill(P.paper).frame(width: 380, height: 214)
                    .overlay { ProgressView().controlSize(.large) }
                Text("Получаю информацию…").font(.mulish(22, .semibold)).foregroundStyle(P.muted).fixedSize()
                Spacer()
            }
        } else if let error = state.analyzeError {
            ErrorBox(text: error, action: ("Попробовать снова", { state.analyze() }))
            Button("Другая ссылка") { state.closeLink() }.buttonStyle(LinkButtonStyle()).padding(.top, 10)
        } else if state.urls.count > 1 {
            ManyLinks()
        } else if let info = state.currentInfo {
            InfoHeader(info: info)
        }
    }

    @ViewBuilder private var content: some View {
        let info = state.currentInfo
        let single = info.map { !$0.isPlaylist } ?? false && state.urls.count == 1

        if !state.isAnalyzing && state.analyzeError == nil {
            Text("Что скачать").font(.mulish(15, .semibold)).padding(.top, 22).padding(.bottom, 10)
            Tickets(info: single ? info : nil, labelInfo: info)

            QuickRow(canCut: single && (info?.duration ?? 0) > 0)
                .padding(.top, 12)

            if single, let info, state.options.cutSection, let d = info.duration, d > 0 {
                FragmentPicker(info: info, duration: d).padding(.top, 12)
            }
        }
    }
}

private struct InfoHeader: View {
    @Environment(AppState.self) private var state
    let info: MediaInfo

    var body: some View {
        HStack(alignment: .top, spacing: 26) {
            CoverView(url: info.thumbnailURL?.absoluteString)
                .frame(width: 380, height: 214)
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .overlay(alignment: .bottomTrailing) {
                    if let badge = info.isPlaylist ? "\(info.itemCount) видео" : info.durationText {
                        Text(badge).font(.mulish(13, .bold)).foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Color.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 7))
                            .padding(10)
                    }
                }
            VStack(alignment: .leading, spacing: 0) {
                Text(info.title ?? "Без названия").font(.mulish(24, .semibold)).lineLimit(3).textSelection(.enabled)
                if let author = info.uploader ?? info.channel {
                    Text(author).font(.mulish(16)).foregroundStyle(P.muted).padding(.top, 6)
                }
                FlowLayout(spacing: 8) {
                    ForEach(facts, id: \.self) { f in
                        Text(f).font(.mulish(13, .semibold)).foregroundStyle(P.muted)
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(P.paper, in: RoundedRectangle(cornerRadius: 9))
                    }
                }
                .padding(.top, 18)
                // Возврат на первый экран, где вводится ссылка.
                Button("Вставить другую ссылку") { state.closeLink() }
                    .buttonStyle(OutlineButtonStyle())
                    .padding(.top, 18)
                    .background {
                        // ⇧⌘V по-прежнему сразу вставляет новую ссылку из буфера.
                        Button("") { state.pasteAndAnalyze() }
                            .keyboardShortcut("v", modifiers: [.command, .shift])
                            .hidden()
                    }
            }
            .padding(.top, 6)
            Spacer(minLength: 0)
        }
    }

    private var facts: [String] {
        var f: [String] = []
        if let site = info.extractorKey { f.append(site == "Youtube" || site == "YoutubeTab" ? "YouTube" : site) }
        if let h = info.videoFormats.compactMap(\.height).max() { f.append("до \(h)p") }
        if !info.subtitleLanguages.isEmpty { f.append("субтитры: " + info.subtitleLanguages.prefix(4).joined(separator: ", ")) }
        if info.isPlaylist { f.append("плейлист") }
        return f
    }
}

private struct ManyLinks: View {
    @Environment(AppState.self) private var state

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Ссылок: \(state.urls.count)").font(.nunito(34))
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(state.urls.prefix(8).enumerated()), id: \.offset) { i, u in
                    if i > 0 { Divider().overlay(P.line) }
                    Text(u).font(.mulish(14)).lineLimit(1).truncationMode(.middle).padding(.vertical, 9)
                }
            }
            .padding(.horizontal, 16)
            .background(P.paper, in: RoundedRectangle(cornerRadius: 14))
            HStack {
                Hint(text: "Каждая ссылка скачается отдельно с одними и теми же настройками.")
                Spacer()
                Button("Вставить другую ссылку") { state.closeLink() }.buttonStyle(OutlineButtonStyle())
            }
        }
    }
}

private struct Tickets: View {
    @Environment(AppState.self) private var state
    /// Для оценки размера — только у одного видео.
    let info: MediaInfo?
    /// Для подписи качества.
    let labelInfo: MediaInfo?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(state.presets) { p in
                    let o = state.options.applying(p.options)
                    Ticket(
                        label: o.shortLabel(labelInfo),
                        kind: p.name,
                        size: info?.estimateSize(o).map { "~" + formatBytes($0) },
                        selected: state.selectedPresetID == p.id
                    ) { state.applyPreset(p) }
                    .frame(width: 134)
                }
            }
        }
    }
}

private struct QuickRow: View {
    @Environment(AppState.self) private var state
    let canCut: Bool

    var body: some View {
        @Bindable var s = state
        let o = state.options
        HStack(spacing: 10) {
            if canCut {
                Toggle(isOn: $s.options.cutSection) {
                    Text("Только фрагмент").font(.mulish(15)).fixedSize().frame(maxWidth: .infinity, alignment: .leading)
                }
                .toggleStyle(.switch).tint(P.crimson).controlSize(.small)
                .padding(.horizontal, 16).frame(height: 50)
                .background(P.paper, in: RoundedRectangle(cornerRadius: 14))
            }
            pill("Субтитры", o.writeSubs || o.autoSubs ? (o.subLangs.isEmpty ? "все" : o.subLangs) : "не нужны") {
                state.settingsTab = .subtitles
                state.settingsOpen = true
            }
            pill("Папка", (state.options.outputDir as NSString).lastPathComponent) { chooseFolder() }
        }
    }

    private func pill(_ title: String, _ value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).font(.mulish(15)).foregroundStyle(P.ink).fixedSize()
                Spacer(minLength: 8)
                Text(value + " ›").font(.mulish(14)).foregroundStyle(P.muted).lineLimit(1)
            }
            .padding(.horizontal, 16).frame(height: 50)
            .background(P.paper, in: RoundedRectangle(cornerRadius: 14))
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.directoryURL = URL(fileURLWithPath: state.options.outputDir)
        if panel.runModal() == .OK, let url = panel.url { state.options.outputDir = url.path }
    }
}

/// Выбор фрагмента: лента кадров с рамкой и двумя ручками.
private struct FragmentPicker: View {
    @Environment(AppState.self) private var state
    let info: MediaInfo
    let duration: Double

    var body: some View {
        let start = min(max(parseTime(state.options.sectionStart) ?? 0, 0), duration)
        let end = min(max(parseTime(state.options.sectionEnd) ?? duration, start), duration)
        VStack(spacing: 8) {
            GeometryReader { g in
                let w = g.size.width
                let x0 = w * start / duration
                let x1 = w * end / duration
                ZStack(alignment: .topLeading) {
                    HStack(spacing: 2) {
                        ForEach(0..<10, id: \.self) { _ in
                            CoverView(url: info.thumbnailURL?.absoluteString).brightness(-0.25).saturation(0.6)
                        }
                    }
                    RoundedRectangle(cornerRadius: 11)
                        .strokeBorder(P.crimson, lineWidth: 3)
                        .frame(width: max(x1 - x0, 6), height: g.size.height)
                        .offset(x: x0)
                    handle.offset(x: x0 - 6, y: g.size.height / 2 - 14)
                        .gesture(DragGesture(coordinateSpace: .named("strip")).onChanged { v in set(start: v.location.x / w * duration, end: end) })
                    handle.offset(x: x1 - 6, y: g.size.height / 2 - 14)
                        .gesture(DragGesture(coordinateSpace: .named("strip")).onChanged { v in set(start: start, end: v.location.x / w * duration) })
                }
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .coordinateSpace(name: "strip")
            }
            .frame(height: 56)

            HStack {
                (Text("с ") + Text(formatTime(start)).bold()).font(.mulish(13))
                Spacer()
                Text("длина " + formatTime(end - start)).font(.mulish(13)).foregroundStyle(P.muted)
                Spacer()
                (Text("по ") + Text(formatTime(end)).bold()).font(.mulish(13))
            }
        }
    }

    private var handle: some View {
        RoundedRectangle(cornerRadius: 4).fill(.white)
            .frame(width: 12, height: 28)
            .shadow(color: .black.opacity(0.3), radius: 3)
            .contentShape(Rectangle().inset(by: -8))
    }

    private func set(start: Double, end: Double) {
        let s = min(max(start, 0), duration)
        let e = min(max(end, s + 1), duration)
        state.options.sectionStart = s < 0.5 ? "" : formatTime(s)
        state.options.sectionEnd = e > duration - 0.5 ? "" : formatTime(e)
    }
}

/// Нижняя строка: команда для терминала и кнопка «Скачать».
private struct BottomBar: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let o = state.options
        let info = state.currentInfo
        let label = o.shortLabel(info)
        let title: String = {
            if state.urls.count > 1 { return "Скачать всё (\(state.urls.count))" }
            if info?.isPlaylist == true { return "Скачать плейлист" }
            if o.cutSection && info != nil { return "Скачать фрагмент \(label)" }
            return "Скачать \(label)"
        }()
        HStack(spacing: 18) {
            Text(state.commandPreview)
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(P.muted)
                .lineLimit(1).truncationMode(.middle)
                .textSelection(.enabled)
                .help(state.commandPreview)
            Button("Скопировать") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(state.commandPreview, forType: .string)
            }
            .buttonStyle(LinkButtonStyle())
            .help("Скопировать команду для терминала")
            Spacer(minLength: 0)
            Button { state.enqueue() } label: {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.down.to.line")
                    Text(title)
                    Kbd(text: "⌘↩", onAccent: true)
                }
                .fixedSize()
            }
            .buttonStyle(PrimaryButtonStyle())
            .keyboardShortcut(.return, modifiers: .command)
            .disabled(state.urls.isEmpty || state.executable == nil || state.isAnalyzing)
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 16)
        .background(P.mist)
        .overlay(alignment: .top) { Rectangle().fill(P.line).frame(height: 1) }
    }
}
