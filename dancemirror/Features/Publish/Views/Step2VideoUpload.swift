//
//  Step2VideoUpload.swift
//  DanceMirror
//
//  步骤2：上传练习视频
//

import SwiftUI
import PhotosUI
import AVFoundation

struct Step2VideoUpload: View {
    @Binding var videoAttachments: [VideoAttachment]
    @State private var selectedItems: [PhotosPickerItem] = []
    @State private var isLoading = false

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            PublishSectionHeader(
                title: "上传练习视频",
                subtitle: "上传你本次练习时录制的视频，可多选",
                icon: "music.note"
            )

            // 视频选择器 / 加载状态
            if isLoading {
                PublishLoadingCard(title: "正在保存视频...")
            } else {
                PhotosPicker(
                    selection: $selectedItems,
                    matching: .videos,
                    photoLibrary: .shared()
                ) {
                    PublishUploadPickerLabel(title: videoAttachments.isEmpty ? "选择视频" : "继续添加视频")
                }
            }

            // 已选视频列表
            if !videoAttachments.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("已添加")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        Spacer()
                        Text("\(videoAttachments.count) 个视频")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    ForEach(videoAttachments) { video in
                        PracticeVideoRow(
                            video: video,
                            isAIComparisonTarget: video.isAIComparisonTarget,
                            onSelectForAIComparison: {
                                markAIComparisonTarget(video)
                            }
                        ) { deleted in
                            if let idx = videoAttachments.firstIndex(where: { $0.id == deleted.id }) {
                                videoAttachments.remove(at: idx)
                                ensureAIComparisonSelection()
                                VideoService.shared.deleteVideo(deleted)
                            }
                        }
                    }
                }
            } else if !isLoading {
                PublishSkipHint()
            }
        }
        .padding()
        .onChange(of: selectedItems) { _, newItems in
            Task {
                isLoading = true
                let newAttachments = await VideoService.shared.saveVideos(from: newItems)
                videoAttachments.append(contentsOf: newAttachments)
                ensureAIComparisonSelection()
                selectedItems.removeAll()
                isLoading = false
            }
        }
    }

    private func markAIComparisonTarget(_ selectedVideo: VideoAttachment) {
        for video in videoAttachments {
            video.isAIComparisonTarget = video.id == selectedVideo.id
        }
    }

    private func ensureAIComparisonSelection() {
        guard !videoAttachments.isEmpty else { return }
        if let selected = videoAttachments.first(where: { $0.isAIComparisonTarget }) {
            markAIComparisonTarget(selected)
        } else if let first = videoAttachments.first {
            markAIComparisonTarget(first)
        }
    }
}

// MARK: - 练习视频行

private struct PracticeVideoRow: View {
    let video: VideoAttachment
    let isAIComparisonTarget: Bool
    let onSelectForAIComparison: () -> Void
    let onDelete: (VideoAttachment) -> Void

    @State private var thumbnail: UIImage?
    @State private var duration: String = "--:--"

    var body: some View {
        HStack(spacing: 12) {
            // 缩略图
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.themeSoftSurface)
                    .frame(width: 64, height: 64)

                if let img = thumbnail {
                    Image(uiImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 64, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                } else {
                    Image(systemName: "video.fill")
                        .font(.title2)
                        .foregroundColor(.themePrimary.opacity(0.7))
                }

                // 时长角标
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Text(duration)
                            .font(.system(size: 9, weight: .medium))
                            .foregroundColor(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Color.black.opacity(0.65))
                            .cornerRadius(4)
                            .padding(4)
                    }
                }
                .frame(width: 64, height: 64)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("练习视频")
                    .font(.subheadline)
                    .fontWeight(.medium)

                HStack(spacing: 6) {
                    if let size = VideoService.shared.getVideoFileSize(videoPath: video.localURL) {
                        Label(String(format: "%.1f MB", size), systemImage: "doc.fill")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Text(video.createdAt.relativeTimeDescription)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            Button {
                onSelectForAIComparison()
            } label: {
                Label("AI 对比", systemImage: isAIComparisonTarget ? "checkmark.circle.fill" : "circle")
                    .labelStyle(.iconOnly)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(isAIComparisonTarget ? .themeAction : .secondary)
                    .padding(8)
                    .background((isAIComparisonTarget ? Color.themePrimary : Color.themeMutedSurface).opacity(0.12))
                    .clipShape(Circle())
            }
            .accessibilityLabel(isAIComparisonTarget ? "当前用于 AI 对比" : "设为 AI 对比视频")
            .disabled(isAIComparisonTarget)

            Button {
                onDelete(video)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 14))
                    .foregroundColor(.red.opacity(0.7))
                    .padding(8)
                    .background(Color.red.opacity(0.08))
                    .clipShape(Circle())
            }
        }
        .padding(12)
        .background(Color.themeSoftSurface.opacity(0.72))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.themeSubtleBorder, lineWidth: 1)
        )
        .onAppear {
            loadThumbnail()
            loadDuration()
        }
    }

    private func loadThumbnail() {
        if let path = video.thumbnailFileURL?.path, let img = UIImage(contentsOfFile: path) {
            thumbnail = img
            return
        }
        // No thumbnail saved — generate on the fly
        Task {
            let asset = AVURLAsset(url: video.fileURL)
            let gen = AVAssetImageGenerator(asset: asset)
            gen.appliesPreferredTrackTransform = true
            gen.maximumSize = CGSize(width: 128, height: 128)
            if let cgImg = try? await gen.image(at: .zero).image {
                await MainActor.run { thumbnail = UIImage(cgImage: cgImg) }
            }
        }
    }

    private func loadDuration() {
        Task {
            let asset = AVURLAsset(url: video.fileURL)
            let secs = (try? await asset.load(.duration).seconds) ?? 0
            if secs.isFinite && secs > 0 {
                let m = Int(secs) / 60
                let s = Int(secs) % 60
                await MainActor.run { duration = String(format: "%d:%02d", m, s) }
            }
        }
    }
}

#Preview {
    Step2VideoUpload(videoAttachments: .constant([]))
}
