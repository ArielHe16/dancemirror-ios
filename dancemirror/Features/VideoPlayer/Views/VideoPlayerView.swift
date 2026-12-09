//
//  VideoPlayerView.swift
//  DanceMirror
//
//  视频播放器视图（沉浸式全屏，控制层叠在视频上）
//
//  设计要点：
//  - AVPlayerLayer 直接渲染，没有任何原生控制条
//  - 控制元素以渐变遮罩叠在视频上
//  - 点击视频区域显示/隐藏控制层
//  - 播放中 3 秒无操作自动隐藏控制层
//  - 进度条带可拖拽拇指圆点
//

import SwiftUI
import AVKit
import UIKit
import Combine

// MARK: - 主视图

private enum VideoSaveStatus {
    case idle
    case saving
    case saved
    case failed

    var iconName: String {
        switch self {
        case .idle:
            return "square.and.arrow.down"
        case .saving:
            return "arrow.triangle.2.circlepath"
        case .saved:
            return "checkmark.circle.fill"
        case .failed:
            return "xmark.circle.fill"
        }
    }

    var accessibilityLabel: String {
        switch self {
        case .idle:
            return "保存到相册"
        case .saving:
            return "保存中"
        case .saved:
            return "已保存"
        case .failed:
            return "保存失败"
        }
    }
}

struct VideoPlayerView: View {
    let videoURL:   URL
    let videoTitle: String

    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: VideoPlayerViewModel
    @StateObject private var orientationController = VideoPlayerOrientationController()
    @State private var showControls   = true
    @State private var autoHideTask: Task<Void, Never>?
    @State private var videoScale: CGFloat = 1
    @State private var lastVideoScale: CGFloat = 1
    @State private var videoOffset: CGSize = .zero
    @State private var lastVideoOffset: CGSize = .zero
    @State private var videoSaveStatus: VideoSaveStatus = .idle
    @State private var showPhotoPermissionAlert = false

    private let minimumVideoScale: CGFloat = 1
    private let maximumVideoScale: CGFloat = 4

