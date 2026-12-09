//
//  VideoImportExportService.swift
//  DanceMirror
//
//  视频导入导出服务（支持换手机场景）
//

import Foundation
import SwiftData
import UniformTypeIdentifiers
import PhotosUI

/// 视频导入导出服务
actor VideoImportExportService {
    static let shared = VideoImportExportService()
    
    private init() {}
    
    // MARK: - 导出功能
    
    /// 导出训练记录及视频
    /// - Parameters:
    ///   - records: 要导出的训练记录
    ///   - context: 数据库上下文
    /// - Returns: 导出文件的 URL
    func exportRecords(_ records: [TrainingRecord], context: ModelContext) async -> URL? {
        do {
            // 1. 创建临时导出目录
            let exportDir = FileManager.default.temporaryDirectory.appendingPathComponent("DanceMirror_Export_\(Date().timeIntervalSince1970)")
            try FileManager.default.createDirectory(at: exportDir, withIntermediateDirectories: true)
            
            // 2. 复制视频文件和缩略图
            var exportedVideos: [ExportedVideo] = []
            for record in records {
                for video in record.videos {
                    let sourceURL = video.fileURL
                    guard FileManager.default.fileExists(atPath: sourceURL.path) else {
                        print("⚠️ 视频文件不存在，跳过导出: \(sourceURL.path)")
                        continue
                    }

                    let fileName = "\(video.id.uuidString).mp4"
                    let destURL = exportDir.appendingPathComponent("videos/\(fileName)")
                    
                    try FileManager.default.createDirectory(at: destURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try FileManager.default.copyItem(at: sourceURL, to: destURL)

                    let thumbnailFileName = try copyThumbnailIfNeeded(video.thumbnailFileURL, to: exportDir)
                    
                    exportedVideos.append(ExportedVideo(
                        originalId: video.id,
                        fileName: fileName,
                        videoType: video.videoType.rawValue,
                        isAIComparisonTarget: video.isAIComparisonTarget,
                        thumbnailFileName: thumbnailFileName,
                        thumbnailURL: thumbnailFileName
                    ))
                }
            }
            
            // 3. 创建元数据文件
            let metadata = ExportMetadata(
                exportDate: Date(),
                appVersion: "1.0.0",
                records: records.map { record in
                    ExportedRecord(
                        id: record.id,
                        danceStyle: record.danceStyle,
                        classDuration: record.classDuration,
                        note: record.note,
                        createdAt: record.createdAt,
                        updatedAt: record.updatedAt,
                        videos: exportedVideos.filter { video in
                            record.videos.contains { $0.id == video.originalId }
                        },
                        aiAnalysis: try? exportAIAnalysis(record.aiAnalysisResult, to: exportDir)
                    )
                }
            )
            
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let metadataData = try encoder.encode(metadata)
            let metadataURL = exportDir.appendingPathComponent("metadata.json")
            try metadataData.write(to: metadataURL)
            
            // 4. 打包为 zip
            let zipURL = exportDir.appendingPathExtension("zip")
            try LocalZipArchive.createArchive(from: exportDir, to: zipURL)
            
            print("✅ 导出成功: \(zipURL.path)")
            return zipURL
            
        } catch {
            print("❌ 导出失败: \(error)")
            return nil
        }
    }
    
    // MARK: - 导入功能
    
    /// 导入训练记录及视频
    /// - Parameters:
    ///   - zipURL: zip 文件 URL
    ///   - context: 数据库上下文
    /// - Returns: 导入的记录数量
    func importRecords(from zipURL: URL, context: ModelContext) async -> Int {
        do {
            let shouldStopAccessing = zipURL.startAccessingSecurityScopedResource()
            defer {
                if shouldStopAccessing {
                    zipURL.stopAccessingSecurityScopedResource()
                }
            }

            // 1. 解压 zip 文件
            let importDir = FileManager.default.temporaryDirectory.appendingPathComponent("DanceMirror_Import_\(Date().timeIntervalSince1970)")
            try LocalZipArchive.extractArchive(from: zipURL, to: importDir)
            
            // 2. 读取元数据
            let metadataURL = importDir.appendingPathComponent("metadata.json")
            let metadataData = try Data(contentsOf: metadataURL)
            
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let metadata = try decoder.decode(ExportMetadata.self, from: metadataData)
            
            // 3. 导入视频文件
            var videoFileMapping: [UUID: String] = [:] // originalId -> new localURL
            for recordData in metadata.records {
                for videoData in recordData.videos {
                    let sourceURL = importDir.appendingPathComponent("videos/\(videoData.fileName)")
                    let fileName = "\(UUID().uuidString).mp4"
                    let destURL = VideoService.shared.videosDirectory.appendingPathComponent(fileName)
                    
                    try FileManager.default.copyItem(at: sourceURL, to: destURL)
                    videoFileMapping[videoData.originalId] = StoragePathResolver.storedPath(
                        for: destURL,
                        baseDirectory: VideoService.shared.videosDirectory
                    )
                }
            }

            let importedThumbnails = try importThumbnails(from: importDir)
            
            // 4. 创建训练记录
            var importedCount = 0
            for recordData in metadata.records {
                // 检查是否已存在
                let descriptor = FetchDescriptor<TrainingRecord>(
                    predicate: #Predicate<TrainingRecord> { $0.id == recordData.id }
                )
                let existingRecords = try context.fetch(descriptor)
                
                if existingRecords.isEmpty {
                    // 创建新记录
                    let newRecord = TrainingRecord(
                        danceStyle: recordData.danceStyle,
                        classDuration: recordData.classDuration,
                        note: recordData.note
                    )
                    newRecord.id = recordData.id
                    newRecord.createdAt = recordData.createdAt
                    newRecord.updatedAt = recordData.updatedAt ?? recordData.createdAt
                    
                    // 添加视频
                    for videoData in recordData.videos {
                        if let filePath = videoFileMapping[videoData.originalId] {
                            let newVideo = VideoAttachment(
                                localURL: filePath,
                                videoType: VideoAttachment.VideoType(rawValue: videoData.videoType) ?? .practice,
                                thumbnailURL: importedThumbnails[videoData.thumbnailFileName ?? videoData.thumbnailURL ?? ""]
                            )
                            let restoredTarget = videoData.isAIComparisonTarget ?? false
                            newVideo.isAIComparisonTarget = restoredTarget
                            newRecord.addVideo(newVideo)
                        }
                    }

                    if let analysisData = recordData.aiAnalysis {
                        let analysis = AIAnalysisResult(
                            status: AIAnalysisResult.AnalysisStatus(rawValue: analysisData.status) ?? .pending,
                            similarityScore: analysisData.similarityScore,
                            differenceScore: analysisData.differenceScore,
                            suggestions: analysisData.suggestions,
                            keyFrameDifferences: analysisData.keyFrameDifferences,
                            skeletonOverlayURL: importedThumbnails[analysisData.skeletonOverlayURL ?? ""] ?? analysisData.skeletonOverlayURL,
                            alignmentOffset: analysisData.alignmentOffset
                        )
                        analysis.id = analysisData.id
                        analysis.progress = analysisData.progress
                        analysis.alignmentConfidence = analysisData.alignmentConfidence
                        analysis.analyzedAt = analysisData.analyzedAt
                        newRecord.setAIAnalysisResult(analysis)
                    }
                    
                    context.insert(newRecord)
                    importedCount += 1
                }
            }
            
            // 5. 保存
            try context.save()
            
            // 6. 清理临时文件
            try? FileManager.default.removeItem(at: importDir)
            
            print("✅ 导入成功: \(importedCount) 条记录")
            return importedCount
            
        } catch {
            print("❌ 导入失败: \(error)")
            return 0
        }
    }
    
    // MARK: - 私有方法

    private func copyThumbnailIfNeeded(_ sourceURL: URL?, to exportDir: URL) throws -> String? {
        guard let sourceURL,
              FileManager.default.fileExists(atPath: sourceURL.path) else {
            return nil
        }

        let fileName = sourceURL.lastPathComponent
        let destURL = exportDir.appendingPathComponent("thumbnails/\(fileName)")
        try FileManager.default.createDirectory(at: destURL.deletingLastPathComponent(), withIntermediateDirectories: true)

        if !FileManager.default.fileExists(atPath: destURL.path) {
            try FileManager.default.copyItem(at: sourceURL, to: destURL)
        }
        return fileName
    }

    private func exportAIAnalysis(_ analysis: AIAnalysisResult?, to exportDir: URL) throws -> ExportedAIAnalysis? {
        guard let analysis else { return nil }

        let keyFrames = try analysis.keyFrameDifferences.map { frame in
            var teacherFrameURL = frame.teacherFrameURL
            if let source = teacherFrameURL {
                teacherFrameURL = try copyThumbnailIfNeeded(
                    VideoService.shared.resolvedThumbnailURL(for: source),
                    to: exportDir
                )
            }

            var practiceFrameURL = frame.practiceFrameURL
            if let source = practiceFrameURL {
                practiceFrameURL = try copyThumbnailIfNeeded(
                    VideoService.shared.resolvedThumbnailURL(for: source),
                    to: exportDir
                )
            }

            return KeyFrameDifference(
                id: frame.id,
                timestamp: frame.timestamp,
                teacherFrameURL: teacherFrameURL,
                practiceFrameURL: practiceFrameURL,
                differences: frame.differences,
                suggestions: frame.suggestions,
                note: frame.note
            )
        }

        let skeletonOverlayURL: String?
        if let source = analysis.skeletonOverlayURL {
            skeletonOverlayURL = try copyThumbnailIfNeeded(
                VideoService.shared.resolvedThumbnailURL(for: source),
                to: exportDir
            )
        } else {
            skeletonOverlayURL = nil
        }

        return ExportedAIAnalysis(
            id: analysis.id,
            status: analysis.status.rawValue,
            progress: analysis.progress,
            similarityScore: analysis.similarityScore,
            differenceScore: analysis.differenceScore,
            suggestions: analysis.suggestions,
            keyFrameDifferences: keyFrames,
            skeletonOverlayURL: skeletonOverlayURL,
            alignmentOffset: analysis.alignmentOffset,
            alignmentConfidence: analysis.alignmentConfidence,
            analyzedAt: analysis.analyzedAt
        )
    }

    private func importThumbnails(from importDir: URL) throws -> [String: String] {
        let sourceDir = importDir.appendingPathComponent("thumbnails", isDirectory: true)
        guard FileManager.default.fileExists(atPath: sourceDir.path) else {
            return [:]
        }

        let files = try FileManager.default.contentsOfDirectory(
            at: sourceDir,
            includingPropertiesForKeys: nil
        )
        var mapping: [String: String] = [:]

        for sourceURL in files {
            let destURL = VideoService.shared.thumbnailsDirectory.appendingPathComponent(sourceURL.lastPathComponent)
            if FileManager.default.fileExists(atPath: destURL.path) {
                try FileManager.default.removeItem(at: destURL)
            }
            try FileManager.default.copyItem(at: sourceURL, to: destURL)
            mapping[sourceURL.lastPathComponent] = StoragePathResolver.storedPath(
                for: destURL,
                baseDirectory: VideoService.shared.thumbnailsDirectory
            )
        }

        return mapping
    }
}

// MARK: - 数据模型

struct ExportMetadata: Codable, Sendable {
    let exportDate: Date
    let appVersion: String
    let records: [ExportedRecord]
}

struct ExportedRecord: Codable, Sendable {
    let id: UUID
    let danceStyle: String
    let classDuration: String
    let note: String?
    let createdAt: Date
    let updatedAt: Date?
    let videos: [ExportedVideo]
    let aiAnalysis: ExportedAIAnalysis?
}

struct ExportedVideo: Codable, Sendable {
    let originalId: UUID
    let fileName: String
    let videoType: String
    let isAIComparisonTarget: Bool?
    let thumbnailFileName: String?
    let thumbnailURL: String?
}

struct ExportedAIAnalysis: Codable, Sendable {
    let id: UUID
    let status: String
    let progress: Double
    let similarityScore: Int
    let differenceScore: Int
    let suggestions: [String]
    let keyFrameDifferences: [KeyFrameDifference]
    let skeletonOverlayURL: String?
    let alignmentOffset: Double
    let alignmentConfidence: Double
    let analyzedAt: Date?
}
