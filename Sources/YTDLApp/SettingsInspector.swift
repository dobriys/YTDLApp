import AppKit
import SwiftUI

/// Панель настроек справа: пресет, четыре раздела, кнопки-варианты.
struct SettingsInspector: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var s = state
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Настройки загрузки").font(.nunito(24))
                Spacer()
                Button { state.settingsOpen = false } label: { Image(systemName: "xmark") }
                .buttonStyle(CircleIconButtonStyle(size: 32))
                .keyboardShortcut(.cancelAction)
                .help("Закрыть (Esc)")
            }
            PresetLine().padding(.top, 14)

            HStack(spacing: 2) {
                ForEach(AppState.SettingsTab.allCases) { tab in
                    let on = state.settingsTab == tab
                    Button { state.settingsTab = tab } label: {
                        Text(tab.rawValue).font(.mulish(12.5, on ? .bold : .semibold)).lineLimit(1).fixedSize()
                            .foregroundStyle(on ? P.ink : P.muted)
                            .frame(maxWidth: .infinity).frame(height: 30)
                            .background(on ? P.paper : .clear, in: Capsule())
                            .shadow(color: on ? .black.opacity(0.08) : .clear, radius: 3, y: 1)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(P.subtle, in: Capsule())
            .padding(.top, 14)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    switch state.settingsTab {
                    case .format: FormatSection()
                    case .subtitles: SubtitlesSection()
                    case .processing: ProcessingSection()
                    case .saving: SavingSection()
                    }
                }
                .padding(.bottom, 20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
    }
}

private struct Group2<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.mulish(12, .bold)).foregroundStyle(P.muted)
            content
        }
        .padding(.top, 16)
    }
}

private struct Field: View {
    let title: String
    @Binding var text: String
    var prompt = ""
    var mono = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.mulish(12.5)).foregroundStyle(P.muted)
            TextField("", text: $text, prompt: Text(prompt).foregroundStyle(P.muted))
                .textFieldStyle(.plain)
                .font(mono ? .system(size: 13, design: .monospaced) : .mulish(14))
                .padding(.horizontal, 12).frame(height: 34)
                .background(P.subtle, in: RoundedRectangle(cornerRadius: 12))
        }
    }
}

// MARK: - Пресет

private struct PresetLine: View {
    @Environment(AppState.self) private var state
    private enum NameDialog { case create, rename }
    @State private var nameDialog: NameDialog?
    @State private var name = ""
    @State private var confirmDelete = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkle").font(.system(size: 13, weight: .bold)).foregroundStyle(P.brandText)
            Menu {
                ForEach(state.presets) { preset in
                    Toggle(preset.name, isOn: Binding(
                        get: { state.selectedPresetID == preset.id },
                        set: { _ in state.applyPreset(preset) }
                    ))
                }
                Divider()
                Button("Сохранить как новый…") { name = ""; nameDialog = .create }
                Button("Переименовать…") { name = state.selectedPreset?.name ?? ""; nameDialog = .rename }
                    .disabled(state.selectedPreset == nil)
                Button("Удалить…", role: .destructive) { confirmDelete = true }
                    .disabled(state.selectedPreset == nil)
                Divider()
                Button("Вернуть встроенные пресеты") { state.restoreBuiltInPresets() }
            } label: {
                (Text(state.selectedPreset?.name ?? "Без пресета").bold()
                    + Text(state.isPresetModified ? ", изменён" : ""))
                    .font(.mulish(14))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            Spacer(minLength: 0)
            if state.isPresetModified, let preset = state.selectedPreset {
                Button("Отменить") { state.applyPreset(preset) }.buttonStyle(LinkButtonStyle())
                    .foregroundStyle(P.muted)
                Button("Сохранить в пресет") { state.updateSelectedPreset() }.buttonStyle(LinkButtonStyle())
                    .help("Записать текущие настройки в «\(preset.name)»")
            }
        }
        .padding(.horizontal, 14).frame(height: 46)
        .background(P.brandSoft, in: RoundedRectangle(cornerRadius: 18))
        .alert(nameDialog == .rename ? "Переименовать пресет" : "Новый пресет",
               isPresented: Binding(get: { nameDialog != nil }, set: { if !$0 { nameDialog = nil } })) {
            TextField("Название", text: $name)
            Button("Отмена", role: .cancel) {}
            Button("Сохранить") {
                let trimmed = name.trimmingCharacters(in: .whitespaces)
                guard !trimmed.isEmpty else { return }
                if nameDialog == .create { state.saveAsNewPreset(named: trimmed) } else { state.renameSelectedPreset(to: trimmed) }
            }
        } message: {
            if nameDialog == .create { Text("Сохранятся текущие настройки, кроме папки загрузок.") }
        }
        .confirmationDialog("Удалить пресет «\(state.selectedPreset?.name ?? "")»?", isPresented: $confirmDelete) {
            Button("Удалить", role: .destructive) { state.deleteSelectedPreset() }
        } message: {
            Text("Текущие настройки останутся как есть.")
        }
    }
}

