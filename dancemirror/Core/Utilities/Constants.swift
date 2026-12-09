//
//  Constants.swift
//  DanceMirror
//
//  应用常量定义
//

import Foundation

struct AppConstants {
    // MARK: - App 信息
    
    static let appName = "DanceMirror"
    static let appVersion = "1.0.0"
    static let feedbackSurveyURL = URL(string: "https://github.com/ArielHe16/dancemirror-ios/issues")!
    
    // MARK: - 文件存储
    
    /// 视频存储目录
    static let videosDirectory = "Videos"
    
    /// 缩略图存储目录
    static let thumbnailsDirectory = "Thumbnails"
    
    /// AI 分析结果存储目录
    static let analysisDirectory = "Analysis"
    
    // MARK: - UserDefaults Keys
    
    /// 上次选择的舞种
    static let lastSelectedDanceStyle = "lastSelectedDanceStyle"
    
    /// iCloud 同步开关
    static let iCloudSyncEnabled = "iCloudSyncEnabled"
    
    /// 选中的报告模板
    static let selectedReportTemplate = "selectedReportTemplate"
    
    // MARK: - 默认舞种列表
    
    static let defaultDanceStyles = [
        "Jazz", "Heels", "HipHop", "Urban",
        "Breaking", "Popping", "Locking", "Waacking",
        "House", "Afro", "其他"
    ]
    
    // MARK: - 课时选项
    
    static let classDurations = ["1h", "1.5h", "2h", "2.5h"]
}
