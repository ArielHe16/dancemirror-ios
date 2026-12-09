//
//  KeyFrameCaptureService.swift
//  DanceMirror
//

import AVFoundation
import Foundation
import UIKit

enum KeyFrameCaptureSide: Sendable {
    case teacher
    case practice

    nonisolated var displayName: String {
        switch self {
        case .teacher:
            return "老师"
        case .practice:
            return "练习"
        }
    }
}

enum KeyFrameCaptureError: LocalizedError {
    case missingVideoFile(side: KeyFrameCaptureSide, path: String)
    case imageGenerationFailed(side: KeyFrameCaptureSide, url: URL, time: Double, underlyingError: Error)
    case imageGenerationTimedOut(side: KeyFrameCaptureSide, url: URL, time: Double)
    case jpegEncodingFailed(side: KeyFrameCaptureSide, url: URL, time: Double)
    case directoryCreationFailed(path: URL, underlyingError: Error)
    case imageWriteFailed(path: URL, underlyingError: Error)

    nonisolated var errorDescription: String? {
        switch self {
        case let .missingVideoFile(side, _):
            return "找不到\(side.displayName)视频文件"
        case let .imageGenerationFailed(side, _, _, _):
            return "无法生成\(side.displayName)截图"
        case let .imageGenerationTimedOut(side, _, _):
            return "\(side.displayName)截图生成超时"
        case let .jpegEncodingFailed(side, _, _):
            return "无法编码\(side.displayName)截图"
        case .directoryCreationFailed:
            return "无法创建截图目录"
        case .imageWriteFailed:
            return "无法保存截图"
        }
    }
}

private final class KeyFrameCaptureContinuationBox: @unchecked Sendable {
    private let lock = NSLock()
    nonisolated(unsafe) private var didResume = false
    private let continuation: CheckedContinuation<CGImage, Error>

    nonisolated init(_ continuation: CheckedContinuation<CGImage, Error>) {
        self.continuation = continuation
    }

    nonisolated func resume(returning image: CGImage) {
        lock.lock()
        defer { lock.unlock() }
        guard !didResume else { return }
        didResume = true
        continuation.resume(returning: image)
    }

    nonisolated func resume(throwing error: Error) {
        lock.lock()
        defer { lock.unlock() }
        guard !didResume else { return }
        didResume = true
        continuation.resume(throwing: error)
    }
}

