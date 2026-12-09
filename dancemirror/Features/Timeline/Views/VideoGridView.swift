//
//  VideoGridView.swift
//  DanceMirror
//
//  视频网格视图（视频号模式）
//

import SwiftUI
import SwiftData

enum VideoFilter: String, CaseIterable {
    case all = "全部"
    case practice = "我的练习"
    case teacher = "老师视频"
}

struct VideoGridView: View {
    @Query(sort: \TrainingRecord.createdAt, order: .reverse) var records: [TrainingRecord]
    @State private var selectedFilter: VideoFilter = .all
    @State private var selectedVideo: VideoPlayerSelection?
    
    private var allVideos: [VideoGridItem] {
        records.flatMap { record in
            record.videos.map { video in
                VideoGridItem(
                    id: video.id,
                    danceDate: record.createdAt,
                    videoCreatedAt: video.createdAt,
                    videoURL: video.fileURL,
                    thumbnailURL: video.thumbnailFileURL,
                    videoType: video.videoType
                )
            }
        }
        .sorted {
            if $0.danceDate != $1.danceDate {
                return $0.danceDate > $1.danceDate
            }

            return $0.videoCreatedAt > $1.videoCreatedAt
        }
    }
    
    private var filteredVideos: [VideoGridItem] {
        switch selectedFilter {
        case .all:
            return allVideos
        case .practice:
            return allVideos.filter { $0.videoType == .practice }
        case .teacher:
            return allVideos.filter { $0.videoType == .teacher }
        }
    }
    
    private let columns = [
        GridItem(.flexible(), spacing: 2),
        GridItem(.flexible(), spacing: 2),
        GridItem(.flexible(), spacing: 2)
    ]
    
    var body: some View {
        VStack(spacing: 0) {
            // 筛选器
            Picker("筛选", selection: $selectedFilter) {
                ForEach(VideoFilter.allCases, id: \.self) { filter in
                    Text(filter.rawValue).tag(filter)
                }
            }
            .pickerStyle(.segmented)
            .padding()
            
            if filteredVideos.isEmpty {
                EmptyVideoGridView(filter: selectedFilter)
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 2) {
                        ForEach(Array(filteredVideos.enumerated()), id: \.element.id) { index, item in
                            VideoGridCell(item: item) {
                                print("GRID TAP index=\(index) videoID=\(item.id.uuidString) file=\(item.videoURL.lastPathComponent)")
                                selectedVideo = VideoPlayerSelection(item: item)
                            }
                            .id(item.id)
                        }
                    }
                }
            }
        }
        .background(Color.backgroundPrimary)
        .fullScreenCover(item: $selectedVideo) { selection in
            VideoPlayerView(
                videoURL: selection.videoURL,
                videoTitle: selection.videoType.displayName
            )
            .id(selection.id)
        }
    }
}

private struct VideoGridItem: Identifiable {
    let id: UUID
    let danceDate: Date
    let videoCreatedAt: Date
    let videoURL: URL
    let thumbnailURL: URL?
    let videoType: VideoAttachment.VideoType
}

private struct VideoPlayerSelection: Identifiable {
    let id = UUID()
    let videoID: UUID
    let videoURL: URL
    let videoType: VideoAttachment.VideoType

    init(item: VideoGridItem) {
        self.videoID = item.id
        self.videoURL = item.videoURL
        self.videoType = item.videoType
    }
}

// MARK: - 视频网格单元格

private struct VideoGridCell: View {
    let item: VideoGridItem
    let onTap: () -> Void
    
    @State private var thumbnailImage: UIImage?
    
    var body: some View {
        Rectangle()
            .fill(item.videoType == .teacher ? Color.orange.opacity(0.2) : Color.purple.opacity(0.2))
            .overlay {
                if let thumbnail = thumbnailImage {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 30))
                        .foregroundColor(item.videoType == .teacher ? .orange : .purple)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if item.videoType == .teacher {
                    Label("老师", systemImage: "person.fill")
                        .font(.caption2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.orange.opacity(0.9))
                        .foregroundColor(.white)
                        .cornerRadius(4)
                        .padding(6)
                }
            }
            .aspectRatio(9.0 / 16.0, contentMode: .fit)
            .clipped()
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
        .onAppear {
            loadThumbnail()
        }
        .onChange(of: item.id) { _, _ in
            loadThumbnail()
        }
    }
    
    private func loadThumbnail() {
        thumbnailImage = nil
        if let thumbnailPath = item.thumbnailURL?.path,
           let image = UIImage(contentsOfFile: thumbnailPath) {
            thumbnailImage = image
        }
    }
}

// MARK: - 空状态

private struct EmptyVideoGridView: View {
    let filter: VideoFilter
    
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: emptyIcon)
                .font(.system(size: 60))
                .foregroundColor(.secondary)
            
            Text(emptyTitle)
                .font(.title3)
                .fontWeight(.semibold)
            
            Text(emptyMessage)
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
    
    private var emptyIcon: String {
        switch filter {
        case .all:
            return "video.slash"
        case .practice:
            return "person.slash"
        case .teacher:
            return "person.2.slash"
        }
    }
    
    private var emptyTitle: String {
        switch filter {
        case .all:
            return "还没有视频"
        case .practice:
            return "还没有练习视频"
        case .teacher:
            return "还没有老师视频"
        }
    }
    
    private var emptyMessage: String {
        switch filter {
        case .all:
            return "点击下方 + 按钮开始记录你的舞蹈练习吧"
        case .practice:
            return "上传练习视频后，这里会显示你的所有练习"
        case .teacher:
            return "上传老师示范视频后，可以进行 AI 对比分析"
        }
    }
}

#Preview {
    VideoGridView()
        .modelContainer(for: TrainingRecord.self, inMemory: true)
}
