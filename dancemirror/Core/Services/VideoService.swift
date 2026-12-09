//
//  VideoService.swift
//  DanceMirror
//
//  视频管理服务
//

import Foundation
import UIKit
import AVKit
import SwiftUI
import PhotosUI
import Photos
import UniformTypeIdentifiers

private struct VideoTransferable: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { video in
            SentTransferredFile(video.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let tmp = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(ext)
            try FileManager.default.copyItem(at: received.file, to: tmp)
            return VideoTransferable(url: tmp)
        }
    }
}

/// 视频管理服务 - 处理视频的保存、读取、缩略图生成
enum VideoPhotoLibrarySaveResult: Equatable {
    case saved
    case permissionDenied
    case fileMissing
    case failed
}

class VideoService {
    
    static let shared = VideoService()
    
    private let fileManager = FileManager.default
    
    // MARK: - 目录管理
    
    /// 获取视频存储目录
    var videosDirectory: URL {
        let documentsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let videosURL = documentsURL.appendingPathComponent(AppConstants.videosDirectory)
        
        if !fileManager.fileExists(atPath: videosURL.path) {
            try? fileManager.createDirectory(at: videosURL, withIntermediateDirectories: true)
        }
        
        return videosURL
    }
    
    /// 获取缩略图存储目录
    var thumbnailsDirectory: URL {
        let documentsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let thumbnailsURL = documentsURL.appendingPathComponent(AppConstants.thumbnailsDirectory)
        
        if !fileManager.fileExists(atPath: thumbnailsURL.path) {
            try? fileManager.createDirectory(at: thumbnailsURL, withIntermediateDirectories: true)
        }
        
        return thumbnailsURL
    }
    
    // MARK: - 视频保存
    
    /// 保存视频文件到沙盒
    /// - Parameters:
    ///   - data: 视频数据
    ///   - fileName: 文件名（不含扩展名）
    /// - Returns: 保存后的本地路径
    func saveVideoData(_ data: Data, fileName: String) -> String? {
        let fileURL = videosDirectory.appendingPathComponent("\(fileName).mp4")
        
        do {
            try data.write(to: fileURL)
            return StoragePathResolver.storedPath(for: fileURL, baseDirectory: videosDirectory)
        } catch {
            print("保存视频失败: \(error)")
            return nil
        }
    }
    
    /// 从 PhotosPickerItem 保存视频
    /// - Parameter item: 照片库选择器项
    /// - Returns: 保存后的本地路径
    func saveVideo(from item: PhotosPickerItem) async -> String? {
        // FileRepresentation: copy file directly, no memory load (handles large videos)
        if let transferable = try? await item.loadTransferable(type: VideoTransferable.self) {
            let ext = transferable.url.pathExtension.isEmpty ? "mov" : transferable.url.pathExtension
            let destURL = videosDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(ext)
            do {
                try fileManager.moveItem(at: transferable.url, to: destURL)
                return StoragePathResolver.storedPath(for: destURL, baseDirectory: videosDirectory)
            } catch {
                print("移动视频文件失败: \(error)")
                try? fileManager.removeItem(at: transferable.url)
            }
        }
        // Fallback: load as Data (only reliable for small videos)
        do {
            if let data = try await item.loadTransferable(type: Data.self) {
                return saveVideoData(data, fileName: UUID().uuidString)
            }
        } catch {
            print("加载视频数据失败: \(error)")
        }
        return nil
    }
    
    /// 批量保存视频
    /// - Parameter items: 照片库选择器项列表
    /// - Returns: 保存成功的视频附件列表
    func saveVideos(from items: [PhotosPickerItem]) async -> [VideoAttachment] {
        var attachments: [VideoAttachment] = []
        
        for item in items {
            if let path = await saveVideo(from: item) {
                // 生成缩略图
                let thumbnailPath = await generateThumbnail(for: path)
                
                let attachment = VideoAttachment(
                    localURL: path,
                    videoType: .practice,
                    thumbnailURL: thumbnailPath  // ✅ 保存缩略图路径
                )
                attachments.append(attachment)
            }
        }
        
        return attachments
    }

