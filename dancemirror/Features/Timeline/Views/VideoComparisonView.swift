//
//  VideoComparisonView.swift
//  DanceMirror
//
//  视频同步对比视图（左右分屏同步播放）
//

import SwiftUI
import AVKit
import Combine
import SwiftData

/// 视频同步对比视图
struct VideoComparisonView: View {
    let teacherVideoURL: URL
    let practiceVideoURL: URL
    let teacherCapturePath: String
    let practiceCapturePath: String
    var pauseTrigger: Bool = false   // 外部设为 true 即暂停播放
    var onCaptureKeyFrame: ((String, String, Double, Double) async throws -> Void)? = nil

    @StateObject private var viewModel: VideoComparisonViewModel
    @State private var captureMessage: String?
    @State private var captureMessageID: UUID?
    @State private var isCapturingKeyFrame = false

    init(teacherVideoURL: URL, practiceVideoURL: URL,
         teacherCapturePath: String,
         practiceCapturePath: String,
         alignmentOffset: Double = 0,
         pauseTrigger: Bool = false,
         onCaptureKeyFrame: ((String, String, Double, Double) async throws -> Void)? = nil) {
        self.teacherVideoURL = teacherVideoURL
        self.practiceVideoURL = practiceVideoURL
        self.teacherCapturePath = teacherCapturePath
        self.practiceCapturePath = practiceCapturePath
        self.pauseTrigger = pauseTrigger
        self.onCaptureKeyFrame = onCaptureKeyFrame
        _viewModel = StateObject(wrappedValue: VideoComparisonViewModel(
            teacherVideoURL: teacherVideoURL,
            practiceVideoURL: practiceVideoURL,
            alignmentOffset: alignmentOffset
        ))
    }

