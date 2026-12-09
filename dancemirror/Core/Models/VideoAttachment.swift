//
//  VideoAttachment.swift
//  DanceMirror
//
//  视频附件模型
//

import SwiftData
import Foundation

/// 视频附件 - 练习视频或老师视频
@Model
class VideoAttachment {
    // MARK: - 基本信息
    
    /// 唯一标识符
    @Attribute(.unique) var id: UUID
    
    /// 本地文件路径（沙盒内）
    /// 新数据存相对文件名；旧版本可能是沙盒绝对路径，读取时会自动映射到当前沙盒。
    var localURL: String
    
    /// 缩略图路径（可选）
    var thumbnailURL: String?
    
    /// 视频类型
    var videoType: VideoType
    
    /// 创建时间
    var createdAt: Date
    
    /// 视频时长（秒，预留）
    var duration: Double?

    /// 是否作为 AI 对比使用的练习视频
    var isAIComparisonTarget: Bool = false
    
    // MARK: - 关联关系
    
    /// 所属训练记录
    var trainingRecord: TrainingRecord?
    
    // MARK: - 视频类型枚举
    
    enum VideoType: String, Codable {
        case practice = "practice"   // 练习视频
        case teacher = "teacher"     // 老师视频
        
        var displayName: String {
            switch self {
            case .practice:
                return "练习视频"
            case .teacher:
                return "老师视频"
            }
        }
    }
    
    // MARK: - 初始化
    
    init(localURL: String, videoType: VideoType, thumbnailURL: String? = nil) {
        self.id = UUID()
        self.localURL = localURL
        self.videoType = videoType
        self.thumbnailURL = thumbnailURL
        self.createdAt = Date()
        self.isAIComparisonTarget = false
    }
    
    // MARK: - 计算属性
    
    /// 获取本地文件 URL
    var fileURL: URL {
        VideoService.shared.resolvedVideoURL(for: localURL)
    }
    
    /// 获取缩略图 URL（如果有）
    var thumbnailFileURL: URL? {
        guard let thumbnailURL = thumbnailURL else { return nil }
        return VideoService.shared.resolvedThumbnailURL(for: thumbnailURL)
    }
}
