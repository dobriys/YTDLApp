import Foundation
import Testing
@testable import YTDLApp

private func info(_ json: String) throws -> MediaInfo {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    return try decoder.decode(MediaInfo.self, from: Data(json.utf8))
}

private let sample = """
{"title":"T","duration":100,
 "formats":[
   {"format_id":"140","ext":"m4a","vcodec":"none","acodec":"mp4a","filesize":1000000},
   {"format_id":"136","ext":"mp4","height":720,"vcodec":"avc1","acodec":"none","filesize":4000000},
   {"format_id":"137","ext":"mp4","height":1080,"vcodec":"avc1","acodec":"none","filesize":9000000}
 ]}
"""

@Suite struct ProgressParsing {
    @Test func progressLine() throws {
        let p = try #require(YTDLP.parseProgress("[PROG] 42.5%|  1.20MiB/s|00:31|2|10|Title | with bar"))
        #expect(abs(p.fraction! - 0.425) < 1e-9)
        #expect(p.speed == "1.20MiB/s")
        #expect(p.position == "2 из 10")
        // Название с «|» раньше портилось.
        #expect(p.title == "Title | with bar")
        let na = try #require(YTDLP.parseProgress("[PROG]  5.0%|Unknown B/s|NA|NA|NA|NA"))
        #expect(na.speed == "" && na.position == "")
        #expect(YTDLP.parseProgress("[download] 5%") == nil)
    }

    @Test func ffmpegLine() throws {
        let f = try #require(YTDLP.parseFfmpeg("frame= 3566 fps=113 q=-1.0 size=   13568KiB time=00:00:56.82 bitrate=1956.1kbits/s speed= 1.8x"))
        #expect(abs(f.seconds - 56.82) < 1e-9)
        #expect(f.bytes == 13_893_632.0)  // 13568 КиБ
        #expect(YTDLP.parseFfmpeg("frame=    1 fps=1.0 size=       0KiB time=N/A bitrate=N/A") == nil)
    }

    @Test func retries() {
        let line = "[download] Got error: HTTPSConnectionPool(host='rr3---sn-x.googlevideo.com', port=443): Read timed out. (read timeout=20.0). Retrying (3/10)..."
        #expect(YTDLP.retryNotice(line) == "Сервер с видео не отвечает, повтор 3 из 10")
        #expect(YTDLP.retryNotice("[download] Got error: Connection reset. Retrying fragment 12 (2/10)...") == "Ошибка сети, повтор 2 из 10")
        #expect(YTDLP.retryNotice("[download] Destination: x.mp4") == nil)
    }

    @Test func stages() {
        #expect(YTDLP.stage("[Merger] Merging formats into x") == "Склейка видео и звука")
        #expect(YTDLP.stage("[FixupM3u8] Fixing") == "Исправление файла")
        #expect(YTDLP.stage("[youtube] abc: Downloading webpage") == nil)
    }
}

@Suite struct Presentation {
    @Test func labels() throws {
        let i = try info(sample)
        #expect(DownloadOptions().shortLabel(i) == "1080p")
        #expect(DownloadOptions().shortLabel() == "Лучшее")
        var o = DownloadOptions()
        o.formatMode = .maxHeight
        o.maxHeight = 2160
        #expect(o.shortLabel(i) == "1080p")
        o.maxHeight = 720
        #expect(o.shortLabel(i) == "720p")
        o.formatMode = .audioOnly
        #expect(o.shortLabel() == "mp3")
        #expect(o.kindLabel == "Только звук")
    }

    @Test func sizes() throws {
        let i = try info(sample)
        #expect(i.estimateSize(DownloadOptions()) == 10_000_000)
        var o = DownloadOptions()
        o.formatMode = .maxHeight
        o.maxHeight = 720
        #expect(i.estimateSize(o) == 5_000_000)
        o.formatMode = .audioOnly
        #expect(i.estimateSize(o) == 1_000_000)
        o.formatMode = .custom
        #expect(i.estimateSize(o, custom: ("136", "140")) == 5_000_000)
        #expect(i.estimateSize(o, custom: ("999", "")) == nil)
        var cut = DownloadOptions()
        cut.cutSection = true
        cut.sectionStart = "0:25"
        cut.sectionEnd = "1:15"
        #expect(i.estimateSize(cut) == 5_000_000)
        #expect(cut.sectionLength(duration: 100) == 50)
    }

    @Test func time() {
        #expect(parseTime("4:07") == 247)
        #expect(parseTime("1:02:03") == 3723)
        #expect(parseTime("95") == 95)
        #expect(parseTime("") == nil)
        #expect(parseTime("abc") == nil)
        #expect(formatTime(247) == "4:07")
        #expect(formatTime(3723.4) == "1:02:03")
    }

    @Test func historyRoundTrip() throws {
        let items = [HistoryEntry(title: "T", label: "mp3", path: "/a.mp3", thumbnail: nil, bytes: 10, finishedAt: Date(timeIntervalSince1970: 5))]
        let back = try JSONDecoder().decode([HistoryEntry].self, from: JSONEncoder().encode(items))
        #expect(back == items)
    }
}

@Suite struct Environment {
    /// Системный прокси (например, от ai-proxy) пропускает страницу YouTube,
    /// но не само видео — загрузка висела на «Подключаюсь…».
    @Test func dropsInheritedProxy() {
        let env = YTDLP.environment(from: [
            "PATH": "/usr/bin",
            "http_proxy": "http://127.0.0.1:1", "https_proxy": "http://127.0.0.1:1",
            "HTTP_PROXY": "http://127.0.0.1:1", "HTTPS_PROXY": "http://127.0.0.1:1",
            "ALL_PROXY": "socks5://127.0.0.1:1", "all_proxy": "socks5://127.0.0.1:1",
            "HOME": "/Users/x",
        ])
        #expect(env.keys.allSatisfy { !$0.lowercased().hasSuffix("_proxy") })
        #expect(env["HOME"] == "/Users/x")
        #expect(env["PATH"]!.hasPrefix("/opt/homebrew/bin:"))
    }
}