// MARK: - Формат

private struct FormatSection: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var s = state
        let o = state.options
        Group2(title: "Что скачать") {
            Choices(options: FormatMode.allCases, isOn: { $0 == o.formatMode }, title: {
                switch $0 {
                case .best: "Лучшее видео"
                case .maxHeight: "Ограничить качество"
                case .audioOnly: "Только звук"
                case .custom: "Выбрать формат"
                }
            }) { s.options.formatMode = $0 }
        }
        switch o.formatMode {
        case .best:
            EmptyView()
        case .maxHeight:
            Group2(title: "Качество не выше") {
                Choices(options: [2160, 1440, 1080, 720, 480, 360], isOn: { $0 == o.maxHeight }, title: { "\($0)" }) { s.options.maxHeight = $0 }
            }
        case .audioOnly:
            Group2(title: "Формат звука") {
                Choices(options: AudioFormat.allCases, isOn: { $0 == o.audioFormat }, title: { $0 == .best ? "как есть" : $0.rawValue }) { s.options.audioFormat = $0 }
            }
            Group2(title: "Качество звука") {
                Choices(options: [0, 2, 5, 9], isOn: { $0 == o.audioQuality },
                        title: { [0: "лучшее", 2: "высокое", 5: "среднее", 9: "низкое"][$0] ?? "\($0)" },
                        enabled: o.audioFormat != .best) { s.options.audioQuality = $0 }
            }
        case .custom:
            Group2(title: "Форматы этого видео") {
                if let info = state.currentInfo, !(info.formats ?? []).isEmpty {
                    Picker("Видео", selection: $s.customVideo) {
                        Text("без видео").tag("")
                        ForEach(info.videoFormats) { Text($0.label).tag($0.formatId) }
                    }
                    Picker("Звук", selection: $s.customAudio) {
                        Text("без звука").tag("")
                        ForEach(info.audioFormats) { Text($0.label).tag($0.formatId) }
                    }
                } else {
                    Hint(text: "Откройте одно видео, чтобы увидеть его форматы.")
                }
            }
        }
        if o.formatMode != .audioOnly {
            Group2(title: "Формат файла") {
                Choices(options: Container.allCases, isOn: { $0 == o.container }, title: { $0 == .auto ? "как есть" : $0.rawValue }) { s.options.container = $0 }
            }
        }
    }
}

// MARK: - Субтитры

private let languageNames = [
    "ru": "русский", "en": "английский", "uk": "украинский", "de": "немецкий", "fr": "французский",
    "es": "испанский", "it": "итальянский", "ja": "японский", "zh": "китайский", "all": "все",
]

private struct SubtitlesSection: View {
    @Environment(AppState.self) private var state
    @State private var adding = false
    @State private var code = ""

    var body: some View {
        @Bindable var s = state
        let o = state.options
        let enabled = o.writeSubs || o.autoSubs
        let current = o.subLangs.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        var seen = Set<String>()
        let shown = (["ru", "en"] + current).filter { seen.insert($0).inserted } + ["+"]

        Group2(title: "Скачать") {
            VStack(spacing: 0) {
                ToggleRow(title: "Субтитры автора", isOn: $s.options.writeSubs)
                ToggleRow(title: "Автоматические субтитры", isOn: $s.options.autoSubs)
            }
            .padding(.horizontal, 14)
            .background(P.raised, in: RoundedRectangle(cornerRadius: 16))
        }
        Group2(title: "Языки") {
            Choices(options: shown, isOn: { current.contains($0) }, title: { $0 == "+" ? "Добавить" : languageNames[$0] ?? $0 }, enabled: enabled) { lang in
                if lang == "+" { code = ""; adding = true; return }
                let next = current.contains(lang) ? current.filter { $0 != lang } : current + [lang]
                s.options.subLangs = next.joined(separator: ",")
            }
        }
        Group2(title: "Куда") {
            ToggleRow(title: "Встроить в видеофайл", isOn: $s.options.embedSubs, enabled: enabled && o.formatMode != .audioOnly)
        }
        if let info = state.currentInfo, !info.isPlaylist {
            Group2(title: "У этого видео") {
                Hint(text: "Авторские: " + (info.subtitleLanguages.isEmpty ? "нет" : info.subtitleLanguages.joined(separator: ", ")))
                Hint(text: "Автоматические: " + (info.autoCaptionCount > 0 ? "\(info.autoCaptionCount) языков" : "нет"))
            }
        }
        EmptyView()
            .alert("Язык субтитров", isPresented: $adding) {
                TextField("de", text: $code)
                Button("Отмена", role: .cancel) {}
                Button("Добавить") {
                    let c = code.trimmingCharacters(in: .whitespaces).lowercased()
                    guard !c.isEmpty else { return }
                    let list = state.options.subLangs.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                    state.options.subLangs = (list.contains(c) ? list : list + [c]).joined(separator: ",")
                }
            } message: {
                Text("Код языка: de, fr, ja… или all — все языки.")
            }
    }
}

