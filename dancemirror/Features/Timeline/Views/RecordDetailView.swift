//
//  RecordDetailView.swift
//  DanceMirror
//
//  训练记录详情页
//

import SwiftUI
import SwiftData
import AVKit
import PhotosUI

struct RecordDetailView: View {
    let record: TrainingRecord
    @Environment(\.dismiss) var dismiss
    @Environment(\.modelContext) var modelContext

    @State private var selectedVideo: VideoAttachment?
    @State private var showDeleteAlert = false
    @State private var showEditSheet = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                RecordHeaderCard(record: record)
                AIAnalysisSummary(record: record)

                let hasNote = !(record.note?.isEmpty ?? true)
                let frameNotes: [(index: Int, timestamp: Double, note: String)] =
                    (record.aiAnalysisResult?.keyFrameDifferences ?? [])
                        .enumerated()
                        .compactMap { i, frame in
                            guard let n = frame.note, !n.isEmpty else { return nil }
                            return (index: i, timestamp: frame.timestamp, note: n)
                        }
                if hasNote || !frameNotes.isEmpty {
                    ReviewCard(note: record.note, frameNotes: frameNotes)
                }

                let teacherVideos = record.videos.filter { $0.videoType == .teacher }
                if !teacherVideos.isEmpty {
                    DetailVideoSection(
                        title: "老师示范视频",
                        icon: "person.2.fill",
                        videos: teacherVideos
                    ) { selectedVideo = $0 }
                }

                let practiceVideos = record.videos.filter { $0.videoType == .practice }
                if !practiceVideos.isEmpty {
                    DetailVideoSection(
                        title: "我的练习视频",
                        icon: "person.fill",
                        videos: practiceVideos
                    ) { selectedVideo = $0 }
                }

                Spacer(minLength: 40)
            }
            .padding()
        }
        .navigationTitle("训练详情")
        .navigationBarTitleDisplayMode(.inline)
        .background(Color.themeGroupedSurface.ignoresSafeArea())
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Button { showEditSheet = true } label: {
                        Label("编辑记录", systemImage: "pencil")
                    }
                    Divider()
                    Button(role: .destructive) { showDeleteAlert = true } label: {
                        Label("删除记录", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .alert("确认删除", isPresented: $showDeleteAlert) {
            Button("取消", role: .cancel) { }
            Button("删除", role: .destructive) {
                RecordService.shared.deleteRecord(context: modelContext, record: record)
                dismiss()
            }
        } message: {
            Text("删除后将无法恢复，包括所有关联的视频文件")
        }
        .sheet(isPresented: $showEditSheet) {
            EditRecordSheet(record: record, modelContext: modelContext)
        }
        // 全屏封面展示，确保视频填满整个屏幕（.sheet 会产生圆角卡片效果）
        .fullScreenCover(item: $selectedVideo) { video in
            VideoPlayerView(videoURL: video.fileURL, videoTitle: video.videoType.displayName)
        }
        .onAppear {
            purgeBrokenVideoAttachments()
            record.ensureAIComparisonPracticeVideoSelection()
            try? modelContext.save()
        }
    }

    private func purgeBrokenVideoAttachments() {
        let broken = record.videos.filter { $0.localURL.isEmpty }
        guard !broken.isEmpty else { return }
        for video in broken {
            record.removeVideo(video)
            modelContext.delete(video)
        }
        try? modelContext.save()
    }
}

// MARK: - 编辑记录 Sheet

private struct EditRecordSheet: View {
    let record: TrainingRecord
    let modelContext: ModelContext

    @Environment(\.dismiss) private var dismiss

    // 基本信息编辑状态
    @State private var danceStyle: String
    @State private var classDuration: String
    @State private var note: String
    @State private var recordDate: Date

    // 视频管理状态
    @State private var practiceVideoItems: [PhotosPickerItem] = []
    @State private var teacherVideoItem: PhotosPickerItem?
    @State private var isLoadingVideos = false
    @State private var videoToDelete: VideoAttachment?
    @State private var showDeleteVideoAlert = false

    let danceStyles = AppConstants.defaultDanceStyles
    let durations   = AppConstants.classDurations

