//
//  ClassDuration.swift
//  DanceMirror
//
//  课时枚举定义
//

import Foundation

/// 课时时长选项
enum ClassDuration: String, CaseIterable, Codable, Identifiable {
    case oneHour = "1h"
    case oneAndHalfHour = "1.5h"
    case twoHour = "2h"
    case twoAndHalfHour = "2.5h"
    
    var id: String { self.rawValue }
    
    /// 获取课时显示文本
    var displayText: String {
        self.rawValue
    }
    
    /// 获取课时对应的分钟数
    var minutes: Int {
        switch self {
        case .oneHour:
            return 60
        case .oneAndHalfHour:
            return 90
        case .twoHour:
            return 120
        case .twoAndHalfHour:
            return 150
        }
    }
}
