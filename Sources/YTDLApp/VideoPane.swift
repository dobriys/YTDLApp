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
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            BottomBar()
        }
    }

    @ViewBuilder private var header: some View {
        if state.isAnalyzing {
            HStack(spacing: 26) {
                RoundedRectangle(cornerRadius: 22).fill(P.paper).frame(width: 340, height: 192)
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
            HStack {
                SectionTitle(text: "Что скачать")
                Spacer()
                Button {
                    state.settingsTab = .format
                    state.settingsOpen = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkle").font(.system(size: 11, weight: .bold)).foregroundStyle(P.brandText)
                        Text("Пресет: " + (state.selectedPreset?.name ?? "свой")).font(.mulish(12, .bold)).foregroundStyle(P.ink)
                        Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).foregroundStyle(P.muted)
                    }
                    .padding(.horizontal, 12).frame(height: 30)
                    .background(P.paper, in: Capsule())
                    .overlay(Capsule().strokeBorder(P.line, lineWidth: 1))
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .help("Открыть настройки загрузки")
            }
            .padding(.top, 24).padding(.bottom, 12)
            Tickets(info: single ? info : nil, labelInfo: info)

            QuickRow(canCut: single && (info?.duration ?? 0) > 0)
                .padding(.top, 14)

            if single, let info, state.options.cutSection, let d = info.duration, d > 0 {
                FragmentPicker(info: info, duration: d).padding(.top, 14)
            }
        }
    }
}

private struct InfoHeader: View {
    @Environment(AppState.self) private var state
    let info: MediaInfo

