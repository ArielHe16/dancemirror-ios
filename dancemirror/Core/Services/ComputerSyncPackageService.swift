//
//  ComputerSyncPackageService.swift
//  DanceMirror
//
//  Creates Finder-friendly computer sync packages.
//

import Foundation
import SwiftData

struct ComputerSyncExportResult: Sendable {
    let packageDirectoryURL: URL
    let shareArchiveURL: URL
    let restoreArchiveURL: URL
    let summary: ComputerSyncPackageSummary
    let warnings: [String]
}

struct ComputerSyncPackageSummary: Identifiable, Sendable {
    var id: String { packageDirectoryURL.path }
    let packageName: String
    let packageDirectoryURL: URL
    let restoreArchiveURL: URL
    let createdAt: Date
    let recordCount: Int
    let videoCount: Int
    let totalSizeBytes: Int64
    let warnings: [String]
}

struct ComputerSyncVideo: Codable, Sendable {
    let id: UUID
    let type: String
    let displayName: String
    let isAIComparisonTarget: Bool
    let fileName: String
    let originalStoredPath: String
}

actor ComputerSyncPackageService {
    static let shared = ComputerSyncPackageService()

    private let fileManager = FileManager.default

    private init() {}

    func createPackage(records: [TrainingRecord], context: ModelContext) async throws -> ComputerSyncExportResult {
        guard !records.isEmpty else {
            throw ComputerSyncExportError.noRecords
        }

        let createdAt = Date()
        let timestamp = Self.timestampFormatter.string(from: createdAt)
        let packageName = "DanceMirror Sync \(timestamp)"
        let documentsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let packageDirectoryURL = documentsURL.appendingPathComponent(packageName, isDirectory: true)
        let restoreDirectoryURL = packageDirectoryURL.appendingPathComponent("Restore", isDirectory: true)
        let libraryDirectoryURL = packageDirectoryURL.appendingPathComponent("Library", isDirectory: true)
        let restoreArchiveURL = restoreDirectoryURL.appendingPathComponent("DanceMirror-restore-\(timestamp).zip")

        if fileManager.fileExists(atPath: packageDirectoryURL.path) {
            try fileManager.removeItem(at: packageDirectoryURL)
        }

        try fileManager.createDirectory(at: restoreDirectoryURL, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: libraryDirectoryURL, withIntermediateDirectories: true)

        guard let existingRestoreArchiveURL = await VideoImportExportService.shared.exportRecords(records, context: context) else {
            throw ComputerSyncExportError.restoreArchiveFailed
        }
        try fileManager.copyItem(at: existingRestoreArchiveURL, to: restoreArchiveURL)

        let libraryResult = try writeBrowsableLibrary(for: records, to: libraryDirectoryURL)
        let restoreArchiveSize = fileSize(at: restoreArchiveURL)
        let warnings = libraryResult.warnings
        try writeReadme(to: packageDirectoryURL, packageName: packageName, warnings: warnings)
        let summary = ComputerSyncPackageSummary(
            packageName: packageName,
            packageDirectoryURL: packageDirectoryURL,
            restoreArchiveURL: restoreArchiveURL,
            createdAt: createdAt,
            recordCount: records.count,
            videoCount: libraryResult.videoCount,
            totalSizeBytes: restoreArchiveSize + libraryResult.totalSizeBytes,
            warnings: warnings
        )
        try writeSummary(summary, to: packageDirectoryURL)

        return ComputerSyncExportResult(
            packageDirectoryURL: packageDirectoryURL,
            shareArchiveURL: restoreArchiveURL,
            restoreArchiveURL: restoreArchiveURL,
            summary: summary,
            warnings: warnings
        )
    }

    func listExistingPackages() async -> [ComputerSyncPackageSummary] {
        let documentsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        guard let packageURLs = try? fileManager.contentsOfDirectory(
            at: documentsURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        return packageURLs.compactMap { packageURL in
            guard packageURL.lastPathComponent.hasPrefix("DanceMirror Sync ") else { return nil }
            let values = try? packageURL.resourceValues(forKeys: [.isDirectoryKey])
            guard values?.isDirectory == true else { return nil }
            return readSummary(from: packageURL) ?? inferSummary(from: packageURL)
        }
        .sorted { $0.createdAt > $1.createdAt }
    }

    func deletePackage(_ summary: ComputerSyncPackageSummary) async throws {
        let documentsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .standardizedFileURL
        let packageURL = summary.packageDirectoryURL.standardizedFileURL

        guard packageURL.path.hasPrefix(documentsURL.path + "/"),
              packageURL.lastPathComponent.hasPrefix("DanceMirror Sync ") else {
            throw ComputerSyncExportError.invalidPackageDirectory
        }

        guard fileManager.fileExists(atPath: packageURL.path) else {
            return
        }

        try fileManager.removeItem(at: packageURL)
    }

    private func writeBrowsableLibrary(for records: [TrainingRecord], to libraryDirectoryURL: URL) throws -> (warnings: [String], videoCount: Int, totalSizeBytes: Int64) {
        let sortedRecords = records.sorted { $0.createdAt < $1.createdAt }
        var warnings: [String] = []
        var videoCount = 0
        var totalSizeBytes: Int64 = 0

        for record in sortedRecords {
            let styleFolder = sanitizedPathComponent(record.danceStyle)
            let dateFolder = Self.dayFormatter.string(from: record.createdAt)
            let recordDirectoryURL = libraryDirectoryURL
                .appendingPathComponent(styleFolder, isDirectory: true)
                .appendingPathComponent(dateFolder, isDirectory: true)
                .appendingPathComponent(record.id.uuidString, isDirectory: true)
            try fileManager.createDirectory(at: recordDirectoryURL, withIntermediateDirectories: true)

            var exportedVideos: [ComputerSyncVideo] = []
            let videos = record.videos.sorted { lhs, rhs in
                if lhs.videoType.rawValue == rhs.videoType.rawValue {
                    return lhs.createdAt < rhs.createdAt
                }
                return lhs.videoType.rawValue < rhs.videoType.rawValue
            }

            for video in videos {
                let sourceURL = video.fileURL
                guard fileManager.fileExists(atPath: sourceURL.path) else {
                    warnings.append("部分视频文件缺失：\(record.danceStyle) \(dateFolder) 的 \(video.videoType.displayName)")
                    continue
                }

                let time = Self.timeFormatter.string(from: video.createdAt)
                let fileName = "\(video.videoType.rawValue)-\(time)-\(video.id.uuidString.prefix(8)).mp4"
                let destinationURL = recordDirectoryURL.appendingPathComponent(fileName)
                try fileManager.copyItem(at: sourceURL, to: destinationURL)
                videoCount += 1
                totalSizeBytes += fileSize(at: destinationURL)
                exportedVideos.append(
                    ComputerSyncVideo(
                        id: video.id,
                        type: video.videoType.rawValue,
                        displayName: video.videoType.displayName,
                        isAIComparisonTarget: video.isAIComparisonTarget,
                        fileName: fileName,
                        originalStoredPath: video.localURL
                    )
                )
            }

            try writeManifest(
                record: record,
                videos: exportedVideos,
                to: recordDirectoryURL.appendingPathComponent("record.json")
            )
            totalSizeBytes += fileSize(at: recordDirectoryURL.appendingPathComponent("record.json"))
        }

        return (warnings, videoCount, totalSizeBytes)
    }

    private func writeManifest(record: TrainingRecord, videos: [ComputerSyncVideo], to url: URL) throws {
        let videoDictionaries = videos.map { video in
            [
                "id": video.id.uuidString,
                "type": video.type,
                "displayName": video.displayName,
                "isAIComparisonTarget": video.isAIComparisonTarget,
                "fileName": video.fileName,
                "originalStoredPath": video.originalStoredPath
            ]
        }

        var manifest: [String: Any] = [
            "id": record.id.uuidString,
            "danceStyle": record.danceStyle,
            "classDuration": record.classDuration,
            "createdAt": Self.isoFormatter.string(from: record.createdAt),
            "updatedAt": Self.isoFormatter.string(from: record.updatedAt),
            "videos": videoDictionaries
        ]
        if let note = record.note {
            manifest["note"] = note
        }
        if let keyFrameReflection = record.keyFrameReflection {
            manifest["keyFrameReflection"] = keyFrameReflection
        }

        let data = try JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: url, options: .atomic)
    }

    private func writeReadme(to packageDirectoryURL: URL, packageName: String, warnings: [String]) throws {
        var lines = [
            "\(packageName)",
            "",
            "这是 DanceMirror 电脑同步包。",
            "",
            "换手机恢复：请在新手机的 DanceMirror 中选择 Restore 文件夹里的 DanceMirror-restore-*.zip。",
            "可浏览视频库：Library 文件夹按舞种和日期整理，可直接在电脑上查看和归档舞蹈视频。",
            "分享面板只会发送恢复备份 zip；完整的 Library 视频库请连接电脑后从 Finder 或 Apple Devices 复制。",
            "",
            "请不要用 Library 文件夹恢复 App 数据；它是给电脑浏览和手动管理用的。"
        ]

        if !warnings.isEmpty {
            lines.append("")
            lines.append("导出提醒：")
            lines.append(contentsOf: warnings.map { "- \($0)" })
        }

        try lines.joined(separator: "\n")
            .appending("\n")
            .write(
                to: packageDirectoryURL.appendingPathComponent("README.txt"),
                atomically: true,
                encoding: .utf8
            )
    }

    private func writeSummary(_ summary: ComputerSyncPackageSummary, to packageDirectoryURL: URL) throws {
        let manifest: [String: Any] = [
            "packageName": summary.packageName,
            "packageDirectoryPath": summary.packageDirectoryURL.path,
            "restoreArchivePath": summary.restoreArchiveURL.path,
            "createdAt": Self.isoFormatter.string(from: summary.createdAt),
            "recordCount": summary.recordCount,
            "videoCount": summary.videoCount,
            "totalSizeBytes": summary.totalSizeBytes,
            "warnings": summary.warnings
        ]
        let data = try JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: packageDirectoryURL.appendingPathComponent("sync-summary.json"), options: .atomic)
    }

    private func readSummary(from packageDirectoryURL: URL) -> ComputerSyncPackageSummary? {
        let summaryURL = packageDirectoryURL.appendingPathComponent("sync-summary.json")
        guard let data = try? Data(contentsOf: summaryURL) else {
            return nil
        }
        guard let manifest = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let packageName = manifest["packageName"] as? String,
              let restoreArchivePath = manifest["restoreArchivePath"] as? String,
              let createdAtString = manifest["createdAt"] as? String,
              let createdAt = Self.isoFormatter.date(from: createdAtString),
              let recordCount = manifest["recordCount"] as? Int,
              let videoCount = manifest["videoCount"] as? Int else {
            return nil
        }
        let warnings = manifest["warnings"] as? [String] ?? []
        let totalSizeBytes = manifest["totalSizeBytes"] as? Int64
            ?? (manifest["totalSizeBytes"] as? Int).map(Int64.init)
            ?? 0

        return ComputerSyncPackageSummary(
            packageName: packageName,
            packageDirectoryURL: packageDirectoryURL,
            restoreArchiveURL: URL(fileURLWithPath: restoreArchivePath),
            createdAt: createdAt,
            recordCount: recordCount,
            videoCount: videoCount,
            totalSizeBytes: totalSizeBytes,
            warnings: warnings
        )
    }

    private func inferSummary(from packageDirectoryURL: URL) -> ComputerSyncPackageSummary? {
        let restoreDirectoryURL = packageDirectoryURL.appendingPathComponent("Restore", isDirectory: true)
        let restoreArchives = (try? fileManager.contentsOfDirectory(
            at: restoreDirectoryURL,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )) ?? []
        guard let restoreArchiveURL = restoreArchives.first(where: {
            $0.lastPathComponent.hasPrefix("DanceMirror-restore-") && $0.pathExtension == "zip"
        }) else {
            return nil
        }

        let libraryURL = packageDirectoryURL.appendingPathComponent("Library", isDirectory: true)
        let recordCount = countFiles(named: "record.json", under: libraryURL)
        let videoCount = countFiles(withExtensions: ["mp4", "mov", "m4v"], under: libraryURL)
        let createdAt = (try? packageDirectoryURL.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date()

        return ComputerSyncPackageSummary(
            packageName: packageDirectoryURL.lastPathComponent,
            packageDirectoryURL: packageDirectoryURL,
            restoreArchiveURL: restoreArchiveURL,
            createdAt: createdAt,
            recordCount: recordCount,
            videoCount: videoCount,
            totalSizeBytes: directorySize(at: packageDirectoryURL),
            warnings: []
        )
    }

    private func directorySize(at directoryURL: URL) -> Int64 {
        guard let enumerator = fileManager.enumerator(
            at: directoryURL,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }

        var size: Int64 = 0
        for case let fileURL as URL in enumerator {
            let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            if values?.isRegularFile == true {
                size += Int64(values?.fileSize ?? 0)
            }
        }
        return size
    }

    private func fileSize(at fileURL: URL) -> Int64 {
        let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey])
        return Int64(values?.fileSize ?? 0)
    }

    private func countFiles(named fileName: String, under directoryURL: URL) -> Int {
        guard let enumerator = fileManager.enumerator(
            at: directoryURL,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }

        var count = 0
        for case let fileURL as URL in enumerator where fileURL.lastPathComponent == fileName {
            count += 1
        }
        return count
    }

    private func countFiles(withExtensions extensions: Set<String>, under directoryURL: URL) -> Int {
        guard let enumerator = fileManager.enumerator(
            at: directoryURL,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }

        var count = 0
        for case let fileURL as URL in enumerator where extensions.contains(fileURL.pathExtension.lowercased()) {
            count += 1
        }
        return count
    }

    private func sanitizedPathComponent(_ value: String) -> String {
        let invalidCharacters = CharacterSet(charactersIn: "/\\?%*|\"<>:")
        let cleaned = value
            .components(separatedBy: invalidCharacters)
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "未分类" : cleaned
    }

    private static let timestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH-mm"
        return formatter
    }()

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH-mm"
        return formatter
    }()

    private static let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
}

enum ComputerSyncExportError: LocalizedError {
    case noRecords
    case restoreArchiveFailed
    case invalidPackageDirectory

    var errorDescription: String? {
        switch self {
        case .noRecords:
            return "还没有训练记录可以同步"
        case .restoreArchiveFailed:
            return "恢复备份生成失败"
        case .invalidPackageDirectory:
            return "同步包路径无效，无法删除"
        }
    }
}
