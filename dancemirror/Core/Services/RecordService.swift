//
//  RecordService.swift
//  DanceMirror
//
//  记录管理服务
//

import Foundation
import SwiftData

/// 记录管理服务 - 处理训练记录的增删改查
class RecordService {
    
    static let shared = RecordService()
    
    // MARK: - 辅助方法
    
    private init() {}
    
    // MARK: - 查询
    
    /// 获取所有训练记录（按时间倒序）
    /// - Parameter context: 数据上下文
    /// - Returns: 训练记录列表
    func fetchAllRecords(context: ModelContext) -> [TrainingRecord] {
        let descriptor = FetchDescriptor<TrainingRecord>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        
        do {
            return try context.fetch(descriptor)
        } catch {
            print("获取训练记录失败: \(error)")
            return []
        }
    }
    
    /// 获取指定日期范围的训练记录
    /// - Parameters:
    ///   - context: 数据上下文
    ///   - startDate: 开始日期
    ///   - endDate: 结束日期
    /// - Returns: 训练记录列表
    func fetchRecords(
        context: ModelContext,
        startDate: Date,
        endDate: Date
    ) -> [TrainingRecord] {
        let predicate = #Predicate<TrainingRecord> { record in
            record.createdAt >= startDate && record.createdAt <= endDate
        }
        
        let descriptor = FetchDescriptor<TrainingRecord>(
            predicate: predicate,
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        
        do {
            return try context.fetch(descriptor)
        } catch {
            print("获取训练记录失败: \(error)")
            return []
        }
    }
    
    /// 获取本周的训练记录
    /// - Parameter context: 数据上下文
    /// - Returns: 训练记录列表
    func fetchThisWeekRecords(context: ModelContext) -> [TrainingRecord] {
        let calendar = Calendar.current
        let now = Date()
        
        guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start else {
            return []
        }
        
        return fetchRecords(context: context, startDate: weekStart, endDate: now)
    }
    
    /// 获取本月的训练记录
    /// - Parameter context: 数据上下文
    /// - Returns: 训练记录列表
    func fetchThisMonthRecords(context: ModelContext) -> [TrainingRecord] {
        let calendar = Calendar.current
        let now = Date()
        
        guard let monthStart = calendar.dateInterval(of: .month, for: now)?.start else {
            return []
        }
        
        return fetchRecords(context: context, startDate: monthStart, endDate: now)
    }
    
    // MARK: - 统计
    
    /// 获取训练统计数据
    /// - Parameter context: 数据上下文
    /// - Returns: 统计数据字典
    func getStatistics(context: ModelContext) -> [String: Any] {
        let allRecords = fetchAllRecords(context: context)
        
        let totalRecords = allRecords.count
        let totalVideos = allRecords.reduce(0) { $0 + $1.videos.count }
        let totalAIAnalyses = allRecords.filter { $0.hasAIAnalysis }.count
        
        // 计算总时长（简化版）
        let totalDuration = allRecords.reduce(0) { duration, record in
            let hours = extractHours(from: record.classDuration)
            return duration + hours
        }
        
        // 获取最常练的舞种
        let danceStyleCounts = Dictionary(grouping: allRecords, by: { $0.danceStyle })
            .mapValues { $0.count }
        let mostPopularStyle = danceStyleCounts.max { $0.value < $1.value }?.key ?? "无"
        
        // 计算连续打卡天数
        let consecutiveDays = calculateConsecutiveDays(records: allRecords)
        
        return [
            "totalRecords": totalRecords,
            "totalVideos": totalVideos,
            "totalAIAnalyses": totalAIAnalyses,
            "totalDuration": totalDuration,
            "mostPopularStyle": mostPopularStyle,
            "consecutiveDays": consecutiveDays
        ]
    }
    
    /// 获取指定时间范围的统计数据
    /// - Parameters:
    ///   - context: 数据上下文
    ///   - startDate: 开始日期
    ///   - endDate: 结束日期
    /// - Returns: 统计数据字典
    func getStatistics(
        context: ModelContext,
        startDate: Date,
        endDate: Date
    ) -> [String: Any] {
        let records = fetchRecords(context: context, startDate: startDate, endDate: endDate)
        
        let totalRecords = records.count
        let totalVideos = records.reduce(0) { $0 + $1.videos.count }
        let totalAIAnalyses = records.filter { $0.hasAIAnalysis }.count
        
        let totalDuration = records.reduce(0) { duration, record in
            let hours = extractHours(from: record.classDuration)
            return duration + hours
        }
        
        return [
            "totalRecords": totalRecords,
            "totalVideos": totalVideos,
            "totalAIAnalyses": totalAIAnalyses,
            "totalDuration": totalDuration
        ]
    }
    
    // MARK: - 舞种统计
    
    /// 获取舞种分布统计
    /// - Parameter context: 数据上下文
    /// - Returns: 舞种分布字典 [舞种名称: 次数]
    func getDanceStyleDistribution(context: ModelContext) -> [String: Int] {
        let allRecords = fetchAllRecords(context: context)
        
        return Dictionary(grouping: allRecords, by: { $0.danceStyle })
            .mapValues { $0.count }
            .sorted { $0.value > $1.value }
            .reduce(into: [:]) { $0[$1.key] = $1.value }
    }
    
    // MARK: - 工具方法
    
    /// 从课时字符串中提取小时数
    /// - Parameter classDuration: 课时字符串（如 "1.5h"）
    /// - Returns: 小时数
    private func extractHours(from classDuration: String) -> Int {
        let cleaned = classDuration.replacingOccurrences(of: "h", with: "")
        return Int(Double(cleaned) ?? 1.0)
    }
    
    /// 计算连续打卡天数
    /// - Parameter records: 训练记录列表
    /// - Returns: 连续天数
    private func calculateConsecutiveDays(records: [TrainingRecord]) -> Int {
        guard !records.isEmpty else { return 0 }
        
        let sortedDates = records.map { $0.createdAt }.sorted(by: >)
        
        var consecutiveDays = 1
        var currentDate = sortedDates[0]
        
        for i in 1..<sortedDates.count {
            let nextDate = sortedDates[i]
            
            let daysBetween = currentDate.daysBetween(to: nextDate)
            if daysBetween == -1 {
                consecutiveDays += 1
                currentDate = nextDate
            } else if daysBetween == 0 {
                // 同一天，跳过
                continue
            } else {
                // 中断
                break
            }
        }
        
        return consecutiveDays
    }
    
    // MARK: - 删除
    
    /// 删除训练记录
    /// - Parameters:
    ///   - context: 数据上下文
    ///   - record: 要删除的记录
    func deleteRecord(context: ModelContext, record: TrainingRecord) {
        // 删除关联的视频文件
        for video in record.videos {
            VideoService.shared.deleteVideo(video)
        }
        
        // 删除记录
        context.delete(record)
        
        do {
            try context.save()
        } catch {
            print("删除训练记录失败: \(error)")
        }
    }
    
    /// 批量删除训练记录
    /// - Parameters:
    ///   - context: 数据上下文
    ///   - records: 要删除的记录列表
    func deleteRecords(context: ModelContext, records: [TrainingRecord]) {
        for record in records {
            deleteRecord(context: context, record: record)
        }
    }
}
