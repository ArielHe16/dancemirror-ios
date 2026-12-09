import Foundation

let videoModel = try read("dancemirror/Core/Models/VideoAttachment.swift")
try expect(
    videoModel.contains("var isAIComparisonTarget: Bool"),
    "VideoAttachment should persist whether this practice video is the AI comparison target"
)

let recordModel = try read("dancemirror/Core/Models/TrainingRecord.swift")
try expect(
    recordModel.contains("var aiComparisonPracticeVideo: VideoAttachment?"),
    "TrainingRecord should expose one canonical practice video for AI comparison"
)
try expect(
    recordModel.contains("func setAIComparisonPracticeVideo(_ selectedVideo: VideoAttachment)"),
    "TrainingRecord should provide a single method for switching the AI comparison practice video"
)
try expect(
    recordModel.contains("video.isAIComparisonTarget = (video.id == selectedVideo.id)"),
    "Switching the AI comparison practice video should clear the flag from the other practice videos"
)

let analysisModel = try read("dancemirror/Core/Models/AIAnalysisResult.swift")
try expect(
    analysisModel.contains("func resetForReanalysis()"),
    "Changing the AI comparison target should have a way to reset stale analysis output"
)

let publishStep = try read("dancemirror/Features/Publish/Views/Step2VideoUpload.swift")
try expect(
    publishStep.contains("isAIComparisonTarget: video.isAIComparisonTarget"),
    "Publish video rows should show which practice video will be used for AI comparison"
)
try expect(
    publishStep.contains("markAIComparisonTarget(video)"),
    "Publish video rows should let the user choose the AI comparison practice video"
)
try expect(
    publishStep.contains("ensureAIComparisonSelection()"),
    "Publish upload flow should automatically keep one practice video selected when possible"
)

let detail = try read("dancemirror/Features/Timeline/Views/RecordDetailView.swift")
try expect(
    detail.contains("record.setAIComparisonPracticeVideo(video)"),
    "Record detail editing should let the user manually switch the AI comparison practice video"
)
try expect(
    detail.contains("video.isAIComparisonTarget"),
    "Record detail video UI should visibly identify the selected AI comparison video"
)

let aiService = try read("dancemirror/Core/Services/AIAnalysisService.swift")
try expect(
    aiService.contains("record.aiComparisonPracticeVideo"),
    "AI analysis should use the selected practice video instead of the first uploaded practice video"
)
try expect(
    !aiService.contains("practiceVideos[0].fileURL"),
    "AI analysis should not directly use the first practice video"
)

let comparison = try read("dancemirror/Features/Timeline/Views/VideoComparisonView.swift")
try expect(
    comparison.contains("record.aiComparisonPracticeVideo"),
    "Video comparison preview and key-frame capture should use the selected practice video"
)
try expect(
    !comparison.contains("practice.first"),
    "Video comparison should not fall back to direct first-practice selection at the call site"
)

let importExport = try read("dancemirror/Core/Services/VideoImportExportService.swift")
try expect(
    importExport.contains("isAIComparisonTarget: video.isAIComparisonTarget"),
    "Export should preserve the selected AI comparison practice video"
)
try expect(
    importExport.contains("newVideo.isAIComparisonTarget = restoredTarget"),
    "Import should restore the selected AI comparison practice video"
)

print("AIComparisonTargetTests passed")

private func read(_ path: String) throws -> String {
    try String(contentsOf: URL(fileURLWithPath: path), encoding: .utf8)
}

private func expect(_ condition: Bool, _ message: String) throws {
    if !condition {
        throw TestFailure(message)
    }
}

private struct TestFailure: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}
