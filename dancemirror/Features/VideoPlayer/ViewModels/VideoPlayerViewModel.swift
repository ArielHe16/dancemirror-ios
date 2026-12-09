//
//  VideoPlayerViewModel.swift
//  DanceMirror
//
//  视频播放器 ViewModel
//

import Foundation
import AVKit
import Combine

class VideoPlayerViewModel: ObservableObject {
    
    // MARK: - Published Properties
    
    @Published var player: AVPlayer = AVPlayer()
    @Published var isPlaying: Bool = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var progress: Double = 0
    @Published var playbackSpeed: Float = 1.0
    @Published var showSpeedPicker: Bool = false
    @Published var videoTitle: String = "视频"
    
    // MARK: - Private Properties
    
    private var timeObserver: Any?
    private var playerItemObserver: NSKeyValueObservation?
    private var didPlayToEndObserver: NSObjectProtocol?
    private var failedToPlayObserver: NSObjectProtocol?
    
    // MARK: - Setup
    
    func setupPlayer(url: URL) {
        print("PLAYER SETUP \(url.lastPathComponent)")
        cleanup()

        // 配置音频会话（修复无声音问题）
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [])
        try? AVAudioSession.sharedInstance().setActive(true)
        
        // 提取视频标题
        videoTitle = url.deletingPathExtension().lastPathComponent
        
        let playerItem = AVPlayerItem(url: url)
        player.replaceCurrentItem(with: playerItem)
        
        // 监听播放状态
        setupPlayerObservers()
        
        // 监听进度
        setupTimeObserver()
        
        // 等待准备完成后自动播放
        playerItemObserver = player.observe(\.currentItem?.status) { [weak self] player, _ in
            DispatchQueue.main.async {
                guard let self = self, let playerItem = player.currentItem else { return }
                
                if playerItem.status == .readyToPlay {
                    // 获取时长
                    if #available(iOS 16.0, *) {
                        Task {
                            do {
                                let duration = try await playerItem.asset.load(.duration)
                                self.duration = duration.seconds
                            } catch {
                                print("Failed to load duration: \(error)")
                                self.duration = playerItem.duration.seconds
                            }
                        }
                    } else {
                        self.duration = playerItem.duration.seconds
                    }
                    
                    // 自动播放
                    player.play()
                    self.isPlaying = true
                }
            }
        }
    }
    
    // MARK: - Player Observers
    
    private func setupPlayerObservers() {
        // 监听播放结束
        didPlayToEndObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: player.currentItem,
            queue: .main
        ) { [weak self] _ in
            self?.isPlaying = false
            self?.player.seek(to: .zero)
        }
        
        // 监听播放失败
        failedToPlayObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: player.currentItem,
            queue: .main
        ) { _ in
            print("⚠️ Video playback failed")
        }
    }
    
    private func setupTimeObserver() {
        let interval = CMTime(seconds: 0.5, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            guard let self = self else { return }
            
            self.currentTime = time.seconds
            // 只在 duration > 0 时更新进度
            if self.duration > 0 {
                self.progress = self.currentTime / self.duration
            }
            // 根据实际播放速率更新状态
            self.isPlaying = self.player.rate > 0
        }
    }
    
    // MARK: - Controls
    
    func togglePlayPause() {
        if isPlaying {
            player.pause()
        } else {
            player.play()
        }
        isPlaying.toggle()
    }
    
    func seek(to progress: Double) {
        guard duration > 0 else { return }
        
        let time = CMTime(seconds: duration * progress, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        player.seek(to: time)
    }
    
    func seekForward() {
        let newTime = currentTime + 10
        let time = CMTime(seconds: min(newTime, duration), preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        player.seek(to: time)
    }
    
    func seekBackward() {
        let newTime = currentTime - 10
        let time = CMTime(seconds: max(newTime, 0), preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        player.seek(to: time)
    }
    
    func setPlaybackSpeed(_ speed: Float) {
        playbackSpeed = speed
        player.currentItem?.audioTimePitchAlgorithm = .timeDomain
        player.rate = speed
    }
    
    // MARK: - Computed Properties
    
    var currentTimeString: String {
        formatTime(currentTime)
    }
    
    var durationString: String {
        formatTime(duration)
    }
    
    private func formatTime(_ seconds: Double) -> String {
        let minutes = Int(seconds) / 60
        let remainingSeconds = Int(seconds) % 60
        return String(format: "%d:%02d", minutes, remainingSeconds)
    }
    
    // MARK: - Orientation
    
    func handleOrientationChange(_ orientation: UIDeviceOrientation) {
        // 可以在这里处理横竖屏切换逻辑
        print("Orientation changed: \(orientation)")
    }
    
    // MARK: - Cleanup
    
    func cleanup() {
        if let observer = timeObserver {
            player.removeTimeObserver(observer)
            timeObserver = nil
        }
        
        playerItemObserver?.invalidate()
        playerItemObserver = nil
        
        player.pause()
        player.replaceCurrentItem(with: nil)

        if let observer = didPlayToEndObserver {
            NotificationCenter.default.removeObserver(observer)
            didPlayToEndObserver = nil
        }

        if let observer = failedToPlayObserver {
            NotificationCenter.default.removeObserver(observer)
            failedToPlayObserver = nil
        }
    }
    
    deinit {
        cleanup()
    }
}
