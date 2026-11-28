import Foundation

// Подписи и оценки, которые показывает окно. Без SwiftUI — проверяются тестами.

extension DownloadOptions {
    /// Крупная подпись «билета»: 1080p, mp3, 720p… По `info` «лучшее» уточняется до реальной высоты.
    func shortLabel(_ info: MediaInfo? = nil) -> String {
        let top = info?.videoFormats.compactMap(\.height).max()
        switch formatMode {
        case .best: return top.map { "\($0)p" } ?? "Лучшее"
        // Видео бывает ниже порога: «не выше 1080p» для ролика 240p — это 240p.
        case .maxHeight: return "\(min(maxHeight, top ?? maxHeight))p"
        case .audioOnly: return audioFormat == .best ? "Звук" : audioFormat.rawValue
        case .custom: return "Свой"
        }
    }

    /// Что получится: «Видео mp4», «Только звук»…
    var kindLabel: String {
        switch formatMode {
        case .audioOnly: return "Только звук"
        case .custom: return "Выбранный формат"
        default: return container == .auto ? "Видео" : "Видео \(container.rawValue)"
        }
    }

    /// Длина фрагмента в секундах, если включено «Только фрагмент» и длина известна.
    func sectionLength(duration: Double?) -> Double? {
        guard cutSection else { return nil }
        let start = parseTime(sectionStart) ?? 0
        guard let end = parseTime(sectionEnd) ?? duration else { return nil }
        let length = end - start
        return length > 0 ? length : nil
    }
}

extension MediaInfo {
    /// Примерный размер файла в байтах или nil, если yt-dlp его не сообщил. Для фрагмента — пропорционально длине.
    func estimateSize(_ o: DownloadOptions, custom: (video: String, audio: String)? = nil) -> Double? {
        let bestAudio = audioFormats.first { $0.size != nil }?.size
        func withAudio(_ v: MediaFormat?) -> Double? {
            guard let v, let size = v.size else { return nil }
            return size + (v.hasAudio ? 0 : (bestAudio ?? 0))
        }
        let total: Double?
        switch o.formatMode {
        case .audioOnly: total = bestAudio
        case .best: total = withAudio(videoFormats.first { $0.size != nil })
        case .maxHeight: total = withAudio(videoFormats.first { $0.size != nil && ($0.height ?? 0) <= o.maxHeight })
        case .custom:
            let ids = [custom?.video, custom?.audio].compactMap { $0 }.filter { !$0.isEmpty }
            let sizes = ids.map { id in (formats ?? []).first { $0.formatId == id }?.size }
            total = ids.isEmpty || sizes.contains(where: { $0 == nil }) ? nil : sizes.compactMap { $0 }.reduce(0, +)
        }
        guard let total, o.cutSection, let d = duration, d > 0 else { return total }
        let start = parseTime(o.sectionStart) ?? 0
        let end = parseTime(o.sectionEnd) ?? d
        return total * (min(max(end - start, 0), d) / d)
    }
}

/// «1:02:03», «4:07», «95» → секунды. Пусто или мусор → nil.
func parseTime(_ text: String) -> Double? {
    let parts = text.trimmingCharacters(in: .whitespaces).split(separator: ":", omittingEmptySubsequences: false)
    guard !parts.isEmpty, parts.count <= 3, !parts.contains(where: { $0.trimmingCharacters(in: .whitespaces).isEmpty }) else { return nil }
    var total = 0.0
    for p in parts {
        guard let v = Double(p.trimmingCharacters(in: .whitespaces)) else { return nil }
        total = total * 60 + v
    }
    return total
}

/// Секунды → «4:07» или «1:02:03».
func formatTime(_ seconds: Double) -> String {
    let s = Int(max(seconds, 0))
    return s >= 3600
        ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
        : String(format: "%d:%02d", s / 60, s % 60)
}

func formatBytes(_ bytes: Double) -> String {
    ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
}

/// Готовая загрузка — для списка «Недавние», переживает перезапуск.
struct HistoryEntry: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var label: String
    var path: String
    var thumbnail: String?
    var bytes: Int64
    var finishedAt: Date
}