    init(record: TrainingRecord, modelContext: ModelContext) {
        self.record       = record
        self.modelContext = modelContext
        _danceStyle    = State(initialValue: record.danceStyle)
        _classDuration = State(initialValue: record.classDuration)
        _note          = State(initialValue: record.note ?? "")
        _recordDate    = State(initialValue: record.createdAt)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                editContent
                    .padding()
            }
            .navigationTitle("编辑记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("保存") { saveChanges() }
                        .fontWeight(.semibold)
                        .disabled(danceStyle.isEmpty)
                }
            }
            .alert("删除视频", isPresented: $showDeleteVideoAlert) {
                Button("取消", role: .cancel) { videoToDelete = nil }
                Button("删除", role: .destructive) {
                    if let v = videoToDelete { deleteVideo(v) }
                }
            } message: {
                Text("视频文件将被永久删除，无法恢复")
            }
        }
        .onChange(of: practiceVideoItems) { _, items in
            guard !items.isEmpty else { return }
            addPracticeVideos(from: items)
        }
        .onChange(of: teacherVideoItem) { _, item in
            guard let item else { return }
            addTeacherVideo(from: item)
        }
    }

    private var editContent: some View {
        VStack(alignment: .leading, spacing: 28) {
            dateEditSection
            danceStyleEditSection
            durationEditSection
            noteEditSection

            editSection(title: "练习视频", icon: "person.fill") {
                practiceVideoManager
            }

            editSection(title: "老师示范视频", icon: "person.2.fill") {
                teacherVideoManager
            }
        }
    }

    private var dateEditSection: some View {
        editSection(title: "训练日期", icon: "calendar") {
            HStack {
                DatePicker(
                    "",
                    selection: $recordDate,
                    in: ...Date(),
                    displayedComponents: .date
                )
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "zh_CN"))
                Spacer()
            }
            .padding(.vertical, 2)
        }
    }

    private var danceStyleEditSection: some View {
        editSection(title: "舞种", icon: "music.note.list") {
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3),
                spacing: 10
            ) {
                ForEach(danceStyles, id: \.self) { style in
                    DanceStyleButton(
                        style: style,
                        color: colorForStyle(style),
                        isSelected: danceStyle == style
                    ) {
                        withAnimation(.easeInOut(duration: 0.15)) { danceStyle = style }
                    }
                }
            }
        }
    }

    private var durationEditSection: some View {
        editSection(title: "课时时长", icon: "timer") {
            HStack(spacing: 10) {
                ForEach(durations, id: \.self) { duration in
                    DurationButton(duration: duration, isSelected: classDuration == duration) {
                        withAnimation(.easeInOut(duration: 0.15)) { classDuration = duration }
                    }
                }
            }
        }
    }

    private var noteEditSection: some View {
        editSection(title: "复盘心得", icon: "square.and.pencil") {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 10).fill(Color.themeMutedSurface)
                if note.isEmpty {
                    Text("今天最大的收获？下次重点练什么？")
                        .foregroundColor(.secondary.opacity(0.6))
                        .font(.subheadline)
                        .padding(12)
                }
                TextEditor(text: $note)
                    .font(.subheadline)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 100)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 8)
                    .toolbar {
                        ToolbarItemGroup(placement: .keyboard) {
                            Spacer()
                            Button("完成") {
                                UIApplication.shared.sendAction(
                                    #selector(UIResponder.resignFirstResponder),
                                    to: nil, from: nil, for: nil
                                )
                            }
                            .fontWeight(.semibold)
                        }
                    }
            }
            .frame(minHeight: 100)
        }
    }

    // MARK: - 练习视频管理区

    private var practiceVideoManager: some View {
        VStack(spacing: 10) {
            let practiceVideos = record.videos.filter { $0.videoType == .practice }

            if !practiceVideos.isEmpty {
                ForEach(practiceVideos) { video in
                    editVideoRow(video: video, color: .themePrimary)
                }
            }

            if isLoadingVideos {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("正在保存视频…")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(12)
                .background(Color.themeMutedSurface)
                .cornerRadius(10)
            } else {
                PhotosPicker(
                    selection: $practiceVideoItems,
                    matching: .videos,
                    photoLibrary: .shared()
                ) {
                    Label("添加练习视频", systemImage: "plus.circle")
                        .font(.subheadline)
                        .foregroundColor(.themePrimary)
                        .frame(maxWidth: .infinity)
                        .padding(12)
                        .background(Color.themeSoftSurface.opacity(0.72))
                        .cornerRadius(10)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(Color.themeBorder.opacity(0.45),
                                              style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
                        )
                }
            }
        }
    }

    // MARK: - 老师视频管理区

    private var teacherVideoManager: some View {
        VStack(spacing: 10) {
            let teacherVideos = record.videos.filter { $0.videoType == .teacher && !$0.localURL.isEmpty }

            if !teacherVideos.isEmpty {
                ForEach(teacherVideos) { video in
                    editVideoRow(video: video, color: Color("#B78A44"))
                }
            } else {
                PhotosPicker(
                    selection: $teacherVideoItem,
                    matching: .videos,
                    photoLibrary: .shared()
                ) {
                    Label("添加老师示范视频", systemImage: "plus.circle")
                        .font(.subheadline)
                        .foregroundColor(.themePrimary)
                        .frame(maxWidth: .infinity)
                        .padding(12)
                        .background(Color.themeSoftSurface.opacity(0.72))
                        .cornerRadius(10)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(Color.themeBorder.opacity(0.45),
                                              style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
                        )
                }

                Text("添加老师示范视频后可开始 AI 对比分析")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    // MARK: - 单条视频行

    private func editVideoRow(video: VideoAttachment, color: Color) -> some View {
        HStack(spacing: 10) {
            // 缩略图
            Group {
                if let path = video.thumbnailFileURL?.path, let img = UIImage(contentsOfFile: path) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                } else {
                    color.opacity(0.15)
                        .overlay(
                            Image(systemName: "video.fill")
                                .foregroundColor(color.opacity(0.6))
                        )
                }
            }
            .frame(width: 56, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 3) {
                Text(video.videoType.displayName)
                    .font(.subheadline)
                    .fontWeight(.medium)
                if let size = VideoService.shared.getVideoFileSize(videoPath: video.localURL) {
                    Text(String(format: "%.1f MB", size))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            if video.videoType == .practice {
                Button {
                    record.setAIComparisonPracticeVideo(video)
                    try? modelContext.save()
                } label: {
                    Label("AI 对比", systemImage: video.isAIComparisonTarget ? "checkmark.circle.fill" : "circle")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(video.isAIComparisonTarget ? .themeAction : .secondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background((video.isAIComparisonTarget ? Color.themePrimary : Color.themeMutedSurface).opacity(0.12))
                        .clipShape(Capsule())
                }
                .disabled(video.isAIComparisonTarget)
            }

            Button {
                videoToDelete = video
                showDeleteVideoAlert = true
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 13))
                    .foregroundColor(.red.opacity(0.7))
                    .padding(8)
                    .background(Color.red.opacity(0.07))
                    .clipShape(Circle())
            }
        }
        .padding(10)
        .background(color.opacity(0.05))
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(color.opacity(0.15), lineWidth: 1)
        )
    }

    // MARK: - 保存基本信息

    private func saveChanges() {
        record.danceStyle    = danceStyle
        record.classDuration = classDuration
        record.note          = note.isEmpty ? nil : note
        record.updatedAt     = Date()
        // 更新训练日期（保留原始时分秒，仅替换年月日）
        let cal = Calendar.current
        let dc  = cal.dateComponents([.year, .month, .day], from: recordDate)
        let orig = cal.dateComponents([.hour, .minute, .second], from: record.createdAt)
        if let combined = cal.date(from: DateComponents(
            year: dc.year, month: dc.month, day: dc.day,
            hour: orig.hour, minute: orig.minute, second: orig.second
        )) {
            record.createdAt = combined
        }
        try? modelContext.save()
        dismiss()
    }

    // MARK: - 视频操作

    private func deleteVideo(_ video: VideoAttachment) {
        VideoService.shared.deleteVideo(video)
        record.removeVideo(video)
        modelContext.delete(video)
        try? modelContext.save()
        videoToDelete = nil
    }

    private func addPracticeVideos(from items: [PhotosPickerItem]) {
        isLoadingVideos = true
        Task {
            let attachments = await VideoService.shared.saveVideos(from: items)
            for att in attachments { record.addVideo(att) }
            try? modelContext.save()
            await MainActor.run {
                practiceVideoItems.removeAll()
                isLoadingVideos = false
            }
        }
    }

    private func addTeacherVideo(from item: PhotosPickerItem) {
        isLoadingVideos = true
        Task {
            if let path = await VideoService.shared.saveVideo(from: item) {
                let thumbnailPath = await VideoService.shared.generateThumbnail(for: path)
                let att = VideoAttachment(localURL: path, videoType: .teacher, thumbnailURL: thumbnailPath)
                record.addVideo(att)
                // 有老师视频时创建分析结果
                if record.aiAnalysisResult == nil {
                    let analysisResult = AIAnalysisResult(status: .pending)
                    record.setAIAnalysisResult(analysisResult)
                }
                try? modelContext.save()
            }
            await MainActor.run {
                teacherVideoItem = nil
                isLoadingVideos = false
            }
        }
    }

    // MARK: - Section 容器

    @ViewBuilder
    private func editSection<Content: View>(
        title: String, icon: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.themePrimary)
                Text(title).font(.headline)
            }
            content()
        }
    }

    // MARK: - 舞种图标/颜色

    private func colorForStyle(_ style: String) -> Color {
        switch style {
        case "Jazz":     return .danceStyleJazz
        case "HipHop":   return .danceStyleHipHop
        case "Breaking": return .danceStyleBreaking
        case "Urban":    return .danceStyleUrban
        case "Heels":    return Color("#E8A0BF")
        case "Popping":  return Color("#7EC8E3")
        case "Locking":  return Color("#FFD93D")
        case "Waacking": return Color("#C147E9")
        case "House":    return Color("#98D8AA")
        case "Afro":     return Color("#F4A261")
        default:         return .gray
        }
    }
}

