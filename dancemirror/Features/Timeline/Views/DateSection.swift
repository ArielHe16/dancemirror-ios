//
//  DateSection.swift
//  DanceMirror
//
//  日期分组组件
//

import SwiftUI
import SwiftData

struct DateSection: View {
    let date: String
    let records: [TrainingRecord]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 日期标题
            Text(date)
                .font(.headline)
                .foregroundColor(.textSecondary)
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(Color.themeGroupedSurface)
            
            // 记录列表
            VStack(spacing: 12) {
                ForEach(records) { record in
                    NavigationLink {
                        RecordDetailView(record: record)
                    } label: {
                        RecordCardView(record: record)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 12)
            .background(Color.themeGroupedSurface)
        }
    }
}


// MARK: - 头部信息卡片

struct RecordHeaderCard: View {
    let record: TrainingRecord
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(record.danceStyle)
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(danceStyleColor)
                    
                    Text("课时: \(record.classDuration)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                // AI 分析标记
                if record.hasAIAnalysis {
                    Label("AI", systemImage: "sparkles")
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.themeSoftSurface)
                        .foregroundColor(.themeAction)
                        .clipShape(Capsule())
                }
            }
            
            Divider()
            
            HStack {
                Label(record.createdAt.fullDateTimeString, systemImage: "clock")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Label("\(record.videos.count) 个视频", systemImage: "video")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(Color.backgroundPrimary)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.themeSubtleBorder, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.035), radius: 8, y: 3)
    }
    
    private var danceStyleColor: Color {
        switch record.danceStyle {
        case "Jazz": return .danceStyleJazz
        case "HipHop": return .danceStyleHipHop
        case "Breaking": return .danceStyleBreaking
        case "Urban": return .danceStyleUrban
        case "Heels": return .themePrimary
        default: return .themePrimary
        }
    }
}


// MARK: - AI 分析卡片

struct AIAnalysisCard: View {
    let analysis: AIAnalysisResult
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("AI 分析结果", systemImage: "sparkles")
                .font(.headline)
                .foregroundColor(.themePrimary)
            
            // 分析状态
            HStack {
                Text("状态:")
                    .foregroundColor(.secondary)
                Text(analysis.status.displayName)
                    .fontWeight(.medium)
            }
            .font(.subheadline)
            
            // 分析完成时间
            if let analyzedAt = analysis.analyzedAt {
                HStack {
                    Text("完成时间:")
                        .foregroundColor(.secondary)
                    Text(analyzedAt.fullDateTimeString)
                }
                .font(.subheadline)
            }
            
            // 差异评分
            HStack {
                Text("匹配度:")
                    .foregroundColor(.secondary)
                Text("\(analysis.similarityScore)%")
                    .fontWeight(.bold)
                    .foregroundColor(analysis.similarityScore > 70 ? .green : analysis.similarityScore > 50 ? .orange : .red)
            }
            .font(.subheadline)
            
            // 训练建议
            if !analysis.suggestions.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("训练建议:")
                        .fontWeight(.medium)
                    ForEach(analysis.suggestions.prefix(3), id: \.self) { suggestion in
                        Text("• \(suggestion)")
                            .foregroundColor(.secondary)
                    }
                }
                .font(.subheadline)
            }
        }
        .padding()
        .background(Color.themeSoftSurface.opacity(0.72))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.themeSubtleBorder, lineWidth: 1)
        )
    }
}

#Preview {
    RecordDetailView(record: TrainingRecord(
        danceStyle: "Jazz",
        classDuration: "1.5h",
        note: "今天学习了新的编舞片段"
    ))
}