    var body: some View {
        VStack(spacing: 0) {
            // 左右分屏视频
            HStack(spacing: 2) {
                videoPane(
                    player: viewModel.teacherPlayer,
                    label: "老师示范",
                    labelColor: .orange
                )

                videoPane(
                    player: viewModel.practicePlayer,
                    label: "我的练习",
                    labelColor: .purple,
                    muteToggle: { viewModel.toggleMutePractice() },
                    isMuted: viewModel.isPracticeMuted
                )
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)

            controlsView
        }
        .overlay(alignment: .bottom) {
            if let captureMessage {
                Text(captureMessage)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.black.opacity(0.72))
                    .cornerRadius(8)
                    .padding(.bottom, 86)
                    .transition(.opacity)
            }
        }
        .onAppear { viewModel.startSyncMonitoring() }
        .onDisappear { viewModel.stopSyncMonitoring() }
        .onChange(of: pauseTrigger) { _, shouldPause in
            if shouldPause { viewModel.pause() }
        }
    }

    // MARK: - 视频面板

    private func videoPane(
        player: AVPlayer,
        label: String,
        labelColor: Color,
        muteToggle: (() -> Void)? = nil,
        isMuted: Bool = false
    ) -> some View {
        VStack(spacing: 6) {
            VideoPlayer(player: player)
                .aspectRatio(9/16, contentMode: .fit)
                .background(Color.black)
                .cornerRadius(10)
                .clipped()

            HStack(spacing: 4) {
                Circle()
                    .fill(labelColor)
                    .frame(width: 7, height: 7)
                Text(label)
                    .font(.caption)
                    .fontWeight(.medium)
                Spacer()
                if let muteToggle {
                    Button(action: muteToggle) {
                        Image(systemName: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .font(.caption)
                            .foregroundColor(isMuted ? .secondary : labelColor)
                    }
                }
            }
            .padding(.horizontal, 4)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - 控制区域

    private var controlsView: some View {
        VStack(spacing: 10) {
            // 进度条 + 时间
            HStack(spacing: 8) {
                Text(formatTime(viewModel.currentTime))
                    .font(.caption.monospacedDigit())
                    .foregroundColor(.secondary)
                    .frame(width: 40, alignment: .leading)

                Slider(
                    value: $viewModel.currentTime,
                    in: 0...max(viewModel.duration, 1)
                ) { isDragging in
                    viewModel.isScrubbing = isDragging
                    if !isDragging {
                        viewModel.seekTeacherAndPractice(to: viewModel.currentTime)
                    }
                }
                .accentColor(.themePrimary)

                Text(formatTime(viewModel.duration))
                    .font(.caption.monospacedDigit())
                    .foregroundColor(.secondary)
                    .frame(width: 40, alignment: .trailing)
            }

            // 播放控制行
            HStack(spacing: 10) {
                Menu {
                    ForEach([0.25, 0.5, 0.75, 1.0], id: \.self) { speed in
                        Button { viewModel.setSpeed(speed) } label: {
                            if viewModel.playbackSpeed == speed {
                                Label(speedLabel(speed), systemImage: "checkmark")
                            } else {
                                Text(speedLabel(speed))
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "gauge")
                        Text(speedLabel(viewModel.playbackSpeed))
                    }
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color(.systemGray6))
                    .cornerRadius(8)
                }
                .fixedSize()

                Spacer()

                // 后退 5 秒
                Button { viewModel.seekBackward() } label: {
                    Image(systemName: "gobackward.5")
                        .font(.title3)
                        .foregroundColor(.primary)
                }
                .frame(width: 44, height: 44)

                // 播放 / 暂停
                Button { viewModel.togglePlayPause() } label: {
                    Image(systemName: viewModel.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 46))
                        .foregroundColor(.themePrimary)
                }

                // 前进 5 秒
                Button { viewModel.seekForward() } label: {
                    Image(systemName: "goforward.5")
                        .font(.title3)
                        .foregroundColor(.primary)
                }
                .frame(width: 44, height: 44)

                Spacer()

                Button {
                    captureKeyFrame()
                } label: {
                    Image(systemName: "camera.viewfinder")
                        .font(.title3)
                        .foregroundColor(captureButtonColor)
                }
                .frame(width: 44, height: 44)
                .accessibilityLabel("截取关键帧")
                .disabled(onCaptureKeyFrame == nil || isCapturingKeyFrame)
            }

            HStack {
                Spacer()
                syncStatusView
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
    }

    private var syncStatusView: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(viewModel.isSynced ? Color.green : Color.orange)
                .frame(width: 6, height: 6)
            Text(viewModel.isSynced ? "已同步" : "同步中")
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color(.systemGray6))
        .cornerRadius(8)
    }

    private var captureButtonColor: Color {
        guard onCaptureKeyFrame != nil else { return .secondary }
        return isCapturingKeyFrame ? .secondary : .primary
    }

    // MARK: - 工具方法

    private func captureKeyFrame() {
        guard let onCaptureKeyFrame, !isCapturingKeyFrame else { return }

        let times = viewModel.currentCaptureTimes()
        isCapturingKeyFrame = true
        captureMessage = nil
        captureMessageID = nil

        Task {
            let messageID = UUID()
            print("[KeyFrameCapture] UI sending teacher='\(teacherCapturePath)' practice='\(practiceCapturePath)'")
            do {
                try await onCaptureKeyFrame(
                    teacherCapturePath,
                    practiceCapturePath,
                    times.teacherTime,
                    times.practiceTime
                )
                await MainActor.run {
                    captureMessageID = messageID
                    captureMessage = "已加入关键帧对比"
                    isCapturingKeyFrame = false
                }
            } catch {
                print("[KeyFrameCapture] ui failed error=\(error)")
                let message = (error as? LocalizedError)?.errorDescription ?? "截取失败，请稍后再试"
                await MainActor.run {
                    captureMessageID = messageID
                    captureMessage = message
                    isCapturingKeyFrame = false
                }
            }

            try? await Task.sleep(nanoseconds: 1_600_000_000)
            await MainActor.run {
                if captureMessageID == messageID {
                    captureMessage = nil
                    captureMessageID = nil
                }
            }
        }
    }

    private func formatTime(_ seconds: Double) -> String {
        guard seconds.isFinite && seconds >= 0 else { return "0:00" }
        let s = Int(seconds)
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    private func speedLabel(_ speed: Double) -> String {
        switch speed {
        case 1.0: return "1x"
        case 0.5: return "0.5x"
        case 0.25: return "0.25x"
        case 0.75: return "0.75x"
        default: return String(format: "%.2gx", speed)
        }
    }
}

// MARK: - ViewModel

class VideoComparisonViewModel: ObservableObject {
    @Published var isPlaying = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 1
    @Published var isPracticeMuted = true
    @Published var playbackSpeed: Double = 1.0
    @Published var isSynced: Bool = true

    /// 拖动进度条时为 true，阻止计时器覆盖 currentTime
    var isScrubbing = false

    let teacherPlayer = AVPlayer()
    let practicePlayer = AVPlayer()
    let alignmentOffset: Double

    private var timeObserver: Any?
    private var rateObserver: NSKeyValueObservation?

    init(teacherVideoURL: URL, practiceVideoURL: URL, alignmentOffset: Double = 0) {
        self.alignmentOffset = alignmentOffset
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [])
        try? AVAudioSession.sharedInstance().setActive(true)
        teacherPlayer.replaceCurrentItem(with: AVPlayerItem(url: teacherVideoURL))
        practicePlayer.replaceCurrentItem(with: AVPlayerItem(url: practiceVideoURL))
        teacherPlayer.isMuted = false
        teacherPlayer.volume = 1.0
        // 默认静音练习视频，避免与老师视频音频重叠；老师视频负责出声
        practicePlayer.isMuted = true
        practicePlayer.volume = 1.0
    }

    deinit { stopSyncMonitoring() }

    func startSyncMonitoring() {
        stopSyncMonitoring()

        let interval = CMTime(seconds: 0.2, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        timeObserver = teacherPlayer.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            guard let self, !self.isScrubbing else { return }

            let t = time.seconds
            guard t.isFinite else { return }
            self.currentTime = t

            // 更新总时长
            if let item = self.teacherPlayer.currentItem {
                let d = item.duration
                if d.isValid && !d.isIndefinite && d.seconds > 0 {
                    self.duration = d.seconds
                }
            }

            // 漂移修正：仅在播放中且漂移 > 0.5s 时才 seek（避免频繁 seek 导致卡顿）
            guard self.isPlaying else { return }
            let rawExpected = t + self.alignmentOffset
            // 使用 clamp 后的值计算漂移，避免负期望值导致永久 seek-back
            let clampedExpected = max(0.0, rawExpected)
            let actual = self.practicePlayer.currentTime().seconds
            let drift = abs(clampedExpected - actual)
            self.isSynced = drift < 0.3
            if drift > 0.5 {
                let target = CMTime(seconds: clampedExpected, preferredTimescale: 600)
                self.practicePlayer.seek(
                    to: target,
                    toleranceBefore: CMTime(seconds: 0.2, preferredTimescale: 600),
                    toleranceAfter: CMTime(seconds: 0.2, preferredTimescale: 600)
                )
            }
        }

        rateObserver = teacherPlayer.observe(\.rate, options: [.new]) { [weak self] _, change in
            DispatchQueue.main.async {
                self?.isPlaying = (change.newValue ?? 0) > 0
            }
        }
    }

    func stopSyncMonitoring() {
        if let obs = timeObserver {
            teacherPlayer.removeTimeObserver(obs)
            timeObserver = nil
        }
        rateObserver?.invalidate()
        rateObserver = nil
    }

    func togglePlayPause() {
        if isPlaying {
            teacherPlayer.pause()
            practicePlayer.pause()
        } else {
            let teacherNow = teacherPlayer.currentTime().seconds
            let rawPractice = teacherNow + alignmentOffset

            if rawPractice < 0 {
                // offset < 0：practice 比 teacher 早，teacher 需要先进到 |offset| 处才开始对齐
                // 当 teacher 从 0 播放时跳到 -offset 处（practice 从 0 开始）
                let teacherStart = CMTime(seconds: -alignmentOffset, preferredTimescale: 600)
                let practiceStart = CMTime.zero
                practicePlayer.seek(
                    to: practiceStart,
                    toleranceBefore: .zero, toleranceAfter: .zero
                ) { [weak self] _ in
                    guard let self else { return }
                    self.teacherPlayer.seek(
                        to: teacherStart,
                        toleranceBefore: .zero, toleranceAfter: .zero
                    ) { _ in
                        self.teacherPlayer.rate = Float(self.playbackSpeed)
                        self.practicePlayer.rate = Float(self.playbackSpeed)
                    }
                }
            } else {
                // offset >= 0：practice 比 teacher 晚，seek practice 到 teacher + offset
                let cmTime = CMTime(seconds: rawPractice, preferredTimescale: 600)
                practicePlayer.seek(
                    to: cmTime,
                    toleranceBefore: CMTime(seconds: 0.1, preferredTimescale: 600),
                    toleranceAfter: CMTime(seconds: 0.1, preferredTimescale: 600)
                ) { [weak self] _ in
                    guard let self else { return }
                    self.teacherPlayer.rate = Float(self.playbackSpeed)
                    self.practicePlayer.rate = Float(self.playbackSpeed)
                }
            }
        }
    }

    func seekTeacherAndPractice(to time: Double) {
        let teacherCM = CMTime(seconds: time, preferredTimescale: 600)
        let practiceCM = CMTime(seconds: max(0, time + alignmentOffset), preferredTimescale: 600)
        teacherPlayer.seek(to: teacherCM, toleranceBefore: .zero, toleranceAfter: .zero)
        practicePlayer.seek(to: practiceCM, toleranceBefore: .zero, toleranceAfter: .zero)
    }

    func currentCaptureTimes() -> (teacherTime: Double, practiceTime: Double) {
        let rawTeacher = teacherPlayer.currentTime().seconds
        let teacherTime = rawTeacher.isFinite ? max(0, rawTeacher) : 0
        return (teacherTime, max(0, teacherTime + alignmentOffset))
    }

    func seekForward() {
        let t = min(currentTime + 5, duration)
        currentTime = t
        seekTeacherAndPractice(to: t)
    }

    func seekBackward() {
        let t = max(currentTime - 5, 0)
        currentTime = t
        seekTeacherAndPractice(to: t)
    }

    func toggleMutePractice() {
        isPracticeMuted.toggle()
        practicePlayer.isMuted = isPracticeMuted
    }

    func setSpeed(_ speed: Double) {
        playbackSpeed = speed
        if isPlaying {
            teacherPlayer.rate = Float(speed)
            practicePlayer.rate = Float(speed)
        }
    }

    func pause() {
        teacherPlayer.pause()
        practicePlayer.pause()
    }
}

// MARK: - 预览视图（在 AIAnalysisSummary 中使用）

struct VideoComparisonPreview: View {
    let record: TrainingRecord
    let detectedOffset: Double
    let rawDetectedOffset: Double
    let confidence: Double
    let onRestartAlignment: (() -> Void)?

    @Environment(\.modelContext) private var modelContext
    @State private var currentOffset: Double
    @State private var showFullScreen = false
    @State private var pauseTrigger   = false   // 进入全屏前触发暂停
    @State private var isModified     = false   // 是否手动调整过
    @State private var isRegeneratingKeyFrames = false
    @State private var isAdjustmentExpanded = false

    init(
        record: TrainingRecord,
        alignmentOffset: Double? = nil,
        confidence: Double = 0,
        onRestartAlignment: (() -> Void)? = nil
    ) {
        let rawOffset = alignmentOffset ?? 0
        let trustedOffset = VideoAlignmentPolicy.trustedOffset(rawOffset)
        self.record         = record
        self.detectedOffset = trustedOffset
        self.rawDetectedOffset = rawOffset
        self.confidence     = confidence
        self.onRestartAlignment = onRestartAlignment
        _currentOffset      = State(initialValue: trustedOffset)
    }

    var body: some View {
        let teachers = record.videos.filter { $0.videoType == .teacher && !$0.localURL.isEmpty }
        let practiceVideo = record.aiComparisonPracticeVideo

        if let t = teachers.first, let p = practiceVideo {
            let teacherURL  = t.fileURL
            let practiceURL = p.fileURL
            let teacherCapturePath = capturePath(for: t, resolvedURL: teacherURL)
            let practiceCapturePath = capturePath(for: p, resolvedURL: practiceURL)

            VStack(spacing: 0) {
                VideoComparisonView(
                    teacherVideoURL: teacherURL,
                    practiceVideoURL: practiceURL,
                    teacherCapturePath: teacherCapturePath,
                    practiceCapturePath: practiceCapturePath,
                    alignmentOffset: currentOffset,
                    pauseTrigger: pauseTrigger,
                    onCaptureKeyFrame: { teacherPath, practicePath, tt, pt in
                        try await captureKeyFrame(
                            teacherVideoPath: teacherPath,
                            practiceVideoPath: practicePath,
                            teacherTime: tt,
                            practiceTime: pt
                        )
                    }
                )
                .id(currentOffset)

                alignmentPanel

                // 全屏按钮
                Button {
                    pauseTrigger = true        // 先暂停当前播放
                    showFullScreen = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                        Text("全屏对比")
                    }
                    .font(.subheadline)
                    .foregroundColor(.themePrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Color.themePrimary.opacity(0.08))
                    .cornerRadius(10)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
            }
            .fullScreenCover(isPresented: $showFullScreen, onDismiss: {
                pauseTrigger = false    // 全屏关闭后解除暂停锁
            }) {
                FullScreenComparisonView(
                    teacherVideoURL: teacherURL,
                    practiceVideoURL: practiceURL,
                    teacherCapturePath: teacherCapturePath,
                    practiceCapturePath: practiceCapturePath,
                    alignmentOffset: currentOffset,
                    onCaptureKeyFrame: { teacherPath, practicePath, tt, pt in
                        try await captureKeyFrame(
                            teacherVideoPath: teacherPath,
                            practiceVideoPath: practicePath,
                            teacherTime: tt,
                            practiceTime: pt
                        )
                    }
                )
            }
            .onChange(of: detectedOffset) { _, newOffset in
                guard !isModified else { return }
                currentOffset = newOffset
            }
        } else {
            Text("需要老师视频和练习视频才能对比")
                .foregroundColor(.secondary)
                .padding()
        }
    }

    // MARK: - 音频对齐面板

    private var alignmentPanel: some View {
        VStack(spacing: 12) {

            HStack(spacing: 8) {
                Label("时间对齐", systemImage: "waveform.path")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.textPrimary)

                Spacer()

                if isModified {
                    Text("待应用")
                        .font(.caption2)
                        .foregroundColor(.orange)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Color.orange.opacity(0.14), in: Capsule())
                }
                Text(appliedOffsetLabel)
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundColor(.themeAction)
                    .lineLimit(1)
            }

            HStack(alignment: .top, spacing: 8) {
                Text(detectedOffsetDescription)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
                Spacer()
            }

            HStack(spacing: 8) {
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        isAdjustmentExpanded.toggle()
                    }
                } label: {
                    Label(isAdjustmentExpanded ? "收起微调" : "手动微调", systemImage: "slider.horizontal.3")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(.themePrimary)

                Spacer()

                if let onRestartAlignment {
                    Button {
                        onRestartAlignment()
                    } label: {
                        Label("重新自动对齐", systemImage: "arrow.triangle.2.circlepath")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(.secondary)
                }
            }

            if isAdjustmentExpanded {
                VStack(spacing: 10) {
                    HStack(spacing: 6) {
                        nudgeButton(delta: -1.0, label: "← 1s")
                        nudgeButton(delta: -0.1, label: "← 0.1s")

                        Spacer()

                        Button {
                            currentOffset = detectedOffset
                            isModified    = false
                        } label: {
                            Label("恢复", systemImage: "arrow.counterclockwise")
                                .font(.caption2.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                        .tint(isModified ? .themePrimary : .secondary)
                        .controlSize(.mini)
                        .disabled(!isModified)
                        .accessibilityLabel("恢复算法结果")

                        Spacer()

                        nudgeButton(delta: 0.1, label: "0.1s →")
                        nudgeButton(delta: 1.0, label: "1s →")
                    }

                    HStack {
                        Text("← 学生视频靠前")
                            .font(.caption2)
                            .foregroundColor(Color(.tertiaryLabel))
                        Spacer()
                        Text("学生视频靠后 →")
                            .font(.caption2)
                            .foregroundColor(Color(.tertiaryLabel))
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if isModified || isRegeneratingKeyFrames {
                Button {
                    regenerateKeyFrames()
                } label: {
                    HStack(spacing: 6) {
                        if isRegeneratingKeyFrames {
                            ProgressView()
                                .scaleEffect(0.7)
                        } else {
                            Image(systemName: "rectangle.stack.badge.play")
                        }
                        Text(isRegeneratingKeyFrames ? "正在应用..." : "应用微调并重做关键帧")
                            .lineLimit(1)
                    }
                    .font(.caption.weight(.semibold))
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.themePrimary)
                .controlSize(.small)
                .disabled(isRegeneratingKeyFrames)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color.themeSoftSurface.opacity(0.9))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.themeSubtleBorder.opacity(0.7), lineWidth: 1)
        )
    }

    // MARK: - 工具

    private enum CaptureError: LocalizedError {
        case missingVideo
        case missingAnalysisResult

        var errorDescription: String? {
            switch self {
            case .missingVideo: return "找不到视频文件"
            case .missingAnalysisResult: return "未找到 AI 分析结果"
            }
        }
    }

    private func captureKeyFrame(
        teacherVideoPath: String,
        practiceVideoPath: String,
        teacherTime: Double,
        practiceTime: Double
    ) async throws {
        print("[KeyFrameCapture] PREVIEW capture teacher='\(teacherVideoPath)' practice='\(practiceVideoPath)'")

        let keyFrame = try await KeyFrameCaptureService.shared.capture(
            teacherVideoPath: teacherVideoPath,
            practiceVideoPath: practiceVideoPath,
            teacherTime: teacherTime,
            practiceTime: practiceTime
        )

        guard let analysis = record.aiAnalysisResult else {
            throw CaptureError.missingAnalysisResult
        }
        analysis.keyFrameDifferences = KeyFrameListEditing.appending(
            keyFrame,
            to: analysis.keyFrameDifferences
        )
        record.updatedAt = Date()
        try modelContext.save()
    }

    private func capturePath(for video: VideoAttachment, resolvedURL: URL) -> String {
        let storedPath = video.localURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !storedPath.isEmpty {
            let storedURL = VideoService.shared.resolvedVideoURL(for: storedPath)
            if FileManager.default.fileExists(atPath: storedURL.path) {
                return storedPath
            }
        }

        if FileManager.default.fileExists(atPath: resolvedURL.path) {
            return resolvedURL.path
        }

        return storedPath
    }

    private func regenerateKeyFrames() {
        guard !isRegeneratingKeyFrames else { return }
        isRegeneratingKeyFrames = true

        Task {
            await AIAnalysisService.shared.regenerateKeyFrames(
                record: record,
                alignmentOffset: currentOffset,
                context: modelContext
            )

            await MainActor.run {
                isModified = false
                isAdjustmentExpanded = false
                isRegeneratingKeyFrames = false
            }
        }
    }

    private func nudgeButton(delta: Double, label: String) -> some View {
        Button {
            currentOffset = ((currentOffset + delta) * 10).rounded() / 10
            isModified    = (abs(currentOffset - detectedOffset) > 0.05)
        } label: {
            Text(label)
                .font(.caption2)
                .monospacedDigit()
        }
        .buttonStyle(.bordered)
        .tint(.themePrimary)
        .controlSize(.mini)
    }

    private var appliedOffsetLabel: String {
        if abs(currentOffset) < 0.05 { return "已应用：起点一致" }
        let dir = currentOffset > 0 ? "学生晚" : "学生早"
        return String(format: "已应用：%@ %.1fs", dir, abs(currentOffset))
    }

    private var detectedOffsetDescription: String {
        if abs(rawDetectedOffset) > VideoAlignmentPolicy.maximumTrustedOffset {
            return "音频分析结果超出合理范围，未自动同步，请手动调整"
        }
        let a = abs(detectedOffset)
        guard a >= 0.05 else { return "音频分析：两段视频起点一致，无需调整" }
        let dir = detectedOffset > 0 ? "晚" : "早"
        if confidence < 0.4 {
            return String(format: "音频分析：学生比老师\(dir) %.1f 秒开始录制，置信度较低，可手动微调", a)
        }
        return String(format: "音频分析：学生比老师\(dir) %.1f 秒开始录制，已自动同步", a)
    }
}

// MARK: - 全屏对比视图

struct FullScreenComparisonView: View {
    let teacherVideoURL: URL
    let practiceVideoURL: URL
    let teacherCapturePath: String
    let practiceCapturePath: String
    let alignmentOffset: Double
    var onCaptureKeyFrame: ((String, String, Double, Double) async throws -> Void)? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()

            // 视频 + 控制，铺满屏幕，去掉外层 NavigationStack 和 ScrollView 的额外高度开销
            VideoComparisonView(
                teacherVideoURL: teacherVideoURL,
                practiceVideoURL: practiceVideoURL,
                teacherCapturePath: teacherCapturePath,
                practiceCapturePath: practiceCapturePath,
                alignmentOffset: alignmentOffset,
                onCaptureKeyFrame: onCaptureKeyFrame
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // 悬浮关闭按钮（右上角）
            Button { dismiss() } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(Color.white, Color.black.opacity(0.45))
                    .padding(16)
            }
            .padding(.top, 44)  // 避开刘海
        }
        .statusBarHidden(true)
        .preferredColorScheme(.dark)
    }
}