    init(videoURL: URL, videoTitle: String = "视频") {
        self.videoURL   = videoURL
        self.videoTitle = videoTitle
        _viewModel = StateObject(wrappedValue: VideoPlayerViewModel())
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            // 纯视频层（无原生控制条）
            videoLayer

            // 控制层叠加
            if showControls {
                PlayerOverlayControls(
                    viewModel: viewModel,
                    orientationController: orientationController,
                    title:     videoTitle,
                    videoSaveStatus: videoSaveStatus,
                    onDismiss: { dismiss() },
                    onToggleOrientation: {
                        orientationController.toggleOrientation()
                        resetAutoHide()
                    },
                    onScrub:   { resetAutoHide() },
                    onSaveToPhotos: saveVideoToPhotos
                )
                .transition(.opacity)
                .ignoresSafeArea(edges: .bottom)
            }
        }
        .ignoresSafeArea()
        .navigationBarHidden(true)
        .statusBarHidden(true)
        .preferredColorScheme(.dark)
        .onRotate {
            viewModel.handleOrientationChange($0)
            orientationController.handleOrientationChange($0)
        }
        .sheet(isPresented: $viewModel.showSpeedPicker) {
            SpeedPickerView(currentSpeed: $viewModel.playbackSpeed) {
                viewModel.setPlaybackSpeed($0)
            }
        }
        .alert("需要相册权限", isPresented: $showPhotoPermissionAlert) {
            Button("去设置") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("请在「设置 → 隐私与安全性 → 照片」中允许 DanceMirror 添加视频")
        }
        // 开始播放 → 启动自动隐藏；暂停 → 取消隐藏并强制显示控制层
        .onChange(of: viewModel.isPlaying) { _, isPlaying in
            if isPlaying {
                scheduleAutoHide()
            } else {
                autoHideTask?.cancel()
                withAnimation(.easeInOut(duration: 0.2)) { showControls = true }
            }
        }
    }

    // MARK: - 私有

    private var videoLayer: some View {
        GeometryReader { proxy in
            PlayerLayerView(player: viewModel.player)
                .scaleEffect(videoScale)
                .offset(videoOffset)
                .contentShape(Rectangle())
                .gesture(videoMagnificationGesture(in: proxy.size))
                .simultaneousGesture(videoPanGesture(in: proxy.size))
                .onTapGesture(count: 2) {
                    resetVideoZoom()
                    resetAutoHide()
                }
                .onTapGesture {
                    toggleControls()
                }
                .ignoresSafeArea()
                .onAppear {
                    orientationController.refreshFromCurrentScene()
                    viewModel.setupPlayer(url: videoURL)
                }
                .onChange(of: videoURL) { _, newURL in
                    resetVideoZoom(animated: false)
                    viewModel.setupPlayer(url: newURL)
                }
                .onDisappear {
                    viewModel.cleanup()
                    resetVideoZoom(animated: false)
                    orientationController.restorePortrait()
                }
        }
        .ignoresSafeArea()
    }

    private func toggleControls() {
        withAnimation(.easeInOut(duration: 0.22)) {
            showControls.toggle()
        }
        if showControls { resetAutoHide() }
    }

    private func videoMagnificationGesture(in size: CGSize) -> some Gesture {
        MagnificationGesture()
            .onChanged { value in
                resetAutoHide()
                videoScale = clampedVideoScale(lastVideoScale * value)
                videoOffset = clampedVideoOffset(lastVideoOffset, in: size, scale: videoScale)
            }
            .onEnded { value in
                let finalScale = clampedVideoScale(lastVideoScale * value)

                if finalScale <= minimumVideoScale + 0.01 {
                    resetVideoZoom()
                } else {
                    videoScale = finalScale
                    lastVideoScale = finalScale
                    videoOffset = clampedVideoOffset(videoOffset, in: size, scale: finalScale)
                    lastVideoOffset = videoOffset
                }
            }
    }

    private func videoPanGesture(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                guard videoScale > minimumVideoScale else { return }
                resetAutoHide()

                let proposedOffset = CGSize(
                    width: lastVideoOffset.width + value.translation.width,
                    height: lastVideoOffset.height + value.translation.height
                )
                videoOffset = clampedVideoOffset(proposedOffset, in: size, scale: videoScale)
            }
            .onEnded { _ in
                guard videoScale > minimumVideoScale else {
                    resetVideoZoom()
                    return
                }

                videoOffset = clampedVideoOffset(videoOffset, in: size, scale: videoScale)
                lastVideoOffset = videoOffset
            }
    }

    private func resetVideoZoom(animated: Bool = true) {
        let changes = {
            videoScale = 1
            lastVideoScale = 1
            videoOffset = .zero
            lastVideoOffset = .zero
        }

        if animated {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                changes()
            }
        } else {
            changes()
        }
    }

    private func clampedVideoScale(_ scale: CGFloat) -> CGFloat {
        min(max(scale, minimumVideoScale), maximumVideoScale)
    }

    private func clampedVideoOffset(_ offset: CGSize, in size: CGSize, scale: CGFloat) -> CGSize {
        guard scale > minimumVideoScale, size.width > 0, size.height > 0 else { return .zero }

        let maxX = size.width * (scale - 1) / 2
        let maxY = size.height * (scale - 1) / 2

        return CGSize(
            width: min(max(offset.width, -maxX), maxX),
            height: min(max(offset.height, -maxY), maxY)
        )
    }

    private func saveVideoToPhotos() {
        guard videoSaveStatus != .saving else { return }
        videoSaveStatus = .saving
        resetAutoHide()

        Task {
            let result = await VideoService.shared.saveVideoToPhotoLibrary(videoURL)
            await MainActor.run {
                switch result {
                case .saved:
                    videoSaveStatus = .saved
                case .permissionDenied:
                    showPhotoPermissionAlert = true
                    videoSaveStatus = .failed
                case .fileMissing, .failed:
                    videoSaveStatus = .failed
                }
            }
        }
    }

    private func resetAutoHide() {
        autoHideTask?.cancel()
        scheduleAutoHide()
    }

    private func scheduleAutoHide() {
        guard viewModel.isPlaying else { return }
        autoHideTask = Task {
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard viewModel.isPlaying else { return }
                withAnimation(.easeInOut(duration: 0.22)) { showControls = false }
            }
        }
    }
}

// MARK: - 播放器方向控制

@MainActor
final class VideoPlayerOrientationController: ObservableObject {
    @Published private(set) var isLandscape: Bool = false

    func refreshFromCurrentScene() {
        guard let orientation = activeWindowScene?.effectiveGeometry.interfaceOrientation else { return }
        isLandscape = orientation == .landscapeLeft || orientation == .landscapeRight
    }

    func handleOrientationChange(_ orientation: UIDeviceOrientation) {
        switch orientation {
        case .landscapeLeft, .landscapeRight:
            isLandscape = true
        case .portrait, .portraitUpsideDown:
            isLandscape = false
        default:
            refreshFromCurrentScene()
        }
    }

    func toggleOrientation() {
        requestOrientation(isLandscape ? .portrait : .landscapeRight)
    }

