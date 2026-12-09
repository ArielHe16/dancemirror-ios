//
//  AIAnalysisResult.swift
//  DanceMirror
//
//  AI 分析结果模型
//

import SwiftData
import Foundation
import SwiftUI

// MARK: - 关键帧差异模型

struct KeyFrameDifference: Identifiable, Codable {
    let id: UUID
    let timestamp: Double
    let teacherFrameURL: String?
    let practiceFrameURL: String?
    let differences: [DifferencePoint]
    let suggestions: [String]
    var note: String?   // 每帧独立复盘笔记
}

struct DifferencePoint: Identifiable, Codable {
    var id: UUID = UUID()
    let joint: String
    let angle: Double
    let description: String
    let x: Double
    let y: Double
}

/// AI 分析结果 - 存储视频对比分析的数据
@Model
class AIAnalysisResult {
    // MARK: - 基本信息
    
    /// 唯一标识符
    @Attribute(.unique) var id: UUID
    
    /// 分析状态
    var status: AnalysisStatus
    
    /// 进度（0.0 - 1.0）
    var progress: Double = 0.0
    
    /// 相似度分数（0-100）
    var similarityScore: Int = 0
    
    /// 差异评分（0-100）
    var differenceScore: Int = 0
    
    /// 训练建议
    var suggestions: [String] = []
    
    /// 关键帧差异数据（JSON 字符串）
    var keyFrameDifferencesData: Data? = nil
    
    /// 骨骼叠加图路径
    var skeletonOverlayURL: String?
    
    /// 音频对齐偏移量（秒）- 用于视频对比同步
    var alignmentOffset: Double = 0.0

    /// 音频对齐置信度（0-1）
    var alignmentConfidence: Double = 0.0

    /// 分析完成时间
    var analyzedAt: Date?
    
    // MARK: - 计算属性
    
    /// 关键帧差异数据（自动编解码）
    var keyFrameDifferences: [KeyFrameDifference] {
        get {
            guard let data = keyFrameDifferencesData else { return [] }
            return (try? JSONDecoder().decode([KeyFrameDifference].self, from: data)) ?? []
        }
        set {
            keyFrameDifferencesData = try? JSONEncoder().encode(newValue)
        }
    }
    
    // MARK: - 关联关系
    
    /// 所属训练记录
    var trainingRecord: TrainingRecord?
    
    // MARK: - 分析状态枚举
    
    enum AnalysisStatus: String, Codable {
        case pending = "pending"       // 待分析
        case processing = "processing" // 分析中
        case completed = "completed"   // 已完成
        case failed = "failed"         // 失败
        
        var displayName: String {
            switch self {
            case .pending:
                return "待分析"
            case .processing:
                return "分析中"
            case .completed:
                return "已完成"
            case .failed:
                return "分析失败"
            }
        }
    }
    
    // MARK: - 初始化
    
    init(
        status: AnalysisStatus = .pending,
        similarityScore: Int = 0,
        differenceScore: Int = 0,
        suggestions: [String] = [],
        keyFrameDifferences: [KeyFrameDifference] = [],
        skeletonOverlayURL: String? = nil,
        alignmentOffset: Double = 0.0
    ) {
        self.id = UUID()
        self.status = status
        self.progress = 0.0
        self.similarityScore = similarityScore
        self.differenceScore = differenceScore
        self.suggestions = suggestions
        // 使用计算属性自动编码
        self.keyFrameDifferences = keyFrameDifferences
        self.skeletonOverlayURL = skeletonOverlayURL
        self.alignmentOffset = alignmentOffset
        self.alignmentConfidence = 0.0
    }
    
    // MARK: - 方法
    
    /// 标记分析完成
    func markCompleted(similarityScore: Int, differenceScore: Int, suggestions: [String], keyFrameDifferences: [KeyFrameDifference]) {
        self.status = .completed
        self.progress = 1.0
        self.similarityScore = similarityScore
        self.differenceScore = differenceScore
        self.suggestions = suggestions
        self.keyFrameDifferences = keyFrameDifferences
        self.analyzedAt = Date()
    }
    
    /// 标记分析失败
    func markFailed() {
        self.status = .failed
        self.analyzedAt = Date()
    }
    
    /// 开始分析
    func startProcessing() {
        self.status = .processing
    }

    /// 重置为待重新分析
    func resetForReanalysis() {
        status = .pending
        progress = 0.0
        similarityScore = 0
        differenceScore = 0
        suggestions = []
        keyFrameDifferences = []
        skeletonOverlayURL = nil
        alignmentOffset = 0.0
        alignmentConfidence = 0.0
        analyzedAt = nil
    }
}

// MARK: - AIAnalysisResult 扩展

extension AIAnalysisResult {
    /// 获取相似度等级
    var similarityLevel: String {
        switch similarityScore {
        case 90...100:
            return "优秀"
        case 80..<90:
            return "良好"
        case 70..<80:
            return "中等"
        case 60..<70:
            return "一般"
        default:
            return "需改进"
        }
    }
    
    /// 获取相似度颜色
    var similarityColor: Color {
        switch similarityScore {
        case 80...100:
            return .green
        case 60..<80:
            return .orange
        default:
            return .red
        }
    }
}
