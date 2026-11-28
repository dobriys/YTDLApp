import AppKit
import Observation

@MainActor
@Observable
final class AppState {
    static let shared = AppState()

    var urlText = ""
    var options: DownloadOptions
    var info: MediaInfo?
    var infoURL: String?
    var customVideo = ""
    var customAudio = ""
    var isAnalyzing = false
    var analyzeError: String?
    var queue: [DownloadItem] = []
    var version = ""
    var presets: [Preset]
    var selectedPresetID: UUID?
    /// Готовые файлы, новые сверху. Хранятся между запусками.
    var history: [HistoryEntry] = []
    var settingsOpen = false
    var settingsTab: SettingsTab = .format
    /// Ссылка, которая сейчас лежит в буфере обмена (если там ссылка).
    var clipboardLink: String?

    enum SettingsTab: String, CaseIterable, Identifiable {
        case format = "Формат", subtitles = "Субтитры", processing = "Обработка", saving = "Сохранение"
        var id: Self { self }
    }

    let executable = YTDLP.locate()
    let maxConcurrent = 2

    @ObservationIgnored private var analyzeToken = 0
    @ObservationIgnored private var clipboardChange = -1
    private static let historyKey = "history"
    private static let optionsKey = "options"
    private static let presetsKey = "presets"
    private static let selectedPresetKey = "selectedPreset"