// MARK: - 视频分组

private struct DetailInfoCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.backgroundPrimary)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.themeSubtleBorder, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.035), radius: 8, y: 3)
    }
}

private struct DetailVideoSection: View {
    let title: String
    let icon: String
    let videos: [VideoAttachment]
    let onVideoTap: (VideoAttachment) -> Void

    var body: some View {
        DetailInfoCard {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.themePrimary)
                Text(title)
                    .font(.headline)
                    .foregroundColor(.textPrimary)
                Spacer()
                Text("\(videos.count)")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.textSecondary)
            }

            LazyVGrid(
                columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ],
                spacing: 8
            ) {
                ForEach(videos) { video in
                    VideoThumbnailCard(video: video) {
                        onVideoTap(video)
                    }
                }
            }
        }
    }
}

// MARK: - 视频缩略图卡片

private struct VideoThumbnailCard: View {
    let video: VideoAttachment
    let onTap: () -> Void

    @State private var thumbnailImage: UIImage?
    @State private var duration: String = "--:--"

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 0) {
                GeometryReader { geometry in
                    ZStack {
                        if let thumbnail = thumbnailImage {
                            Image(uiImage: thumbnail)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: geometry.size.width, height: geometry.size.height)
                                .clipped()
                        } else {
                            let tint = videoTint
                            Rectangle()
                                .fill(tint.opacity(0.12))
                                .overlay(
                                    Image(systemName: "play.circle.fill")
                                        .font(.system(size: 30))
                                        .foregroundColor(tint)
                                )
                        }

                        if video.isAIComparisonTarget {
                            VStack {
                                HStack {
                                    Label("AI", systemImage: "sparkles")
                                        .font(.caption2.weight(.bold))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                        .background(Color.themePrimary.opacity(0.9))
                                        .clipShape(Capsule())
                                        .padding(4)
                                    Spacer()
                                }
                                Spacer()
                            }
                        }

                        VStack {
                            Spacer()
                            HStack {
                                Spacer()
                                Text(duration)
                                    .font(.caption2).fontWeight(.medium)
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 6).padding(.vertical, 2)
                                    .background(Color.black.opacity(0.7))
                                    .cornerRadius(4)
                                    .padding(4)
                            }
                        }
                    }
                }
                .aspectRatio(9/16, contentMode: .fit)
            }
            .cornerRadius(8)
        }
        .buttonStyle(.plain)
        .onAppear { loadThumbnail(); loadDuration() }
    }

    private var videoTint: Color {
        video.videoType == .teacher ? Color("#B78A44") : Color.themePrimary
    }

    private func loadThumbnail() {
        if let path = video.thumbnailFileURL?.path, let img = UIImage(contentsOfFile: path) {
            thumbnailImage = img
        }
    }

    private func loadDuration() {
        Task {
            let asset = AVURLAsset(url: video.fileURL)
            let secs = (try? await asset.load(.duration).seconds) ?? 0
            if secs.isFinite && secs > 0 {
                let m = Int(secs) / 60; let s = Int(secs) % 60
                await MainActor.run { duration = String(format: "%d:%02d", m, s) }
            }
        }
    }
}