    func restorePortrait() {
        requestOrientation(.portrait)
    }

    private func requestOrientation(_ orientation: UIInterfaceOrientation) {
        let orientationMask = mask(for: orientation)
        isLandscape = orientation == .landscapeLeft || orientation == .landscapeRight

        guard let scene = activeWindowScene else { return }

        scene.windows.first(where: \.isKeyWindow)?
            .rootViewController?
            .setNeedsUpdateOfSupportedInterfaceOrientations()

        scene.requestGeometryUpdate(
            UIWindowScene.GeometryPreferences.iOS(interfaceOrientations: orientationMask)
        ) { error in
            print("⚠️ Video orientation request failed: \(error.localizedDescription)")
        }
    }

    private var activeWindowScene: UIWindowScene? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
    }

    private func mask(for orientation: UIInterfaceOrientation) -> UIInterfaceOrientationMask {
        switch orientation {
        case .landscapeLeft:
            return .landscapeLeft
        case .landscapeRight:
            return .landscapeRight
        case .portraitUpsideDown:
            return .portraitUpsideDown
        default:
            return .portrait
        }
    }

}

// MARK: - 控制层（Overlay）

private struct PlayerOverlayControls: View {
    @ObservedObject var viewModel: VideoPlayerViewModel
    @ObservedObject var orientationController: VideoPlayerOrientationController
    let title:     String
    let videoSaveStatus: VideoSaveStatus
    let onDismiss: () -> Void
    let onToggleOrientation: () -> Void
    let onScrub:   () -> Void
    let onSaveToPhotos: () -> Void

    var body: some View {
        ZStack(alignment: .top) {
            // 渐变遮罩：顶部 + 底部压暗，中间透明
            VStack(spacing: 0) {
                LinearGradient(
                    colors: [.black.opacity(0.75), .clear],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(height: 130)
                Spacer()
                LinearGradient(
                    colors: [.clear, .black.opacity(0.82)],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(height: 200)
            }

            VStack(spacing: 0) {
                // ── 顶部栏 ────────────────────────────
                topBar
                    .padding(.top, 16)
                    .padding(.horizontal, 20)

                Spacer()

                // ── 中央播放 / 暂停 ───────────────────
                Button(action: { viewModel.togglePlayPause() }) {
                    Image(systemName: viewModel.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 68))
                        .foregroundColor(.white.opacity(0.92))
                        .shadow(color: .black.opacity(0.5), radius: 12)
                }

                Spacer()

                // ── 底部进度 + 按钮 ───────────────────
                bottomControls
                    .padding(.horizontal, 20)
                    .padding(.bottom, 52)
            }
        }
    }

    // MARK: 顶部

    private var topBar: some View {
        HStack(spacing: 0) {
            Button(action: onDismiss) {
                Image(systemName: "chevron.down")
                    .font(.title2.weight(.semibold))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .background(Color.white.opacity(0.15), in: Circle())
            }

            Spacer()

            Text(title)
                .font(.headline)
                .foregroundColor(.white)
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer()

            saveToPhotosButton
        }
    }

    private var saveToPhotosButton: some View {
        Button(action: onSaveToPhotos) {
            ZStack {
                if videoSaveStatus == .saving {
                    ProgressView()
                        .tint(.white)
                } else {
                    Image(systemName: videoSaveStatus.iconName)
                        .font(.title3.weight(.semibold))
                        .foregroundColor(.white)
                }
            }
            .frame(width: 44, height: 44)
            .background(Color.white.opacity(0.15), in: Circle())
        }
        .disabled(videoSaveStatus == .saving || videoSaveStatus == .saved)
        .accessibilityLabel(videoSaveStatus.accessibilityLabel)
    }

    // MARK: 底部

    private var bottomControls: some View {
        VStack(spacing: 14) {
            // 进度条
            ImmersiveProgressBar(viewModel: viewModel, onScrub: onScrub)

            // 时间 + 倒退 + 速度 + 前进 + 时长
            HStack(spacing: 0) {
                Text(viewModel.currentTimeString)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundColor(.white.opacity(0.75))
                    .frame(width: 46, alignment: .leading)

                Spacer()

                Button { viewModel.seekBackward() } label: {
                    Image(systemName: "gobackward.10")
                        .font(.title3)
                        .foregroundColor(.white)
                }
                .frame(width: 44, height: 44)

                Button { viewModel.showSpeedPicker = true } label: {
                    Text(speedLabel(viewModel.playbackSpeed))
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color.white.opacity(0.18)))
                }
                .padding(.horizontal, 10)

                Button { viewModel.seekForward() } label: {
                    Image(systemName: "goforward.10")
                        .font(.title3)
                        .foregroundColor(.white)
                }
                .frame(width: 44, height: 44)

                Button { onToggleOrientation() } label: {
                    orientationToggleButton
                }
                .padding(.leading, 10)
                .accessibilityLabel(orientationController.isLandscape ? "切换竖屏" : "切换横屏")

                Spacer()

                Text(viewModel.durationString)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundColor(.white.opacity(0.75))
                    .frame(width: 46, alignment: .trailing)
            }
        }
    }

    private var orientationToggleButton: some View {
        Image(systemName: orientationIconName)
            .renderingMode(.template)
            .font(.title3)
            .foregroundStyle(.white)
            .frame(width: 44, height: 44)
    }

    private var orientationIconName: String {
        orientationController.isLandscape
            ? "arrow.down.right.and.arrow.up.left"
            : "arrow.up.left.and.arrow.down.right"
    }

    private func speedLabel(_ speed: Float) -> String {
        speed == 1.0 ? "1×" : String(format: "%.2g×", speed)
    }
}

