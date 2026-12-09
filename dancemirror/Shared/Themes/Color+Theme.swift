//
//  Color+Theme.swift
//  DanceMirror
//
//  主题颜色定义
//

import SwiftUI
import UIKit

extension Color {
    // MARK: - 主色调
    static let themePrimary = Color("#6F4BD8")
    static let themeAction = adaptiveColor(light: "#5B42B6", dark: "#C8B8FF")
    static let themeSecondary = Color("#9E8BE6")
    static let themeAccent = Color("#C8B8F2")
    
    // MARK: - 背景色
    static let backgroundPrimary = adaptiveColor(light: "#FFFFFF", dark: "#111014")
    static let backgroundSecondary = adaptiveColor(light: "#FBFAFF", dark: "#17131F")
    static let themeBackground = adaptiveColor(light: "#FBFAFF", dark: "#17131F")
    static let themeSoftSurface = adaptiveColor(light: "#F7F3FC", dark: "#241E30")
    static let themeGroupedSurface = adaptiveColor(light: "#F5F1FB", dark: "#0B0A0E")
    static let themeMutedSurface = adaptiveColor(light: "#EFECF5", dark: "#302A3B")
    static let themeBorder = adaptiveColor(light: "#B7A4EA", dark: "#8C74D6")
    static let themeSubtleBorder = adaptiveColor(light: "#E7E1F2", dark: "#514660")
    
    // MARK: - 文字颜色
    static let textPrimary = adaptiveColor(light: "#211833", dark: "#F7F2FF")
    static let textSecondary = adaptiveColor(light: "#8B8299", dark: "#B7AFC5")
    
    // MARK: - 舞种标签颜色
    static let danceStyleJazz = Color("#6F4BD8")
    static let danceStyleHipHop = Color("#4ECDC4")
    static let danceStyleBreaking = Color("#FFE66D")
    static let danceStyleUrban = Color("#A8E6CF")

    private static func adaptiveColor(light: String, dark: String) -> Color {
        Color(UIColor(dynamicProvider: { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        }))
    }
}

// MARK: - 预设颜色值（用于 Assets Catalog）
extension Color {
    init(_ hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }
        
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

private extension UIColor {
    convenience init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r, g, b: UInt64
        switch hex.count {
        case 3:
            (r, g, b) = ((int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (r, g, b) = (int >> 16, int >> 8 & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (17, 16, 20)
        }

        self.init(
            red: CGFloat(r) / 255,
            green: CGFloat(g) / 255,
            blue: CGFloat(b) / 255,
            alpha: 1
        )
    }
}