    var body: some View {
        HStack(alignment: .top, spacing: 24) {
            CoverView(url: info.thumbnailURL?.absoluteString)
                .frame(width: 340, height: 192)
                .clipShape(RoundedRectangle(cornerRadius: 22))
                .overlay(alignment: .bottomTrailing) {
                    if let badge = info.isPlaylist ? "\(info.itemCount) видео" : info.durationText {
                        Text(badge).font(.mulish(12, .bold)).foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Color.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 8))
                            .padding(12)
                    }
                }
            VStack(alignment: .leading, spacing: 0) {
                if let site {
                    Text(site).font(.mulish(12, .bold)).foregroundStyle(P.secondary)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(P.subtle, in: Capsule())
                        .padding(.bottom, 10)
                }
                Text(info.title ?? "Без названия").font(.nunito(32)).lineLimit(3).textSelection(.enabled)
                if let author = info.uploader ?? info.channel {
                    HStack(spacing: 8) {
                        Circle().fill(P.heroGradient).frame(width: 20, height: 20)
                        Text(author).font(.mulish(13, .bold))
                    }
                    .padding(.top, 10)
                }
                FlowLayout(spacing: 8) {
                    ForEach(facts, id: \.self) { f in
                        Text(f).font(.mulish(13, .semibold)).foregroundStyle(P.secondary)
                            .padding(.horizontal, 14).frame(height: 32)
                            .background(P.paper, in: Capsule())
                            .overlay(Capsule().strokeBorder(P.line, lineWidth: 1))
                    }
                }
                .padding(.top, 14)
                // Возврат на первый экран, где вводится ссылка.
                HStack(spacing: 10) {
                    Text("Не то видео?").font(.mulish(13)).foregroundStyle(P.muted)
                    Button("Вставить другую ссылку") { state.closeLink() }
                        .buttonStyle(OutlineButtonStyle())
                }
                .padding(.top, 14)
                .background {
                    // ⇧⌘V по-прежнему сразу вставляет новую ссылку из буфера.
                    Button("") { state.pasteAndAnalyze() }
                        .keyboardShortcut("v", modifiers: [.command, .shift])
                        .hidden()
                }
            }
            .padding(.top, 2)
            Spacer(minLength: 0)
        }
    }

    private var site: String? {
        info.extractorKey.map { $0 == "Youtube" || $0 == "YoutubeTab" ? "YouTube" : $0 }
    }

    private var facts: [String] {
        var f: [String] = []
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
            .background(P.paper, in: RoundedRectangle(cornerRadius: 20))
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
            HStack(spacing: 12) {
                ForEach(state.presets) { p in
                    let o = state.options.applying(p.options)
                    Ticket(
                        label: o.shortLabel(labelInfo),
                        kind: p.name,
                        size: info?.estimateSize(o).map { "~" + formatBytes($0) },
                        selected: state.selectedPresetID == p.id
                    ) { state.applyPreset(p) }
                    .frame(width: 156)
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
        HStack(spacing: 16) {
            if canCut {
                Toggle(isOn: $s.options.cutSection) {
                    HStack(spacing: 10) {
                        Image(systemName: "scissors").foregroundStyle(o.cutSection ? P.brandText : P.muted)
                        Text("Только фрагмент").font(.mulish(14, .semibold)).fixedSize()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .toggleStyle(.switch).tint(P.controlOn).controlSize(.small)
                divider
            }
            cell("captions.bubble", "Субтитры", o.writeSubs || o.autoSubs ? (o.subLangs.isEmpty ? "все" : o.subLangs) : "не нужны") {
                state.settingsTab = .subtitles
                state.settingsOpen = true
            }
            divider
            cell("folder", "Папка", (state.options.outputDir as NSString).lastPathComponent) { chooseFolder() }
        }
        .padding(.horizontal, 20).frame(height: 58)
        .background(P.paper, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(P.line, lineWidth: 1))
    }

    private var divider: some View { Rectangle().fill(P.line).frame(width: 1, height: 28) }

    private func cell(_ icon: String, _ title: String, _ value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).foregroundStyle(P.muted)
                Text(title).font(.mulish(14, .semibold)).foregroundStyle(P.ink).fixedSize()
                Spacer(minLength: 8)
                Text(value).font(.mulish(13)).foregroundStyle(P.muted).lineLimit(1)
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).foregroundStyle(P.muted)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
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
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "scissors").foregroundStyle(P.brandText)
                Text("Фрагмент").font(.mulish(14, .bold))
                Spacer()
                Text(formatTime(end - start) + " из " + formatTime(duration)).font(.mulish(12, .bold)).foregroundStyle(P.brandText)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(P.brandSoft, in: Capsule())
            }
            GeometryReader { g in
                let w = g.size.width
                let x0 = w * start / duration
                let x1 = w * end / duration
                ZStack(alignment: .topLeading) {
                    HStack(spacing: 2) {
                        ForEach(0..<10, id: \.self) { _ in
                            CoverView(url: info.thumbnailURL?.absoluteString)
                        }
                    }
                    // Вне фрагмента — затемнено.
                    Rectangle().fill(.black.opacity(0.55)).frame(width: max(x0, 0))
                    Rectangle().fill(.black.opacity(0.55)).frame(width: max(w - x1, 0)).offset(x: x1)
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(P.brand, lineWidth: 3)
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
        .padding(16)
        .background(P.paper, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(P.line, lineWidth: 1))
    }

    private var handle: some View {
        RoundedRectangle(cornerRadius: 5).fill(.white)
            .frame(width: 12, height: 30)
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
        // Тёмная плавающая панель: команда для терминала и синяя кнопка.
        HStack(spacing: 12) {
            Image(systemName: "terminal").font(.system(size: 13, weight: .semibold)).foregroundStyle(P.onInverse.opacity(0.6))
            Text(state.commandPreview)
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(P.onInverse.opacity(0.75))
                .lineLimit(1).truncationMode(.middle)
                .textSelection(.enabled)
                .help(state.commandPreview)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(state.commandPreview, forType: .string)
            } label: { Image(systemName: "doc.on.doc") }
            .buttonStyle(CircleIconButtonStyle(size: 32, fill: .clear, tint: P.onInverse.opacity(0.7)))
            .help("Скопировать команду для терминала")
            Button { state.enqueue() } label: {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.down.to.line")
                    Text(title)
                    Kbd(text: "⌘↩", onAccent: true)
                }
                .fixedSize()
            }
            .buttonStyle(PrimaryButtonStyle(height: 50))
            .keyboardShortcut(.return, modifiers: .command)
            .disabled(state.urls.isEmpty || state.executable == nil || state.isAnalyzing)
        }
        .padding(.leading, 22).padding(.trailing, 6).padding(.vertical, 6)
        .background(P.inverse, in: Capsule())
        .shadow(color: .black.opacity(0.18), radius: 18, y: 8)
        .padding(.horizontal, 24)
        .padding(.bottom, 20)
        .padding(.top, 4)
    }
}