// MARK: - 沉浸式进度条（带拖拽圆点）

struct ImmersiveProgressBar: View {
    @ObservedObject var viewModel: VideoPlayerViewModel
    var onScrub: (() -> Void)? = nil

    var body: some View {
        GeometryReader { geo in
            let filled = CGFloat(viewModel.progress) * geo.size.width

            ZStack(alignment: .leading) {
                // 轨道
                Capsule()
                    .fill(Color.white.opacity(0.30))
                    .frame(height: 4)
                // 已播
                Capsule()
                    .fill(Color.white)
                    .frame(width: max(0, filled), height: 4)
                // 拇指圆点
                Circle()
                    .fill(Color.white)
                    .frame(width: 14, height: 14)
                    .shadow(color: .black.opacity(0.4), radius: 4)
                    .offset(x: max(0, filled - 7))
            }
            .contentShape(Rectangle().size(
                CGSize(width: geo.size.width, height: 32)
            ).offset(y: -10))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        onScrub?()
                        let p = min(max(Double(value.location.x / geo.size.width), 0), 1)
                        viewModel.seek(to: p)
                    }
            )
        }
        .frame(height: 20)
    }
}

// MARK: - 纯 AVPlayerLayer UIViewRepresentable（无原生控制条）

struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> _PlayerUIView {
        let v = _PlayerUIView()
        v.player = player
        return v
    }

    func updateUIView(_ uiView: _PlayerUIView, context: Context) {
        uiView.player = player
    }
}

final class _PlayerUIView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }

    private var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }

    var player: AVPlayer? {
        get { playerLayer.player }
        set {
            playerLayer.player       = newValue
            playerLayer.videoGravity = .resizeAspect
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        playerLayer.frame = bounds
    }
}

// MARK: - 进度条（对比视图用，保留向后兼容）

struct VideoProgressBar: View {
    @ObservedObject var viewModel: VideoPlayerViewModel

    var body: some View {
        ImmersiveProgressBar(viewModel: viewModel)
    }
}

// MARK: - 控制按钮（保留，对比视图复用）

struct ControlButton: View {
    let icon: String
    var size: CGFloat = 30

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: size))
            .foregroundColor(.white)
            .frame(width: size + 20, height: size + 20)
    }
}

// MARK: - 倍速选择器

struct SpeedPickerView: View {
    @Binding var currentSpeed: Float
    let onSpeedSelected: (Float) -> Void

    @Environment(\.dismiss) private var dismiss

    let speeds: [Float] = [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0]

    var body: some View {
        NavigationStack {
            List {
                ForEach(speeds, id: \.self) { speed in
                    Button {
                        currentSpeed = speed
                        onSpeedSelected(speed)
                        dismiss()
                    } label: {
                        HStack {
                            Text(speed == 1.0 ? "1× 正常" : String(format: "%.2g×", speed))
                                .foregroundColor(.primary)
                            Spacer()
                            if speed == currentSpeed {
                                Image(systemName: "checkmark")
                                    .foregroundColor(.themePrimary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("播放速度")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - 旋转监听扩展

extension View {
    func onRotate(perform action: @escaping (UIDeviceOrientation) -> Void) -> some View {
        self.onReceive(
            NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)
        ) { _ in action(UIDevice.current.orientation) }
    }
}

// MARK: - Preview

#Preview {
    VideoPlayerView(
        videoURL:   URL(string: "https://example.com/video.mp4")!,
        videoTitle: "示例视频"
    )
}
