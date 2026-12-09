//
//  RecordCardView.swift
//  DanceMirror
//
//  训练记录卡片视图
//

import SwiftUI
import SwiftData

struct RecordCardView: View {
    let record: TrainingRecord
    
    var body: some View {
        NavigationLink {
            RecordDetailView(record: record)
        } label: {
            RecordCardContent(record: record)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 卡片内容

private struct RecordCardContent: View {
    let record: TrainingRecord
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // 顶部：舞种标签和 AI 状态
            HStack(alignment: .center, spacing: 8) {
                // 舞种标签
                Text(record.danceStyle)
                    .font(.caption)
                    .fontWeight(.semibold)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(danceStyleColor.opacity(0.14))
                    .foregroundColor(danceStyleColor)
                    .clipShape(Capsule())
                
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
                
                Text(record.createdAt.relativeTimeDescription)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            // 课时信息
            Text("课时：\(record.classDuration)")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            // 备注（如果有）
            if let note = record.note, !note.isEmpty {
                Text(note)
                    .font(.body)
                    .foregroundColor(.textPrimary)
                    .lineLimit(2)
            }
            
            // 视频缩略图预览（最多显示 3 个）
            if !record.videos.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(Array(record.videos.prefix(3))) { video in
                            CardThumbnailView(video: video)
                        }
                        
                        if record.videos.count > 3 {
                            VStack {
                                Text("+\(record.videos.count - 3)")
                                    .font(.title2)
                                    .fontWeight(.bold)
                                Text("更多")
                                    .font(.caption)
                            }
                            .frame(width: 80, height: 60)
                            .background(Color.gray.opacity(0.2))
                            .cornerRadius(8)
                        }
                    }
                }
                .frame(height: 64)
            }
        }
        .padding()
        .background(Color.backgroundPrimary)
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.05), radius: 4, y: 2)
    }
    
    // MARK: - 舞种颜色
    
    private var danceStyleColor: Color {
        switch record.danceStyle {
        case "Jazz":
            return .danceStyleJazz
        case "HipHop":
            return .danceStyleHipHop
        case "Breaking":
            return .danceStyleBreaking
        case "Urban":
            return .danceStyleUrban
        case "Heels":
            return .themePrimary
        default:
            return .themePrimary
        }
    }
}

#Preview {
    RecordCardView(record: TrainingRecord(
        danceStyle: "Jazz",
        classDuration: "1.5h",
        note: "今天学习了新的编舞片段"
    ))
}

// MARK: - 视频缩略图视图

private struct CardThumbnailView: View {
    let video: VideoAttachment
    
    @State private var thumbnailImage: UIImage?
    
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // 缩略图或占位符
            if let thumbnail = thumbnailImage {
                Image(uiImage: thumbnail)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 80, height: 60)
                    .clipped()
                    .cornerRadius(8)
            } else {
                let badgeTint = video.videoType == .teacher ? Color("#B78A44") : Color.themePrimary
                RoundedRectangle(cornerRadius: 8)
                    .fill(badgeTint.opacity(0.12))
                    .frame(width: 80, height: 60)
                    .overlay(
                        Image(systemName: "play.fill")
                            .font(.system(size: 20))
                            .foregroundColor(badgeTint)
                    )
            }
            
            // 视频类型标记
            VideoTypeBadge(videoType: video.videoType)
                .padding(4)
        }
        .onAppear {
            loadThumbnail()
        }
    }
    
    private func loadThumbnail() {
        if let thumbnailPath = video.thumbnailFileURL?.path,
           let image = UIImage(contentsOfFile: thumbnailPath) {
            thumbnailImage = image
        }
    }
}

private struct VideoTypeBadge: View {
    let videoType: VideoAttachment.VideoType

    private var tint: Color {
        videoType == .teacher ? Color("#B78A44") : Color.themePrimary
    }

    var body: some View {
        Text(videoType == .teacher ? "老师" : "练习")
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(tint.opacity(0.88))
            .foregroundColor(.white)
            .cornerRadius(4)
    }
}
