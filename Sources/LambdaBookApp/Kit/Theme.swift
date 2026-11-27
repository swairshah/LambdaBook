import AppKit
import LambdaCore
import SwiftUI

extension NSColor {
    static func adaptive(light: NSColor, dark: NSColor) -> NSColor {
        NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        }
    }

    static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: r, green: g, blue: b, alpha: a)
    }
}

private func dynamic(_ light: NSColor, _ dark: NSColor) -> Color {
    Color(nsColor: .adaptive(light: light, dark: dark))
}

/// Gwern monochrome ink-on-paper merged with Tiro's quiet paper/margin surfaces.
enum Ink {
    static let pageNS = NSColor.adaptive(light: .rgb(1, 1, 1), dark: .rgb(0.05, 0.05, 0.055))
    static let page = Color(nsColor: pageNS)
    /// Sidebar: a breath off the reading paper, like Tiro.
    static let margin = dynamic(.rgb(0.980, 0.980, 0.984), .rgb(0.082, 0.084, 0.092))
    static let card = dynamic(.rgb(0.985, 0.985, 0.988), .rgb(0.105, 0.108, 0.118))
    static let cardElevated = dynamic(.rgb(1, 1, 1), .rgb(0.12, 0.125, 0.138))

    static let primaryNS = NSColor.adaptive(light: .rgb(0.07, 0.07, 0.08), dark: .rgb(0.94, 0.94, 0.95))
    static let secondaryNS = NSColor.adaptive(light: .rgb(0.36, 0.36, 0.39), dark: .rgb(0.65, 0.66, 0.69))
    static let faintNS = NSColor.adaptive(light: .rgb(0.56, 0.56, 0.59), dark: .rgb(0.46, 0.47, 0.50))

    static let primary = Color(nsColor: primaryNS)
    static let secondary = Color(nsColor: secondaryNS)
    static let faint = Color(nsColor: faintNS)

    static let fill = dynamic(.rgb(0.945, 0.945, 0.953), .rgb(0.16, 0.165, 0.18))
    static let fillStrong = dynamic(.rgb(0.895, 0.895, 0.91), .rgb(0.22, 0.23, 0.25))
    static let shade = dynamic(.rgb(0.965, 0.965, 0.97), .rgb(0.11, 0.114, 0.125))
    static let shadeDeep = dynamic(.rgb(0.935, 0.935, 0.942), .rgb(0.145, 0.15, 0.165))

    static let border = dynamic(.rgb(0, 0, 0, 0.09), .rgb(1, 1, 1, 0.12))
    static let rule = dynamic(.rgb(0, 0, 0, 0.22), .rgb(1, 1, 1, 0.25))
    static let ruleStrong = dynamic(.rgb(0, 0, 0, 0.72), .rgb(1, 1, 1, 0.72))

    static let buttonText = dynamic(.rgb(1, 1, 1), .rgb(0.06, 0.06, 0.07))
    static let pass = dynamic(.rgb(0.12, 0.45, 0.24), .rgb(0.42, 0.82, 0.55))
    static let fail = dynamic(.rgb(0.68, 0.16, 0.16), .rgb(0.92, 0.45, 0.45))

    static let columnWidth: CGFloat = 670

    // MARK: - Gwern Typography (Bundled Reader font family)

    static func serif(_ size: CGFloat, weight: Font.Weight = .regular, italic: Bool = false) -> Font {
        let name: String
        switch (weight, italic) {
        case (.bold, true), (.semibold, true), (.heavy, true), (.black, true):
            name = "Reader-BoldItalic"
        case (.bold, false), (.semibold, false), (.heavy, false), (.black, false):
            name = "Reader-Bold"
        case (.medium, true):
            name = "Reader-MediumItalic"
        case (.medium, false):
            name = "Reader-Medium"
        case (.light, true), (.thin, true), (.ultraLight, true):
            name = "Reader-LightItalic"
        case (.light, false), (.thin, false), (.ultraLight, false):
            name = "Reader-Light"
        case (_, true):
            name = "Reader-Italic"
        default:
            name = "Reader-Regular"
        }
        return .custom(name, size: size)
    }

    static func serifNS(_ size: CGFloat, weight: NSFont.Weight = .regular, italic: Bool = false) -> NSFont {
        let name: String
        if weight.rawValue >= NSFont.Weight.semibold.rawValue {
            name = italic ? "Reader-BoldItalic" : "Reader-Bold"
        } else if weight.rawValue >= NSFont.Weight.medium.rawValue {
            name = italic ? "Reader-MediumItalic" : "Reader-Medium"
        } else {
            name = italic ? "Reader-Italic" : "Reader-Regular"
        }
        return NSFont(name: name, size: size) ?? NSFont.systemFont(ofSize: size, weight: weight)
    }

    static func sans(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .default)
    }

    static func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    static func monoNS(_ size: CGFloat, weight: NSFont.Weight = .regular) -> NSFont {
        NSFont.monospacedSystemFont(ofSize: size, weight: weight)
    }

    /// Restrained monochrome-first syntax highlighting (Gwern style: weight + subtle tone, no neon rainbow).
    static func syntaxColor(for kind: SyntaxHighlighter.TokenKind) -> Color {
        switch kind {
        case .plain: primary
        case .keyword: primary
        case .string: secondary
        case .number: primary
        case .comment: faint
        case .symbol: secondary
        }
    }

    static func syntaxWeight(for kind: SyntaxHighlighter.TokenKind) -> Font.Weight {
        kind == .keyword ? .semibold : .regular
    }
}

enum AppTheme: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }
    var appearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

private struct TextScaleKey: EnvironmentKey {
    static let defaultValue: Double = 1.0
}

extension EnvironmentValues {
    var textScale: Double {
        get { self[TextScaleKey.self] }
        set { self[TextScaleKey.self] = newValue }
    }
}
