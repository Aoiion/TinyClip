import AppKit
import SwiftUI

/// 面板外观主题：跟随系统 / 浅色 / 深色，均基于 Apple 原生语义色与材质。
enum PanelTheme: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    var iconName: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .dark: return "moon"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    /// nil 表示由 AppKit 自动跟随 macOS 系统外观。
    var appearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}

final class ThemeSettings: ObservableObject {
    private static let storageKey = "TinyClip.theme"

    @Published var theme: PanelTheme {
        didSet {
            UserDefaults.standard.set(theme.rawValue, forKey: Self.storageKey)
        }
    }

    init() {
        if let raw = UserDefaults.standard.string(forKey: Self.storageKey),
           let saved = PanelTheme(rawValue: raw) {
            theme = saved
        } else {
            theme = .system
        }
    }

    /// 当前生效的配色方案，用于按浅/深色微调材质透明度。
    var resolvedColorScheme: ColorScheme {
        if let scheme = theme.colorScheme { return scheme }
        return NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? .dark
            : .light
    }
}