    private init() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: Self.optionsKey),
           let saved = try? JSONDecoder().decode(DownloadOptions.self, from: data) {
            options = saved
        } else {
            options = DownloadOptions()
        }
        if let data = defaults.data(forKey: Self.presetsKey),
           let saved = try? JSONDecoder().decode([Preset].self, from: data) {
            presets = saved
            selectedPresetID = defaults.string(forKey: Self.selectedPresetKey).flatMap(UUID.init(uuidString:))
        } else {
            presets = Preset.builtIn
            let current = options
            selectedPresetID = presets.first { current == current.applying($0.options) }?.id
        }
        if let data = defaults.data(forKey: Self.historyKey),
           let saved = try? JSONDecoder().decode([HistoryEntry].self, from: data) {
            history = saved
        }
        if let exe = executable {
            Task {
                if let r = try? await YTDLP.capture(exe, ["--version"]) {
                    version = String(decoding: r.out, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
        }
    }

    func saveOptions() {
        if let data = try? JSONEncoder().encode(options) {
            UserDefaults.standard.set(data, forKey: Self.optionsKey)
        }
    }

    // MARK: Пресеты

    var selectedPreset: Preset? {
        presets.first { $0.id == selectedPresetID }
    }

    var isPresetModified: Bool {
        guard let preset = selectedPreset else { return false }
        return options != options.applying(preset.options)
    }

    func applyPreset(_ preset: Preset) {
        selectedPresetID = preset.id
        options = options.applying(preset.options)
        savePresets()
    }

    func updateSelectedPreset() {
        guard let i = presets.firstIndex(where: { $0.id == selectedPresetID }) else { return }
        presets[i].options = options
        savePresets()
    }

    func saveAsNewPreset(named name: String) {
        let preset = Preset(name: name, options: options)
        presets.append(preset)
        selectedPresetID = preset.id
        savePresets()
    }

    func renameSelectedPreset(to name: String) {
        guard let i = presets.firstIndex(where: { $0.id == selectedPresetID }) else { return }
        presets[i].name = name
        savePresets()
    }

    func deleteSelectedPreset() {
        presets.removeAll { $0.id == selectedPresetID }
        selectedPresetID = nil
        savePresets()
    }

    /// Возвращает встроенные пресеты к исходному виду, свои пресеты не трогает.
    func restoreBuiltInPresets() {
        let builtInIDs = Set(Preset.builtIn.map(\.id))
        presets = Preset.builtIn + presets.filter { !builtInIDs.contains($0.id) }
        savePresets()
    }

    private func savePresets() {
        let defaults = UserDefaults.standard
        if let data = try? JSONEncoder().encode(presets) {
            defaults.set(data, forKey: Self.presetsKey)
        }
        defaults.set(selectedPresetID?.uuidString, forKey: Self.selectedPresetKey)
    }

    // MARK: Ссылки и загрузка

    var urls: [String] {
        urlText.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    /// Информация актуальна, только если анализировали ровно ту ссылку, что сейчас в поле.
    var currentInfo: MediaInfo? {
        urls == [infoURL] ? info : nil
    }

    private var customSelection: (video: String, audio: String)? {
        currentInfo == nil ? nil : (customVideo, customAudio)
    }

    var commandPreview: String {
        let shown = urls.isEmpty ? ["<ссылка>"] : urls
        return YTDLP.commandLine(YTDLP.arguments(options, urls: shown, custom: customSelection))
    }

    /// Показывать экран видео: ссылку уже открыли (идёт анализ, есть ответ или ошибка) или ссылок несколько.
    var showsVideo: Bool {
        guard !urls.isEmpty else { return false }
        return isAnalyzing || analyzeError != nil || currentInfo != nil || urls.count > 1
    }

    func pasteAndAnalyze() {
        guard let text = NSPasteboard.general.string(forType: .string)?
            .trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return }
        receive(text)
    }

    /// Текст из буфера, перетаскивания или «Открыть»: достаёт ссылки и запускает анализ.
    func receive(_ text: String) {
        let found = text.matches(of: #/https?://\S+/#).map { String($0.output) }
        urlText = (found.isEmpty ? [text.trimmingCharacters(in: .whitespacesAndNewlines)] : found).joined(separator: " ")
        analyze()
    }

    /// Проверяет буфер обмена — только если он изменился с прошлого раза.
    func refreshClipboard() {
        let pb = NSPasteboard.general
        guard pb.changeCount != clipboardChange else { return }
        clipboardChange = pb.changeCount
        clipboardLink = pb.string(forType: .string)
            .flatMap { $0.firstMatch(of: #/https?://\S+/#) }
            .map { String($0.output) }
    }

    func closeLink() {
        urlText = ""
        analyzeError = nil
    }

    func analyze() {
        guard let exe = executable, let url = urls.first else { return }
        analyzeToken += 1
        let token = analyzeToken
        isAnalyzing = true
        analyzeError = nil

        let args = ["-J", "--flat-playlist", "--no-warnings"] + YTDLP.cookieArguments(options) + ["--", url]
        Task {
            defer { if token == analyzeToken { isAnalyzing = false } }
            do {
                let result = try await YTDLP.capture(exe, args)
                guard token == analyzeToken else { return }
                guard result.status == 0 else {
                    analyzeError = YTDLP.errorText(from: result.err)
                    return
                }
                let decoder = JSONDecoder()
                decoder.keyDecodingStrategy = .convertFromSnakeCase
                let decoded = try decoder.decode(MediaInfo.self, from: result.out)
                // Фрагмент относится к конкретному видео: у новой ссылки начинаем с целого.
                if url != infoURL {
                    options.cutSection = false
                    options.sectionStart = ""
                    options.sectionEnd = ""
                }
                info = decoded
                infoURL = url
                customVideo = decoded.videoFormats.first?.formatId ?? ""
                customAudio = decoded.audioFormats.first?.formatId ?? ""
            } catch {
                if token == analyzeToken { analyzeError = error.localizedDescription }
            }
        }
    }

    func enqueue() {
        let list = urls
        guard !list.isEmpty else { return }
        let custom = customSelection
        let single = list.count == 1 ? currentInfo : nil
        let label = options.shortLabel(single)
        let length = options.sectionLength(duration: single?.duration)
        for url in list {
            let title = single?.title ?? url
            let args = YTDLP.arguments(options, urls: [url], custom: custom)
            let item = DownloadItem(title: title, arguments: args, outputDir: options.outputDir,
                                    thumbnail: single?.thumbnailURL?.absoluteString, label: label, sectionLength: length)
            item.onFinish = { [weak self] in self?.pump() }
            item.onFileReady = { [weak self] item, path in self?.record(item, path: path) }
            queue.append(item)
        }
        pump()
    }

    func pump() {
        guard let exe = executable else { return }
        var running = queue.filter(\.isActive).count
        for item in queue where item.status == .waiting && running < maxConcurrent {
            item.start(executable: exe)
            running += 1
        }
    }

    func retry(_ item: DownloadItem) {
        item.status = .waiting
        pump()
    }

    func remove(_ item: DownloadItem) {
        item.cancel()
        queue.removeAll { $0.id == item.id }
    }

    func clearFinished() {
        queue.removeAll(where: \.isFinished)
    }

    func cancelAll() {
        queue.forEach { $0.cancel() }
    }

    // MARK: Недавние

    private func record(_ item: DownloadItem, path: String) {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: path) else { return }
        history.removeAll { $0.path == path }
        let title = item.files.count > 1 ? ((path as NSString).lastPathComponent as NSString).deletingPathExtension : item.title
        history.insert(HistoryEntry(title: title, label: item.label, path: path, thumbnail: item.thumbnail,
                                    bytes: (attrs[.size] as? NSNumber)?.int64Value ?? 0, finishedAt: Date()), at: 0)
        if history.count > 50 { history.removeLast(history.count - 50) }
        saveHistory()
    }

    func forget(_ entry: HistoryEntry) {
        history.removeAll { $0.id == entry.id }
        saveHistory()
    }

    func clearHistory() {
        history.removeAll()
        saveHistory()
    }

    private func saveHistory() {
        if let data = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(data, forKey: Self.historyKey)
        }
    }

    static func reveal(_ paths: [String], fallback: String) {
        let urls = paths.map { URL(fileURLWithPath: $0) }.filter { FileManager.default.fileExists(atPath: $0.path) }
        if urls.isEmpty {
            NSWorkspace.shared.open(URL(fileURLWithPath: fallback))
        } else {
            NSWorkspace.shared.activateFileViewerSelecting(urls)
        }
    }

    static func open(_ path: String) {
        NSWorkspace.shared.open(URL(fileURLWithPath: path))
    }
}
