//
//  TrainingRecord.swift
//  DanceMirror
//
//  训练记录模型（核心数据模型）
//

import SwiftData
import Foundation

/// 训练记录 - 用户每次上课或练习的记录
@Model
class TrainingRecord {
    // MARK: - 基本信息
    
    /// 唯一标识符
    @Attribute(.unique) var id: UUID
    
    /// 舞种
    var danceStyle: String
    
    /// 课时时长
    var classDuration: String
    
    /// 课时时长（分钟）
    var classDurationMinutes: Int? {
        switch classDuration {
        case "1h":
            return 60
        case "1.5h":
            return 90
        case "2h":
            return 120
        default:
            return nil
        }
    }
    
    /// 备注文字
    var note: String?

    /// 关键帧对比心得
    var keyFrameReflection: String?
    
    /// 创建时间
    var createdAt: Date
    
    /// 最后更新时间
    var updatedAt: Date
    
    // MARK: - 关联关系
    
    /// 关联的视频附件列表
    @Relationship(deleteRule: .cascade)
    var videos: [VideoAttachment] = []
    
    /// AI 分析结果（可选）
    @Relationship(deleteRule: .cascade)
    var aiAnalysisResult: AIAnalysisResult?
    
    // MARK: - 计算属性
    
    /// 是否有视频
    var hasVideos: Bool {
        !videos.isEmpty
    }
    
    /// 是否有 AI 分析结果
    var hasAIAnalysis: Bool {
        aiAnalysisResult != nil && aiAnalysisResult?.status == .completed
    }
    
    /// 练习视频数量
    var practiceVideoCount: Int {
        videos.filter { $0.videoType == .practice }.count
    }
    
    /// 老师视频数量
    var teacherVideoCount: Int {
        videos.filter { $0.videoType == .teacher }.count
    }

    /// 用于 AI 对比的练习视频。旧数据没有显式标记时回退到第一条练习视频。
    var aiComparisonPracticeVideo: VideoAttachment? {
        let practiceVideos = videos.filter { $0.videoType == .practice && !$0.localURL.isEmpty }
        return practiceVideos.first { $0.isAIComparisonTarget } ?? practiceVideos.first
    }
    
    /// 总视频时长（分钟，预留）
    var totalVideoDuration: Int {
        // 后续从视频元数据中获取
        0
    }
    
    // MARK: - 初始化
    
    init(danceStyle: String, classDuration: String, note: String? = nil) {
        self.id = UUID()
        self.danceStyle = danceStyle
        self.classDuration = classDuration
        self.note = note
        self.createdAt = Date()
        self.updatedAt = Date()
    }
    
    // MARK: - 方法
    
    /// 添加视频附件
    func addVideo(_ video: VideoAttachment) {
        if video.videoType == .practice {
            if video.isAIComparisonTarget {
                clearAIComparisonTargets(except: video)
            } else if aiComparisonPracticeVideo == nil {
                video.isAIComparisonTarget = true
            }
        }
        videos.append(video)
        video.trainingRecord = self
        updatedAt = Date()
    }
    
    /// 移除视频附件
    func removeVideo(_ video: VideoAttachment) {
        if let index = videos.firstIndex(where: { $0.id == video.id }) {
            let wasAIComparisonTarget = video.videoType == .practice && video.isAIComparisonTarget
            videos.remove(at: index)
            if wasAIComparisonTarget {
                ensureAIComparisonPracticeVideoSelection()
            }
            updatedAt = Date()
        }
    }

    /// 手动切换 AI 对比使用的练习视频。
    func setAIComparisonPracticeVideo(_ selectedVideo: VideoAttachment) {
        guard selectedVideo.videoType == .practice else { return }
        let changed = aiComparisonPracticeVideo?.id != selectedVideo.id
        for video in videos where video.videoType == .practice {
            video.isAIComparisonTarget = (video.id == selectedVideo.id)
        }
        if changed {
            aiAnalysisResult?.resetForReanalysis()
        }
        updatedAt = Date()
    }

    /// 确保只要存在练习视频，就有且只有一个 AI 对比目标。
    func ensureAIComparisonPracticeVideoSelection() {
        let practiceVideos = videos.filter { $0.videoType == .practice && !$0.localURL.isEmpty }
        guard !practiceVideos.isEmpty else { return }

        if let selected = practiceVideos.first(where: { $0.isAIComparisonTarget }) {
            for video in practiceVideos {
                video.isAIComparisonTarget = (video.id == selected.id)
            }
        } else {
            for (index, video) in practiceVideos.enumerated() {
                video.isAIComparisonTarget = index == 0
            }
        }
    }
    
    /// 设置 AI 分析结果
    func setAIAnalysisResult(_ result: AIAnalysisResult) {
        self.aiAnalysisResult = result
        result.trainingRecord = self
        updatedAt = Date()
    }

    private func clearAIComparisonTargets(except selectedVideo: VideoAttachment) {
        for video in videos where video.videoType == .practice {
            video.isAIComparisonTarget = (video.id == selectedVideo.id)
        }
    }
}
