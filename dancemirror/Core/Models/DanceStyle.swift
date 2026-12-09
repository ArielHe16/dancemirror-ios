//
//  DanceStyle.swift
//  DanceMirror
//
//  舞种枚举定义
//

import Foundation

/// 支持的舞种类型
enum DanceStyle: String, CaseIterable, Codable, Identifiable {
    case jazz = "Jazz"
    case heels = "Heels"
    case afro = "Afro"
    case breaking = "Breaking"
    case popping = "Popping"
    case locking = "Locking"
    case hipHop = "HipHop"
    case waacking = "Waacking"
    case house = "House"
    case urban = "Urban"
    case other = "其他"
    case custom = "自定义"
    
    var id: String { self.rawValue }
    
    /// 获取舞种显示名称
    var displayName: String {
        switch self {
        case .hipHop:
            return "Hip-Hop"
        case .other:
            return "其他"
        case .custom:
            return "自定义"
        default:
            return self.rawValue
        }
    }
    
    /// 常用舞种列表（默认显示）
    static var commonStyles: [DanceStyle] {
        [.jazz, .heels, .hipHop, .urban, .breaking, .popping, .locking, .other]
    }
    
    /// 所有舞种（包括自定义）
    static var allStyles: [DanceStyle] {
        allCases
    }
}