actor KeyFrameCaptureService {
    static let shared = KeyFrameCaptureService()
    private nonisolated static let imageGenerationTimeoutNanoseconds: UInt64 = 4_000_000_000

    private let videosDirectory: URL
    private let thumbnailsDirectory: URL

    init(
        videosDirectory: URL = KeyFrameCaptureService.defaultVideosDirectory(),
        thumbnailsDirectory: URL = KeyFrameCaptureService.defaultThumbnailsDirectory()
    ) {
        self.videosDirectory = videosDirectory
        self.thumbnailsDirectory = thumbnailsDirectory
    }

    func capture(
        teacherVideoPath: String,
        practiceVideoPath: String,
        teacherTime: Double,
        practiceTime: Double
    ) async throws -> KeyFrameDifference {
        log("capture ENTRY teacher='\(teacherVideoPath)' practice='\(practiceVideoPath)'")
        guard !teacherVideoPath.isEmpty else {
            throw KeyFrameCaptureError.missingVideoFile(side: .teacher, path: teacherVideoPath)
        }
        guard !practiceVideoPath.isEmpty else {
            throw KeyFrameCaptureError.missingVideoFile(side: .practice, path: practiceVideoPath)
        }

        let teacherResolvedPath = resolvedVideoPath(for: teacherVideoPath)
        let practiceResolvedPath = resolvedVideoPath(for: practiceVideoPath)

        log("DIAG input teacher='\(teacherVideoPath)'")
        log("DIAG resolved teacher='\(teacherResolvedPath)' exists=\(FileManager.default.fileExists(atPath: teacherResolvedPath))")
        log("DIAG input practice='\(practiceVideoPath)'")
        log("DIAG resolved practice='\(practiceResolvedPath)' exists=\(FileManager.default.fileExists(atPath: practiceResolvedPath))")

        try validateVideoFile(path: teacherResolvedPath, side: .teacher)
        try validateVideoFile(path: practiceResolvedPath, side: .practice)
        log("start teacher=\(diagnostics(for: teacherResolvedPath)) practice=\(diagnostics(for: practiceResolvedPath)) times=\(teacherTime),\(practiceTime)")

        do {
            let teacherCaptureTime = await clampedTime(teacherTime, forVideoPath: teacherResolvedPath)
            let practiceCaptureTime = await clampedTime(practiceTime, forVideoPath: practiceResolvedPath)
            log("clamped times teacher=\(teacherCaptureTime) practice=\(practiceCaptureTime)")

            let teacherPath = try await captureImage(
                videoPath: teacherResolvedPath,
                at: teacherCaptureTime,
                prefix: "teacher-keyframe",
                side: .teacher
            )
            let practicePath = try await captureImage(
                videoPath: practiceResolvedPath,
                at: practiceCaptureTime,
                prefix: "practice-keyframe",
                side: .practice
            )

            log("finished teacherFrame=\(teacherPath) practiceFrame=\(practicePath)")
            return KeyFrameDifference(
                id: UUID(),
                timestamp: teacherCaptureTime,
                teacherFrameURL: teacherPath,
                practiceFrameURL: practicePath,
                differences: [],
                suggestions: [],
                note: nil
            )
        } catch {
            log("failed error=\(error)")
            throw error
        }
    }

    private func resolvedVideoPath(for storedPath: String) -> String {
        StoragePathResolver.resolvedURL(for: storedPath, baseDirectory: videosDirectory).path
    }

    nonisolated static func normalizedTime(_ seconds: Double) -> Double {
        KeyFrameCaptureTiming.normalizedTime(seconds)
    }

    func clampedTime(_ seconds: Double, forVideoPath videoPath: String) async -> Double {
        let asset = AVURLAsset(url: URL(fileURLWithPath: videoPath))
        let duration = asset.duration.seconds

        return KeyFrameCaptureTiming.clampedTime(seconds, duration: duration)
    }

    private func captureImage(
        videoPath: String,
        at seconds: Double,
        prefix: String,
        side: KeyFrameCaptureSide
    ) async throws -> String {
        let time = Self.normalizedTime(seconds)
        let cgImage = try await generateCGImage(
            videoPath: videoPath,
            at: time,
            side: side
        )
        log("\(side.displayName) generated image \(cgImage.width)x\(cgImage.height) at \(time)")
        let videoURL = URL(fileURLWithPath: videoPath)

        let image = UIImage(cgImage: cgImage)
        guard let data = image.jpegData(compressionQuality: 0.86) else {
            throw KeyFrameCaptureError.jpegEncodingFailed(
                side: side,
                url: videoURL,
                time: time
            )
        }

        let fileURL = thumbnailsDirectory.appendingPathComponent("\(prefix)-\(UUID().uuidString).jpg")
        do {
            try FileManager.default.createDirectory(
                at: thumbnailsDirectory,
                withIntermediateDirectories: true
            )
        } catch {
            throw KeyFrameCaptureError.directoryCreationFailed(
                path: thumbnailsDirectory,
                underlyingError: error
            )
        }

        do {
            try data.write(to: fileURL, options: [.atomic])
            log("\(side.displayName) wrote \(data.count) bytes to \(fileURL.path)")
        } catch {
            throw KeyFrameCaptureError.imageWriteFailed(
                path: fileURL,
                underlyingError: error
            )
        }

        return StoragePathResolver.storedPath(for: fileURL, baseDirectory: thumbnailsDirectory)
    }

    private nonisolated func generateCGImage(
        videoPath: String,
        at time: Double,
        side: KeyFrameCaptureSide
    ) async throws -> CGImage {
        try await withCheckedThrowingContinuation { continuation in
            let box = KeyFrameCaptureContinuationBox(continuation)
            let imageTask = Task.detached(priority: .userInitiated) {
                let videoURL = URL(fileURLWithPath: videoPath)
                let asset = AVURLAsset(url: videoURL)
                let imageGenerator = AVAssetImageGenerator(asset: asset)
                imageGenerator.appliesPreferredTrackTransform = true
                imageGenerator.maximumSize = CGSize(width: 720, height: 0)
                imageGenerator.requestedTimeToleranceBefore = CMTime(seconds: 0.08, preferredTimescale: 600)
                imageGenerator.requestedTimeToleranceAfter = CMTime(seconds: 0.08, preferredTimescale: 600)

                do {
                    let image = try imageGenerator.copyCGImage(
                        at: CMTime(seconds: time, preferredTimescale: 600),
                        actualTime: nil
                    )
                    box.resume(returning: image)
                } catch {
                    box.resume(throwing: KeyFrameCaptureError.imageGenerationFailed(
                        side: side,
                        url: videoURL,
                        time: time,
                        underlyingError: error
                    ))
                }
            }

            Task.detached(priority: .userInitiated) {
                do {
                    try await Task.sleep(nanoseconds: Self.imageGenerationTimeoutNanoseconds)
                    imageTask.cancel()
                    box.resume(throwing: KeyFrameCaptureError.imageGenerationTimedOut(
                        side: side,
                        url: URL(fileURLWithPath: videoPath),
                        time: time
                    ))
                } catch {
                    box.resume(throwing: error)
                }
            }
        }
    }

    private func validateVideoFile(path: String, side: KeyFrameCaptureSide) throws {
        guard FileManager.default.fileExists(atPath: path) else {
            log("\(side.displayName) missing video path=\(path)")
            throw KeyFrameCaptureError.missingVideoFile(side: side, path: path)
        }
    }

    private nonisolated func diagnostics(for path: String) -> String {
        let attributes = try? FileManager.default.attributesOfItem(atPath: path)
        let size = attributes?[.size] as? NSNumber
        return "exists=\(FileManager.default.fileExists(atPath: path)) size=\(size?.intValue ?? -1) path=\(path)"
    }

    private nonisolated func log(_ message: String) {
        print("[KeyFrameCapture] \(message)")
    }

    private nonisolated static func defaultThumbnailsDirectory() -> URL {
        let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documentsURL.appendingPathComponent("Thumbnails")
    }

    private nonisolated static func defaultVideosDirectory() -> URL {
        let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documentsURL.appendingPathComponent("Videos")
    }
}