// MARK: - Обработка

private struct ProcessingSection: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var s = state
        Group2(title: "После скачивания") {
            VStack(spacing: 0) {
                ToggleRow(title: "Встроить обложку", isOn: $s.options.embedThumbnail)
                ToggleRow(title: "Записать название, автора и дату", isOn: $s.options.embedMetadata)
                ToggleRow(title: "Добавить главы", isOn: $s.options.embedChapters)
                ToggleRow(title: "Вырезать рекламные вставки (SponsorBlock)", isOn: $s.options.sponsorBlock)
            }
            .padding(.horizontal, 14)
            .background(P.raised, in: RoundedRectangle(cornerRadius: 16))
        }
        Group2(title: "Фрагмент") {
            ToggleRow(title: "Скачать только фрагмент", isOn: $s.options.cutSection)
            if state.options.cutSection {
                HStack(spacing: 10) {
                    Field(title: "С", text: $s.options.sectionStart, prompt: "0:30")
                    Field(title: "По", text: $s.options.sectionEnd, prompt: "до конца")
                }
            }
        }
        Group2(title: "Плейлист") {
            ToggleRow(title: "Только само видео, даже если ссылка из плейлиста", isOn: $s.options.noPlaylist)
            Field(title: "Какие элементы", text: $s.options.playlistItems, prompt: "например 1-5,8 (пусто — все)")
                .disabled(state.options.noPlaylist)
            ToggleRow(title: "Пропускать уже скачанное (архив в папке)", isOn: $s.options.useArchive)
        }
    }
}

// MARK: - Сохранение

private struct SavingSection: View {
    @Environment(AppState.self) private var state

    private let fields = [
        ("Название", "%(title)s"), ("ID", "%(id)s"), ("Автор", "%(uploader)s"),
        ("Дата загрузки", "%(upload_date>%Y-%m-%d)s"), ("Номер в плейлисте", "%(playlist_index)03d"),
        ("Название плейлиста", "%(playlist)s"), ("Разрешение", "%(resolution)s"),
    ]

    var body: some View {
        @Bindable var s = state
        Group2(title: "Папка") {
            HStack(spacing: 8) {
                Text((state.options.outputDir as NSString).abbreviatingWithTildeInPath)
                    .font(.mulish(14)).lineLimit(1).truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button("Выбрать…", action: chooseFolder).buttonStyle(OutlineButtonStyle())
                Button { NSWorkspace.shared.open(URL(fileURLWithPath: state.options.outputDir)) } label: { Image(systemName: "folder") }
                    .buttonStyle(.borderless).help("Открыть в Finder")
            }
        }
        Group2(title: "Имя файла") {
            Field(title: "Шаблон yt-dlp", text: $s.options.template, mono: true)
            HStack(spacing: 14) {
                Menu("Добавить поле") {
                    ForEach(fields, id: \.1) { name, token in Button(name) { insert(token) } }
                }
                .menuStyle(.borderlessButton).fixedSize()
                Button("Сбросить") { state.options.template = DownloadOptions().template }.buttonStyle(LinkButtonStyle())
            }
        }
        Group2(title: "Cookies из браузера") {
            Choices(options: Browser.allCases, isOn: { $0 == state.options.browser }, title: { $0 == .none ? "не брать" : $0.title }) { s.options.browser = $0 }
            Hint(text: "Для видео с возрастным ограничением, приватных и доступных по подписке.")
        }
        Group2(title: "Скорость") {
            Field(title: "Ограничение", text: $s.options.rateLimit, prompt: "например 2M (пусто — без ограничения)")
            Stepper("Частей одновременно: \(state.options.fragments)", value: $s.options.fragments, in: 1...16)
                .font(.mulish(14))
        }
        Group2(title: "yt-dlp") {
            Hint(text: state.version.isEmpty ? "Версия неизвестна." : "Версия \(state.version). Обновляется в Терминале: brew upgrade yt-dlp")
        }
    }

    /// Вставляет поле перед расширением, чтобы шаблон оставался валидным.
    private func insert(_ token: String) {
        var t = state.options.template
        if let r = t.range(of: ".%(ext)s", options: .backwards) {
            t.insert(contentsOf: " " + token, at: r.lowerBound)
        } else {
            t += token
        }
        state.options.template = t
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