    /// 保存沙盒中的视频到系统相册
    /// - Parameter videoURL: 沙盒视频文件 URL
    /// - Returns: 保存结果，用于 UI 区分权限、文件和写入失败
    func saveVideoToPhotoLibrary(_ videoURL: URL) async -> VideoPhotoLibrarySaveResult {
        guard fileManager.fileExists(atPath: videoURL.path) else {
            return .fileMissing
        }

        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            print("相册权限不足: \(status.rawValue)")
            return .permissionDenied
        }

        return await withCheckedContinuation { continuation in
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: videoURL)
            }, completionHandler: { success, error in
                if let error {
                    print("保存视频到相册失败: \(error.localizedDescription)")
                }
                continuation.resume(returning: success ? .saved : .failed)
            })
        }
    }
    
    // MARK: - 缩略图生成
    
    /// 为视频生成缩略图（截取多个帧，选择最清晰的）
    /// - Parameter videoPath: 视频文件路径
    /// - Returns: 缩略图路径
    @discardableResult
    func generateThumbnail(for videoPath: String) async -> String? {
        let videoURL = resolvedVideoURL(for: videoPath)
        let thumbnailName = UUID().uuidString
        let thumbnailURL = thumbnailsDirectory.appendingPathComponent("\(thumbnailName).jpg")
        
        do {
            let asset = AVURLAsset(url: videoURL)
            
            // iOS 16+ 使用 load(.duration)
            let duration: Double
            if #available(iOS 16.0, *) {
                duration = try await asset.load(.duration).seconds
            } else {
                duration = asset.duration.seconds
            }
            
            // 截取多个时间点的帧（开始、1/3、2/3、中间位置）
            let timePoints: [CMTime] = [
                CMTimeMake(value: 1, timescale: 2), // 0.5秒
                CMTimeMake(value: Int64(duration * 0.33), timescale: 1), // 1/3处
                CMTimeMake(value: Int64(duration * 0.67), timescale: 1), // 2/3处
                CMTimeMake(value: Int64(duration * 0.5), timescale: 1)  // 中间
            ].filter { $0.seconds <= duration && $0.seconds > 0 }
            
            // 选择最清晰的帧
            var bestImage: CGImage?
            var bestScore: Double = 0
            
            let imageGenerator = AVAssetImageGenerator(asset: asset)
            imageGenerator.appliesPreferredTrackTransform = true
            imageGenerator.maximumSize = CGSize(width: 300, height: 0)
            
            for time in timePoints {
                do {
                    let cgImage = try await imageGenerator.image(at: time).image
                    let score = calculateImageSharpness(cgImage)
                    
                    if score > bestScore {
                        bestScore = score
                        bestImage = cgImage
                    }
                } catch {
                    print("Failed to generate thumbnail at time \(time.seconds): \(error)")
                }
            }
            
            // 保存最佳帧
            if let bestImage = bestImage {
                let uiImage = UIImage(cgImage: bestImage)
                if let jpegData = uiImage.jpegData(compressionQuality: 0.8) {
                    try jpegData.write(to: thumbnailURL)
                    return StoragePathResolver.storedPath(for: thumbnailURL, baseDirectory: thumbnailsDirectory)
                }
            }
            
            return nil
        } catch {
            print("Thumbnail generation failed: \(error)")
            return nil
        }
    }
    
    /// 计算图像清晰度（简单的梯度算法）
    private func calculateImageSharpness(_ cgImage: CGImage) -> Double {
        guard let dataProvider = cgImage.dataProvider,
              let data = dataProvider.data else {
            return 0
        }
        
        let width = cgImage.width
        let height = cgImage.height
        let bytesPerRow = cgImage.bytesPerRow
        
        guard let pixelData = CFDataGetBytePtr(data) else {
            return 0
        }
        
        var sharpness: Double = 0
        var pixelCount = 0
        
        // 采样部分像素计算梯度
        let step = 4
        for y in stride(from: 0, to: height - step, by: step) {
            for x in stride(from: 0, to: width - step, by: step) {
                let idx1 = y * bytesPerRow + x * 4
                let idx2 = (y + step) * bytesPerRow + (x + step) * 4
                
                if idx1 < CFDataGetLength(data) && idx2 < CFDataGetLength(data) {
                    let gray1 = Double(pixelData[idx1]) * 0.299 + Double(pixelData[idx1 + 1]) * 0.587 + Double(pixelData[idx1 + 2]) * 0.114
                    let gray2 = Double(pixelData[idx2]) * 0.299 + Double(pixelData[idx2 + 1]) * 0.587 + Double(pixelData[idx2 + 2]) * 0.114
                    
                    sharpness += abs(gray1 - gray2)
                    pixelCount += 1
                }
            }
        }
        
        return pixelCount > 0 ? sharpness / Double(pixelCount) : 0
    }
    
    // MARK: - 文件操作
    
    /// 删除视频文件
    /// - Parameter videoPath: 视频文件路径
    func deleteVideo(at videoPath: String) {
        let fileURL = resolvedVideoURL(for: videoPath)
        try? fileManager.removeItem(at: fileURL)
        
        // 同时删除对应的缩略图（如果存在）
        let fileName = fileURL.deletingPathExtension().lastPathComponent
        let thumbnailURL = thumbnailsDirectory.appendingPathComponent("\(fileName).jpg")
        try? fileManager.removeItem(at: thumbnailURL)
    }

    /// 删除视频及明确关联的缩略图
    func deleteVideo(_ video: VideoAttachment) {
        deleteVideo(at: video.localURL)

        if let thumbnailPath = video.thumbnailURL {
            try? fileManager.removeItem(at: resolvedThumbnailURL(for: thumbnailPath))
        }
    }
    
    /// 获取视频文件大小（MB）
    /// - Parameter videoPath: 视频文件路径
    /// - Returns: 文件大小（MB）
    func getVideoFileSize(videoPath: String) -> Double? {
        let fileURL = resolvedVideoURL(for: videoPath)
        
        do {
            let attributes = try fileManager.attributesOfItem(atPath: fileURL.path)
            let sizeInBytes = attributes[.size] as? Double
            return sizeInBytes.map { $0 / (1024 * 1024) } // 转换为 MB
        } catch {
            print("获取文件大小失败: \(error)")
            return nil
        }
    }
    
    /// 检查视频文件是否存在
    /// - Parameter videoPath: 视频文件路径
    /// - Returns: 是否存在
    func videoExists(at videoPath: String) -> Bool {
        return fileManager.fileExists(atPath: resolvedVideoURL(for: videoPath).path)
    }

    func resolvedVideoURL(for storedPath: String) -> URL {
        StoragePathResolver.resolvedURL(for: storedPath, baseDirectory: videosDirectory)
    }

    func resolvedThumbnailURL(for storedPath: String) -> URL {
        StoragePathResolver.resolvedURL(for: storedPath, baseDirectory: thumbnailsDirectory)
    }
    
    /// 获取所有视频文件的总大小（MB）
    func getTotalVideosSize() -> Double {
        let contents = try? fileManager.contentsOfDirectory(at: videosDirectory, includingPropertiesForKeys: nil)
        
        guard let files = contents else { return 0 }
        
        var totalSize: Double = 0
        for fileURL in files {
            if let size = getVideoFileSize(videoPath: fileURL.path) {
                totalSize += size
            }
        }
        
        return totalSize
    }
    
    // MARK: - 清空
    
    /// 清空所有视频文件
    func clearAllVideos() {
        try? fileManager.removeItem(at: videosDirectory)
        try? fileManager.removeItem(at: thumbnailsDirectory)
        
        // 重新创建目录
        _ = videosDirectory
        _ = thumbnailsDirectory
    }
}
