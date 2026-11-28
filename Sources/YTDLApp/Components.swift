import AppKit
import SwiftUI

// MARK: - Обложки

/// Обложки по ссылке. Кеш общий, чтобы списки не грузили одно и то же заново.
@MainActor
private enum ThumbCache {
    static let images = NSCache<NSString, NSImage>()

    static func load(_ url: String) async -> NSImage? {
        if let img = images.object(forKey: url as NSString) { return img }
        guard let u = URL(string: url),
              let (data, _) = try? await URLSession.shared.data(from: u),
              let img = NSImage(data: data) else { return nil }
        images.setObject(img, forKey: url as NSString)
        return img
    }
}

/// Обложка видео. Пока картинки нет — малиновый градиент.
struct CoverView: View {
    let url: String?
    var gray = false
    @State private var image: NSImage?

    var body: some View {
        Color.clear
            .background(LinearGradient(colors: [Color(red: 1, green: 0.54, blue: 0.42), Color(red: 0.85, green: 0.11, blue: 0.29), Color(red: 0.36, green: 0.07, blue: 0.25)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay {
                if let image {
                    Image(nsImage: image).resizable().scaledToFill()
                }
            }
            .grayscale(gray ? 1 : 0)
            .overlay { if gray { Color.black.opacity(0.15) } }
            .clipped()
            .task(id: url) {
                image = nil
                if let url { image = await ThumbCache.load(url) }
            }
    }
}

/// Обложка «проявляется» слева направо: серая часть ещё не скачана.
struct DevelopingCover: View {
    let url: String?
    let progress: Double

    var body: some View {
        GeometryReader { g in
            let p = min(max(progress, 0), 1)
            ZStack(alignment: .leading) {
                CoverView(url: url, gray: true)
                CoverView(url: url)
                    .mask(alignment: .leading) { Rectangle().frame(width: g.size.width * p) }
                if p > 0.005 && p < 0.995 {
                    Rectangle().fill(.white).frame(width: 3)
                        .shadow(color: .white.opacity(0.8), radius: 6)
                        .offset(x: g.size.width * p - 1.5)
                }
            }
        }
    }
}

/// Косые полосы поверх обложки — идёт обработка (склейка, конвертация).
struct Stripes: View {
    var body: some View {
        Canvas { ctx, size in
            var x = -size.height
            while x < size.width {
                var path = Path()
                path.move(to: CGPoint(x: x, y: size.height))
                path.addLine(to: CGPoint(x: x + size.height, y: 0))
                ctx.stroke(path, with: .color(.white.opacity(0.3)), lineWidth: 8)
                x += 16
            }
        }
        .allowsHitTesting(false)
    }
}

/// Маленькая обложка с состоянием: серая — ждёт, полосы — обработка, проявляется — качается.
struct ItemThumb: View {
    let item: DownloadItem

    var body: some View {
        Group {
            switch item.status {
            case .downloading: DevelopingCover(url: item.thumbnail, progress: item.progress)
            case .processing: CoverView(url: item.thumbnail).overlay { Stripes() }
            case .done: CoverView(url: item.thumbnail)
            default: CoverView(url: item.thumbnail, gray: true)
            }
        }
        .frame(width: 72, height: 42)
        .clipShape(RoundedRectangle(cornerRadius: 9))
    }
}

// MARK: - Выбор

/// «Билет» качества: крупная подпись, название пресета и примерный размер.
struct Ticket: View {
    let label: String
    let kind: String
    let size: String?
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                Text(label).font(.nunito(30)).foregroundStyle(selected ? P.wine : P.ink).lineLimit(1)
                Text(kind).font(.mulish(12.5)).foregroundStyle(P.muted).lineLimit(2, reservesSpace: true)
                Text(size ?? " ").font(.mulish(13, .bold)).foregroundStyle(selected ? P.wine : P.ink)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14).padding(.vertical, 12)
            .background(selected ? P.blush : P.paper, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(selected ? P.crimson : .clear, lineWidth: 2))
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }
}

/// Раскладка «в строку с переносом» для кнопок-вариантов.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0,
                      height: rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for i in row.indices {
                let size = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row { var indices: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows = [Row()]
        for i in subviews.indices {
            let size = subviews[i].sizeThatFits(.unspecified)
            if !rows[rows.count - 1].indices.isEmpty && rows[rows.count - 1].width + spacing + size.width > width {
                rows.append(Row())
            }
            var row = rows[rows.count - 1]
            row.width += (row.indices.isEmpty ? 0 : spacing) + size.width
            row.height = max(row.height, size.height)
            row.indices.append(i)
            rows[rows.count - 1] = row
        }
        return rows
    }
}

/// Кнопки-варианты вместо выпадающих списков.
struct Choices<T: Hashable>: View {
    let options: [T]
    let isOn: (T) -> Bool
    let title: (T) -> String
    var enabled = true
    let pick: (T) -> Void

