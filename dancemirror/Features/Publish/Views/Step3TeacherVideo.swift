//
//  Step3TeacherVideo.swift
//  DanceMirror
//
//  步骤3：添加老师视频（用于AI对比）
//

import SwiftUI
import PhotosUI

struct Step3TeacherVideo: View {
    @Binding var teacherVideo: VideoAttachment?
    @State private var teacherVideoItem: PhotosPickerItem?
    @State private var isLoading = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            PublishSectionHeader(
                title: "添加老师视频",
                subtitle: "可选：上传老师的示范视频，系统将自动进行 AI 对比分析",
                icon: nil
            )
            
            // 加载指示器
            if isLoading {
                PublishLoadingCard(title: "正在保存视频...")
            }
            
            // 老师视频选择器
            if teacherVideo == nil && !isLoading {
                PhotosPicker(
                    selection: $teacherVideoItem,
                    matching: .videos,
                    photoLibrary: .shared()
                ) {
                    PublishUploadPickerLabel(title: "选择老师示范视频")
                }
            } else if let video = teacherVideo {
                // 已选择老师视频
                TeacherVideoCard(video: video) {
                    // 删除文件
                    VideoService.shared.deleteVideo(video)
                    teacherVideo = nil
                }
            }
            
            // AI 分析说明
            PublishInfoCard(title: "AI 对比分析", icon: "sparkles") {
                Text("系统将自动分析：")
                    .font(.caption)
                    .foregroundColor(.textSecondary)
                
                VStack(alignment: .leading, spacing: 4) {
                    AnalysisBulletPoint(text: "动作姿态差异")
                    AnalysisBulletPoint(text: "关键关节角度对比")
                    AnalysisBulletPoint(text: "节奏同步分析")
                    AnalysisBulletPoint(text: "个性化训练建议")
                }
                .padding(.leading, 20)
            }
            
            // 空状态提示
            if teacherVideo == nil && !isLoading {
                PublishSkipHint()
            }
        }
        .padding()
        .onChange(of: teacherVideoItem) { _, newItem in
            if let item = newItem {
                Task {
                    isLoading = true
                    
                    // 保存老师视频
                    if let path = await VideoService.shared.saveVideo(from: item) {
                        // 生成缩略图
                        let thumbnailPath = await VideoService.shared.generateThumbnail(for: path)

                        let attachment = VideoAttachment(
                            localURL: path,
                            videoType: .teacher,
                            thumbnailURL: thumbnailPath
                        )

                        teacherVideo = attachment
                    }
                    
                    isLoading = false
                    teacherVideoItem = nil
                }
            }
        }
    }
}

// MARK: - 老师视频卡片

struct TeacherVideoCard: View {
    let video: VideoAttachment
    let onDelete: () -> Void
    
    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                // 缩略图或占位图标
                if let thumbnailPath = video.thumbnailFileURL?.path,
                   let image = UIImage(contentsOfFile: thumbnailPath) {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 80, height: 80)
                        .cornerRadius(8)
                } else {
                    Image(systemName: "video.fill")
                        .font(.title)
                        .foregroundColor(.themePrimary)
                        .frame(width: 80, height: 80)
                        .background(Color.themeSoftSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("老师视频")
                        .font(.headline)
                        .foregroundColor(.textPrimary)
                    
                    Text(video.createdAt.relativeTimeDescription)
                        .font(.caption)
                        .foregroundColor(.textSecondary)
                    
                    if let size = VideoService.shared.getVideoFileSize(videoPath: video.localURL) {
                        Text(String(format: "%.1f MB", size))
                            .font(.caption)
                            .foregroundColor(.textSecondary)
                    }
                    
                    Label("将触发 AI 分析", systemImage: "sparkles")
                        .font(.caption)
                        .foregroundColor(.themePrimary)
                }
                
                Spacer()
                
                Button {
                    onDelete()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundColor(Color.textSecondary.opacity(0.8))
                }
            }
        }
        .padding()
        .background(Color.themeSoftSurface.opacity(0.72))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.themeSubtleBorder, lineWidth: 1)
        )
    }
}

// MARK: - 列表项组件

struct AnalysisBulletPoint: View {
    let text: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•")
                .font(.caption)
                .foregroundColor(.textSecondary)
            Text(text)
                .font(.caption)
                .foregroundColor(.textSecondary)
        }
    }
}

#Preview {
    Step3TeacherVideo(teacherVideo: .constant(nil))
}
