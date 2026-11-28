import Foundation
import Observation

@Observable
final class DownloadItem: Identifiable {
    enum Status { case waiting, downloading, processing, done, failed, cancelled }

    let id = UUID()
    let arguments: [String]
    let outputDir: String
    /// Обложка видео, если ссылку анализировали.
    let thumbnail: String?
    /// Подпись «1080p», «mp3» — как на выбранном «билете».
    let label: String
    /// Длина фрагмента: по ней считается процент, когда качается только кусок видео.
    let sectionLength: Double?
    var title: String
    var status: Status = .waiting
    var progress = 0.0
    var speed = ""
    var eta = ""
    var position = ""
    var stage = ""
    var errorMessage: String?
    /// Временная проблема, пока yt-dlp сам повторяет попытку («Сервер не отвечает, повтор 2 из 10»).
    var notice = ""
    var files: [String] = []
    var log: [String] = []

    @ObservationIgnored var onFinish: (() -> Void)?
    /// Вызывается для каждого готового файла — так он попадает в «Недавние».
    @ObservationIgnored var onFileReady: ((DownloadItem, String) -> Void)?
    @ObservationIgnored private var process: Process?
    @ObservationIgnored private var cancelled = false

    init(title: String, arguments: [String], outputDir: String,
         thumbnail: String? = nil, label: String = "", sectionLength: Double? = nil) {
        self.title = title
        self.arguments = arguments
        self.outputDir = outputDir
        self.thumbnail = thumbnail
        self.label = label
        self.sectionLength = sectionLength
    }

    var isActive: Bool { status == .downloading || status == .processing }
    var isFinished: Bool { status == .done || status == .failed || status == .cancelled }

    var statusLine: String {
        switch status {
        case .waiting:
            return "В очереди"
        case .downloading:
            if !notice.isEmpty { return notice }
            var parts = ["\(Int(progress * 100))%"]
            if !speed.isEmpty { parts.append(speed) }
            if !eta.isEmpty { parts.append("осталось \(eta)") }
            if !position.isEmpty { parts.append("элемент \(position)") }
            return parts.joined(separator: ", ")
        case .processing:
            return stage.isEmpty ? "Обработка…" : stage + "…"
        case .done:
            if files.count > 1 { return "Готово, файлов: \(files.count)" }
            if let f = files.first { return "Готово: " + (f as NSString).lastPathComponent }
            return "Готово (новых файлов нет)"
        case .failed:
            return errorMessage ?? "Ошибка"
        case .cancelled:
            return "Остановлено"
        }
    }

    func start(executable: URL) {
        cancelled = false
        status = .downloading
        progress = 0
        speed = ""; eta = ""; position = ""; stage = ""; notice = ""
        errorMessage = nil
        files = []
        log = []

        let p = Process()
        p.executableURL = executable
        p.arguments = YTDLP.runtimeArguments + arguments
        p.environment = YTDLP.environment
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        p.standardInput = FileHandle.nullDevice

        // Завершаемся только когда и процесс вышел, и весь вывод прочитан.
        let group = DispatchGroup()
        group.enter(); group.enter()
        var exitCode: Int32 = 0

        let splitter = LineSplitter { [weak self] line in
            DispatchQueue.main.async { self?.handle(line) }
        }
        pipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            if data.isEmpty {
                handle.readabilityHandler = nil
                splitter.flush()
                group.leave()
            } else {
                splitter.feed(data)
            }
        }
        p.terminationHandler = { proc in
            exitCode = proc.terminationStatus
            group.leave()
        }
        group.notify(queue: .main) { [weak self] in self?.finish(code: exitCode) }

        do {
            try p.run()
            process = p
        } catch {
            pipe.fileHandleForReading.readabilityHandler = nil
            status = .failed
            errorMessage = error.localizedDescription
            onFinish?()
        }
    }

    func cancel() {
        cancelled = true
        guard let p = process, p.isRunning else {
            if status == .waiting { status = .cancelled }
            return
        }
        // Сначала дочерние процессы (ffmpeg), иначе они держат вывод открытым.
        let pkill = Process()
        pkill.executableURL = URL(fileURLWithPath: "/usr/bin/pkill")
        pkill.arguments = ["-TERM", "-P", "\(p.processIdentifier)"]
        try? pkill.run()
        pkill.waitUntilExit()
        p.terminate()
    }

    private func finish(code: Int32) {
        process = nil
        speed = ""; eta = ""; stage = ""; notice = ""
        if cancelled {
            status = .cancelled
        } else if code == 0 {
            status = .done
            progress = 1
            files.forEach { onFileReady?(self, $0) }
        } else {
            status = .failed
            if errorMessage == nil { errorMessage = "yt-dlp завершился с кодом \(code)" }
        }
        onFinish?()
    }

    private func handle(_ line: String) {
        if let p = YTDLP.parseProgress(line) {
            if let f = p.fraction { progress = f }
            speed = p.speed
            eta = p.eta
            position = p.position
            if !p.title.isEmpty { title = p.title }
            status = .downloading
            stage = ""
            notice = ""
            return
        }
        if let f = YTDLP.parseFfmpeg(line) {
            // Прогресс ffmpeg не пишем в журнал: таких строк сотни.
            if let length = sectionLength { progress = min(max(f.seconds / length, 0), 1) }
            speed = f.bytes.map { "скачано " + formatBytes($0) } ?? ""
            eta = ""
            if status != .processing { status = .downloading }
            return
        }

        log.append(line)
        if let n = YTDLP.retryNotice(line) { notice = n }
        if log.count > 3000 { log.removeFirst(log.count - 3000) }

        if line.hasPrefix(YTDLP.fileMarker) {
            files.append(String(line.dropFirst(YTDLP.fileMarker.count)))
        } else if line.hasPrefix("ERROR:") {
            errorMessage = line.dropFirst(6).trimmingCharacters(in: .whitespaces)
        } else if let name = YTDLP.stage(line) {
            status = .processing
            stage = name
        }
    }
}
