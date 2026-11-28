import AppKit
import CoreText
import SwiftUI

// MARK: - Шрифты

enum Fonts {
    /// Подключает Nunito и Mulish из Contents/Resources/Fonts. Без них SwiftUI берёт системный шрифт.
    static func register() {
        guard let dir = Bundle.main.resourceURL?.appendingPathComponent("Fonts"),
              let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
        else { return }
        for file in files where file.pathExtension == "ttf" {
            CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
        }
    }
}

extension Font {
    /// Nunito Light — заголовки и крупные цифры.
    static func nunito(_ size: CGFloat) -> Font { .custom("Nunito-Light", size: size) }

    /// Mulish — весь остальной текст.
    static func mulish(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        let name: String
        switch weight {
        case .bold, .heavy, .black: name = "Mulish-Bold"
        case .semibold: name = "Mulish-SemiBold"
        case .medium: name = "Mulish-Medium"
        default: name = "Mulish-Regular"
        }
        return .custom(name, size: size)
    }
}

// MARK: - Цвета

private extension NSColor {
    convenience init(hex: UInt32) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

private extension Color {
    /// Цвет, который сам меняется вместе с тёмной темой macOS.
    init(light: UInt32, dark: UInt32) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(hex: dark) : NSColor(hex: light)
        })
    }
}

/// Палитра: малиновый из иконки на холодном розовато-сером фоне.
enum P {
    static let mist = Color(light: 0xF6F3F5, dark: 0x17111A)      // фон окна
    static let paper = Color(light: 0xFFFFFF, dark: 0x231A26)     // карточки и панели
    static let ink = Color(light: 0x1C1320, dark: 0xF4EEF3)       // основной текст
    static let muted = Color(light: 0x6E6170, dark: 0xA99BA8)     // второстепенный текст
    static let line = Color(light: 0xE6DEE5, dark: 0x352A38)      // разделители
    static let crimson = Color(light: 0xD81B4A, dark: 0xFF4D6D)   // главное действие
    static let wine = Color(light: 0x8C0F4D, dark: 0xFF8FA3)      // выбранное
    static let blush = Color(light: 0xFBE4EA, dark: 0x3A1A28)     // подложка выбранного
    static let leaf = Color(light: 0x178A5E, dark: 0x4CC38A)      // готово
}