    var body: some View {
        FlowLayout {
            ForEach(options, id: \.self) { o in
                let on = isOn(o)
                Button { pick(o) } label: {
                    Text(title(o))
                        .font(.mulish(13.5, .semibold))
                        .foregroundStyle(!enabled ? P.muted : on ? P.mist : P.ink)
                        .padding(.horizontal, 12).frame(height: 32)
                        .background(on ? P.ink : P.mist, in: RoundedRectangle(cornerRadius: 10))
                        .contentShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .disabled(!enabled)
            }
        }
    }
}

struct ToggleRow: View {
    let title: String
    @Binding var isOn: Bool
    var enabled = true

    var body: some View {
        Toggle(isOn: $isOn) {
            Text(title).font(.mulish(14)).foregroundStyle(enabled ? P.ink : P.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        .tint(P.crimson)
        .controlSize(.small)
        .disabled(!enabled)
        .frame(minHeight: 36)
    }
}

// MARK: - Кнопки

/// Главная кнопка: малиновая «пилюля».
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.mulish(17, .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 26).frame(height: 54)
            .background(enabled ? P.crimson : P.muted.opacity(0.5), in: Capsule())
            .shadow(color: enabled ? P.crimson.opacity(0.3) : .clear, radius: 12, y: 6)
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

/// Тонкая кнопка с рамкой: «Остановить», «Выбрать…».
struct OutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.mulish(13, .bold))
            .foregroundStyle(P.ink)
            .padding(.horizontal, 12).frame(height: 28)
            .background(P.paper, in: Capsule())
            .overlay(Capsule().strokeBorder(P.line, lineWidth: 1.5))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Текстовая малиновая кнопка: «Показать», «Скопировать».
struct LinkButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.mulish(13, .semibold))
            .foregroundStyle(P.crimson)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Подсказка клавиш: ⌘↩, ⇧⌘V.
struct Kbd: View {
    let text: String
    var onAccent = false

    var body: some View {
        Text(text)
            .font(.mulish(11.5, .bold))
            .foregroundStyle(onAccent ? .white : P.muted)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(onAccent ? Color.white.opacity(0.2) : P.mist, in: RoundedRectangle(cornerRadius: 5))
    }
}

struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text).font(.mulish(15, .semibold)).foregroundStyle(P.ink)
    }
}

struct Hint: View {
    let text: String
    var body: some View {
        Text(text).font(.mulish(13.5)).foregroundStyle(P.muted).fixedSize(horizontal: false, vertical: true)
    }
}

struct ErrorBox: View {
    let text: String
    var action: (String, () -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(text).font(.mulish(14)).foregroundStyle(P.wine).textSelection(.enabled).lineLimit(6)
            if let action {
                Button(action.0, action: action.1).buttonStyle(OutlineButtonStyle())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(P.blush, in: RoundedRectangle(cornerRadius: 14))
    }
}

/// Журнал yt-dlp для одной загрузки.
struct LogView: View {
    let item: DownloadItem
    var onClose: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text("Журнал").font(.nunito(22))
                Spacer()
                Button("Скопировать") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(fullText, forType: .string)
                }
                .buttonStyle(LinkButtonStyle())
                Button("Закрыть", action: onClose)
                    .buttonStyle(OutlineButtonStyle())
                    .keyboardShortcut(.cancelAction)
                    .padding(.leading, 12)
            }
            ScrollView {
                Text(fullText.isEmpty ? "Пока пусто" : fullText)
                    .font(.system(size: 11, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .defaultScrollAnchor(.bottom)
        }
        .padding(20)
        .frame(width: 720, height: 420)
        .background(P.paper)
    }

    private var fullText: String {
        (YTDLP.commandLine(item.arguments) + "\n\n" + item.log.joined(separator: "\n"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