// MARK: - 复盘心得卡片（每帧笔记汇总 + 整体感受）

private struct ReviewCard: View {
    let note: String?
    let frameNotes: [(index: Int, timestamp: Double, note: String)]

    private var hasNote: Bool { !(note?.isEmpty ?? true) }

    var body: some View {
        DetailInfoCard {
            HStack(spacing: 8) {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.themePrimary)
                Text("复盘心得")
                    .font(.headline)
                    .foregroundColor(.textPrimary)
                Spacer()
            }

            if !frameNotes.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Label("帧对比笔记", systemImage: "photo.on.rectangle")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.secondary)

                    ForEach(frameNotes, id: \.index) { item in
                        HStack(alignment: .top, spacing: 10) {
                            Text("第\(item.index + 1)帧")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.themePrimary)
                                .frame(width: 44, alignment: .leading)
                            Text(item.note)
                                .font(.subheadline)
                                .foregroundColor(.textPrimary)
                                .lineSpacing(3)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }

            if !frameNotes.isEmpty && hasNote {
                Divider()
            }

            if hasNote, let noteText = note {
                VStack(alignment: .leading, spacing: 6) {
                    Label("整体感受", systemImage: "text.bubble")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.secondary)
                    Text(noteText)
                        .font(.subheadline)
                        .foregroundColor(.textPrimary)
                        .lineSpacing(4)
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        RecordDetailView(record: TrainingRecord(
            danceStyle: "Jazz",
            classDuration: "1.5h",
            note: "今天学习了新的编舞片段，重点练习了身体wave"
        ))
    }
    .modelContainer(for: TrainingRecord.self, inMemory: true)
}
