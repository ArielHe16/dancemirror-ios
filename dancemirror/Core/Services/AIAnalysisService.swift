//
//  AIAnalysisService.swift
//  DanceMirror
//
//  AI 分析服务（触发分析、状态管理、密集采样 + 姿态差异选帧）
//

import Foundation
import SwiftData
import UIKit
import AVFoundation
import Vision

actor AIAnalysisService {
    static let shared = AIAnalysisService()

    private init() {}

    // MARK: - 公开方法

    /// 触发 AI 分析
    func analyze(record: TrainingRecord, context: ModelContext) async {
        do {
            // 1. 验证是否有足够的视频
            let teacherVideos = record.videos.filter { $0.videoType == .teacher }
            let practiceVideos = record.videos.filter { $0.videoType == .practice }

            guard !teacherVideos.isEmpty && !practiceVideos.isEmpty else {
                print("⚠️ 需要至少一个老师视频和一个练习视频")
                if let analysis = record.aiAnalysisResult {
                    analysis.status = .failed
                    try context.save()
                }
                return
            }

            // 2. 创建或更新分析结果
            var analysis = record.aiAnalysisResult

            if analysis == nil {
                analysis = AIAnalysisResult(
                    status: .pending,
                    similarityScore: 0,
                    differenceScore: 0,
                    suggestions: [],
                    keyFrameDifferences: [],
                    skeletonOverlayURL: nil
                )
                record.aiAnalysisResult = analysis
            }

            // 3. 开始分析
            analysis?.status = .processing
            analysis?.progress = 0.1

            try context.save()

            // 4. 验证视频文件是否存在
            let teacherURL = teacherVideos[0].fileURL
            guard let selectedPracticeVideo = record.aiComparisonPracticeVideo else {
                print("⚠️ 未找到可用于 AI 对比的练习视频")
                analysis?.status = .failed
                analysis?.progress = 0.0
                try context.save()
                return
            }
            let practiceURL = selectedPracticeVideo.fileURL

            guard FileManager.default.fileExists(atPath: teacherURL.path),
                  FileManager.default.fileExists(atPath: practiceURL.path) else {
                print("⚠️ 视频文件不存在")
                analysis?.status = .failed
                analysis?.progress = 0.0
                try context.save()
                return
            }

            // 5. 音频节拍对齐
            analysis?.progress = 0.2
            try context.save()

            let alignResult = await AudioAlignmentService.shared.alignVideos(
                teacherVideoURL: teacherURL,
                practiceVideoURL: practiceURL
            )
            let rawAlignmentOffset = alignResult?.offsetSeconds ?? 0.0
            let alignmentConfidence = alignResult?.confidence ?? 0.0
            let alignmentOffset = VideoAlignmentPolicy.trustedOffset(rawAlignmentOffset)
            if rawAlignmentOffset != alignmentOffset {
                print("⚠️ 音频对齐结果超出合理范围，忽略 offset=\(String(format: "%.3f", rawAlignmentOffset))s confidence=\(String(format: "%.2f", alignmentConfidence))")
            }

            // 6. 提取关键帧（密集采样 + 姿态差异评分）
            analysis?.progress = 0.4
            try context.save()

            let result = await simulateAnalysis(
                alignmentOffset: alignmentOffset,
                teacherVideoURL: teacherURL,
                practiceVideoURL: practiceURL
            )

            // 7. 更新分析结果
            analysis?.status = .completed
            analysis?.progress = 1.0
            analysis?.similarityScore = result.similarityScore
            analysis?.differenceScore = result.differenceScore
            analysis?.suggestions = result.suggestions
            analysis?.keyFrameDifferences = result.keyFrameDifferences
            analysis?.skeletonOverlayURL = result.skeletonOverlayURL
            analysis?.alignmentOffset = alignmentOffset
            analysis?.alignmentConfidence = alignmentConfidence
            analysis?.analyzedAt = Date()

            try context.save()

        } catch {
            print("❌ AI 分析失败: \(error.localizedDescription)")
            if let analysis = record.aiAnalysisResult {
                analysis.status = .failed
                analysis.progress = 0.0
                try? context.save()
            }
        }
    }

    /// 使用用户手动确认的秒数，只重新生成关键帧对比，不重新跑音频对齐。
    func regenerateKeyFrames(
        record: TrainingRecord,
        alignmentOffset: Double,
        context: ModelContext
    ) async {
        do {
            guard let teacherVideo = record.videos.first(where: { $0.videoType == .teacher && !$0.localURL.isEmpty }),
                  let practiceVideo = record.aiComparisonPracticeVideo,
                  let analysis = record.aiAnalysisResult else {
                print("⚠️ 缺少重做关键帧对比所需的视频或分析结果")
                return
            }

            let teacherURL = teacherVideo.fileURL
            let practiceURL = practiceVideo.fileURL
            guard FileManager.default.fileExists(atPath: teacherURL.path),
                  FileManager.default.fileExists(atPath: practiceURL.path) else {
                print("⚠️ 重做关键帧对比失败：视频文件不存在")
                return
            }

            analysis.progress = 0.4
            try context.save()

            let keyFrames = await extractKeyFrames(
                alignmentOffset: alignmentOffset,
                teacherVideoURL: teacherURL,
                practiceVideoURL: practiceURL
            )

            analysis.keyFrameDifferences = keyFrames
            analysis.alignmentOffset = alignmentOffset
            analysis.status = .completed
            analysis.progress = 1.0
            analysis.analyzedAt = Date()
            record.updatedAt = Date()
            try context.save()
        } catch {
            print("❌ 重做关键帧对比失败: \(error.localizedDescription)")
        }
    }

    // MARK: - 私有方法

    /// 模拟 AI 分析过程
    private func simulateAnalysis(
        alignmentOffset: Double,
        teacherVideoURL: URL,
        practiceVideoURL: URL
    ) async -> AIAnalysisResult {
        try? await Task.sleep(for: .seconds(2))

        let similarityScore = Int.random(in: 60...85)
        let differenceScore = Int.random(in: 15...40)

        let suggestions = [
            "手臂抬高至头部高度，保持肘部微弯",
            "膝盖弯曲角度需增加约 15°，提升动作流畅度",
            "注意核心收紧，保持身体稳定性",
            "转身时重心转移要更迅速",
            "脚尖绷直，延伸腿部线条"
        ]

        let keyFrames = await extractKeyFrames(
            alignmentOffset: alignmentOffset,
            teacherVideoURL: teacherVideoURL,
            practiceVideoURL: practiceVideoURL
        )

        return AIAnalysisResult(
            status: .completed,
            similarityScore: similarityScore,
            differenceScore: differenceScore,
            suggestions: suggestions,
            keyFrameDifferences: keyFrames,
            skeletonOverlayURL: nil
        )
    }

    // MARK: - 密集采样 + 姿态差异评分

    private struct ScoredCandidate {
        let timestamp: Double
        let score: Double
        let detected: Bool
        let teacherPath: String?
        let practicePath: String?
    }

    /// 密集采样后用 Vision 姿态差异评分，筛选出动作差异最大的关键帧
    private func extractKeyFrames(
        alignmentOffset: Double,
        teacherVideoURL: URL,
        practiceVideoURL: URL
    ) async -> [KeyFrameDifference] {

        // 1. 获取老师视频实际时长
        let duration = await loadVideoDuration(from: teacherVideoURL)

        // 2. 密集采样：每 2 秒一帧，最多 30 个候选帧（跳过片头片尾 5%）
        let startTime     = max(0.5, duration * 0.05)
        let endTime       = min(duration - 0.5, duration * 0.92)
        let candidateCount = min(30, max(5, Int((endTime - startTime) / 2.0) + 1))
        let step          = candidateCount > 1 ? (endTime - startTime) / Double(candidateCount - 1) : 0
        let timestamps    = (0..<candidateCount).map { startTime + step * Double($0) }

        print("🎬 密集采样: 时长=\(String(format:"%.1f",duration))s, 候选帧=\(candidateCount)")

        // 3. 构建帧生成器（最长边限制 720px，节省内存）
        let teacherGen  = makeFrameGenerator(for: teacherVideoURL)
        let practiceGen = makeFrameGenerator(for: practiceVideoURL)

        // 4. 逐帧提取 → Vision 姿态差异评分 → 保存 JPEG
        var candidates: [ScoredCandidate] = []
        var anyDetected = false

        for t in timestamps {
            let pt = max(0, t + alignmentOffset)

            let tCG = try? await teacherGen.image(at: CMTime(seconds: t,  preferredTimescale: 600)).image
            let pCG = try? await practiceGen.image(at: CMTime(seconds: pt, preferredTimescale: 600)).image

            var diff = PoseDiffResult(score: 0, detected: false)
            if let ti = tCG, let pi = pCG {
                diff = computePoseDifference(teacher: ti, practice: pi)
            }
            if diff.detected { anyDetected = true }

            let tPath = tCG.flatMap { saveFrameImage($0, timestamp: t,  type: "teacher") }
            let pPath = pCG.flatMap { saveFrameImage($0, timestamp: pt, type: "practice") }

            candidates.append(ScoredCandidate(
                timestamp: t,
                score: diff.score,
                detected: diff.detected,
                teacherPath: tPath,
                practicePath: pPath
            ))
        }

        // 5. 确定目标帧数（每 4 秒约 1 帧，5~10 帧）
        let targetCount = max(5, min(10, Int(duration / 4.0)))

        // 6. 选帧策略
        let selectedSet: Set<Int>
        if anyDetected {
            // 有姿态检测：取差异最大的帧，相邻间隔 ≥ 3s
            selectedSet = selectTopIndices(from: candidates, count: targetCount, minGap: 3.0)
            print("✅ 姿态差异选帧: \(selectedSet.count) 帧（已检测到姿态）")
        } else {
            // 回退：均匀采样
            let s = Double(candidates.count - 1) / Double(max(1, targetCount - 1))
            selectedSet = Set((0..<min(targetCount, candidates.count)).map {
                min(candidates.count - 1, Int((s * Double($0)).rounded()))
            })
            print("⚠️ 未检测到人体姿态，回退均匀采样: \(selectedSet.count) 帧")
        }

        // 7. 删除未被选中的临时帧文件，节省存储空间
        for (idx, c) in candidates.enumerated() where !selectedSet.contains(idx) {
            if let p = c.teacherPath  { try? FileManager.default.removeItem(at: VideoService.shared.resolvedThumbnailURL(for: p)) }
            if let p = c.practicePath { try? FileManager.default.removeItem(at: VideoService.shared.resolvedThumbnailURL(for: p)) }
        }

        // 8. 按时间顺序构建 KeyFrameDifference 输出
        return selectedSet.sorted().map { idx in
            let c = candidates[idx]
            let differences = [
                DifferencePoint(
                    joint: "左手臂",
                    angle: Double.random(in: 5...20),
                    description: "手臂角度偏差",
                    x: 0.3, y: 0.4
                ),
                DifferencePoint(
                    joint: "右膝盖",
                    angle: Double.random(in: 10...30),
                    description: "膝盖弯曲度不足",
                    x: 0.6, y: 0.7
                )
            ]
            return KeyFrameDifference(
                id: UUID(),
                timestamp: c.timestamp,
                teacherFrameURL: c.teacherPath,
                practiceFrameURL: c.practicePath,
                differences: differences,
                suggestions: ["手臂抬高至头部高度", "增加膝盖弯曲角度"]
            )
        }
    }

    // MARK: - Vision 姿态差异评分

    private struct PoseDiffResult {
        let score: Double
        let detected: Bool
    }

    /// 对两帧图像运行 VNDetectHumanBodyPoseRequest，返回关节点均距差异分
    private func computePoseDifference(teacher: CGImage, practice: CGImage) -> PoseDiffResult {
        do {
            let tReq = VNDetectHumanBodyPoseRequest()
            let pReq = VNDetectHumanBodyPoseRequest()

            try VNImageRequestHandler(cgImage: teacher,  options: [:]).perform([tReq])
            try VNImageRequestHandler(cgImage: practice, options: [:]).perform([pReq])

            guard let tObs = tReq.results?.first,
                  let pObs = pReq.results?.first else {
                return PoseDiffResult(score: 0, detected: false)
            }

            let tPts = try tObs.recognizedPoints(.all)
            let pPts = try pObs.recognizedPoints(.all)

            var total = 0.0
            var count = 0

            for (key, tp) in tPts {
                guard tp.confidence > 0.3,
                      let pp = pPts[key],
                      pp.confidence > 0.3 else { continue }
                let dx = tp.location.x - pp.location.x
                let dy = tp.location.y - pp.location.y
                total += sqrt(dx * dx + dy * dy)
                count += 1
            }

            return count > 0
                ? PoseDiffResult(score: total / Double(count), detected: true)
                : PoseDiffResult(score: 0, detected: false)
        } catch {
            return PoseDiffResult(score: 0, detected: false)
        }
    }

    // MARK: - 选帧辅助

    /// 选出得分最高且相邻时间间隔 ≥ minGap 的 count 帧索引
    private func selectTopIndices(
        from candidates: [ScoredCandidate],
        count: Int,
        minGap: Double
    ) -> Set<Int> {
        let sorted = candidates.enumerated().sorted { $0.element.score > $1.element.score }
        var selected: [Int] = []
        var times: [Double] = []

        for (idx, c) in sorted {
            let tooClose = times.contains { abs($0 - c.timestamp) < minGap }
            if !tooClose {
                selected.append(idx)
                times.append(c.timestamp)
                if selected.count >= count { break }
            }
        }

        // 不足目标帧数时，忽略间隔约束补充剩余帧
        if selected.count < count {
            for (idx, _) in sorted where !selected.contains(idx) {
                selected.append(idx)
                if selected.count >= count { break }
            }
        }

        return Set(selected)
    }

    // MARK: - 工具方法

    private func loadVideoDuration(from url: URL) async -> Double {
        let asset = AVURLAsset(url: url)
        do {
            let d = try await asset.load(.duration)
            return (d.isValid && !d.isIndefinite && d.seconds > 1) ? d.seconds : 30.0
        } catch {
            return 30.0
        }
    }

    private func makeFrameGenerator(for url: URL) -> AVAssetImageGenerator {
        let gen = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        gen.appliesPreferredTrackTransform = true
        gen.requestedTimeToleranceBefore = CMTime(seconds: 0.5, preferredTimescale: 600)
        gen.requestedTimeToleranceAfter  = CMTime(seconds: 0.5, preferredTimescale: 600)
        gen.maximumSize = CGSize(width: 720, height: 720) // 限制最长边，控制内存占用
        return gen
    }

    /// 将 CGImage 压缩为 JPEG 并写入缩略图目录，返回文件路径
    private func saveFrameImage(_ cgImage: CGImage, timestamp: Double, type: String) -> String? {
        let url = keyFramesDirectory
            .appendingPathComponent("kf_\(type)_\(Int(timestamp * 1000))_\(UUID().uuidString.prefix(8)).jpg")
        guard let data = UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.8) else { return nil }
        try? data.write(to: url)
        return StoragePathResolver.storedPath(for: url, baseDirectory: keyFramesDirectory)
    }

    /// 关键帧缓存目录（不依赖 MainActor 隔离的 VideoService）
    private var keyFramesDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let url  = docs.appendingPathComponent(AppConstants.thumbnailsDirectory)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
