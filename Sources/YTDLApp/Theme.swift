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

/// Палитра из Loopra: серый фон, белые карточки, синий акцент, чёрные кнопки.
enum P {
    static let mist = Color(light: 0xF4F4F5, dark: 0x111112)       // фон окна
    static let paper = Color(light: 0xFFFFFF, dark: 0x1C1C1E)      // карточки и панели
    static let raised = Color(light: 0xF7F7F8, dark: 0x242426)     // вложенные подложки
    static let subtle = Color(light: 0xF2F4F7, dark: 0x28282B)     // сегменты, поля
    static let ink = Color(light: 0x101828, dark: 0xF5F5F7)        // основной текст
    static let secondary = Color(light: 0x344054, dark: 0xD4D4D8)  // текст потише
    static let muted = Color(light: 0x667085, dark: 0x9A9AA1)      // второстепенный текст
    static let line = Color(light: 0xEAECF0, dark: 0x2E2E32)       // рамки и разделители
    static let lineStrong = Color(light: 0xD0D5DD, dark: 0x3C3C41) // пунктир, заметные рамки
    static let brand = Color(light: 0x1570EF, dark: 0x1570EF)      // главное действие
    static let brandText = Color(light: 0x1570EF, dark: 0x53B1FD)  // синий текст и выбранное
    static let brandSoft = Color(light: 0xEFF8FF, dark: 0x28282B)  // подложка выбранного
    static let aiSoft = Color(light: 0xEEF4FF, dark: 0x28282B)     // подсказки
    static let aiText = Color(light: 0x3538CD, dark: 0xA4BCFD)
    static let inverse = Color(light: 0x101828, dark: 0xF5F5F7)    // чёрная кнопка, нижняя панель
    static let onInverse = Color(light: 0xFFFFFF, dark: 0x101828)
    static let controlOn = Color(light: 0x101828, dark: 0x17B26A)  // выбранный вариант, переключатель
    static let onControl = Color(light: 0xFFFFFF, dark: 0xFFFFFF)
    static let danger = Color(light: 0xD92D20, dark: 0xFDA29B)     // ошибки
    static let dangerSoft = Color(light: 0xFEF3F2, dark: 0x28282B)
    static let leaf = Color(light: 0x17B26A, dark: 0x75E0A7)       // готово

    /// Синий градиент «главной» карточки — текущая загрузка, значок приложения.
    static let heroGradient = LinearGradient(
        colors: [Color(red: 0.04, green: 0.25, blue: 0.72), Color(red: 0.08, green: 0.44, blue: 0.94), Color(red: 0.33, green: 0.69, blue: 0.99)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
}
