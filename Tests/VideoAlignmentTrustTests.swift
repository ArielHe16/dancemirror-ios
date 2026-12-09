import Foundation

let policy = try read("dancemirror/Core/Utilities/VideoAlignmentPolicy.swift")
let alignmentService = try read("dancemirror/Core/Services/AudioAlignmentService.swift")
let aiService = try read("dancemirror/Core/Services/AIAnalysisService.swift")
let summary = try read("dancemirror/Features/Timeline/Views/AIAnalysisSummary.swift")
let comparison = try read("dancemirror/Features/Timeline/Views/VideoComparisonView.swift")

try expect(
    policy.contains("struct VideoAlignmentPolicy"),
    "alignment trust policy should live in a shared utility"
)
try expect(
    policy.contains("static let maximumTrustedOffset: Double = 15.0"),
    "alignment trust policy should reject implausible offsets beyond the dance recording window"
)
try expect(
    policy.contains("abs(offset) <= maximumTrustedOffset"),
    "only offsets within plus/minus 15 seconds should be trusted automatically"
)
try expect(
    policy.contains("static func trustedOffset(_ offset: Double) -> Double"),
    "alignment trust policy should expose a reusable offset sanitizer"
)
try expect(
    policy.contains("nonisolated static func trustedOffset(_ offset: Double) -> Double"),
    "alignment trust policy should be callable from non-MainActor analysis code"
)
try expect(
    !policy.contains("audioToVisualAlignmentCompensation"),
    "alignment policy should not apply a global audio-to-visual offset that regresses already aligned videos"
)
try expect(
    policy.contains("isTrusted(offset: offset) ? offset : 0"),
    "implausible offsets should fall back to zero instead of driving sync"
)

try expect(
    alignmentService.contains("private let maxSearchSeconds: Double = VideoAlignmentPolicy.maximumTrustedOffset"),
    "audio alignment should search only the plausible plus/minus 15 second window"
)
try expect(
    !alignmentService.contains("visualAlignedOffset"),
    "audio alignment should return its measured fine-search offset without global calibration"
)
try expect(
    alignmentService.contains("nonisolated var descriptionText: String"),
    "audio alignment result description should be a nonisolated pure computed value"
)
try expect(
    !alignmentService.contains("private let maxSearchSeconds: Double = 120.0"),
    "audio alignment should not globally search long teacher videos for repeated false matches"
)

try expect(
    aiService.contains("let rawAlignmentOffset = alignResult?.offsetSeconds ?? 0.0"),
    "AI analysis should keep the raw audio alignment offset separate"
)
try expect(
    aiService.contains("VideoAlignmentPolicy.trustedOffset(rawAlignmentOffset)"),
    "AI analysis should persist reasonable offsets without using confidence to zero them out"
)

try expect(
    comparison.contains("let rawOffset = alignmentOffset ?? 0"),
    "comparison preview should read the cached raw offset before applying policy"
)
try expect(
    comparison.contains("let trustedOffset = VideoAlignmentPolicy.trustedOffset(rawOffset)"),
    "comparison preview should sanitize only implausible cached offsets"
)
try expect(
    comparison.contains("_currentOffset      = State(initialValue: trustedOffset)"),
    "comparison preview should initialize playback with the trusted offset"
)
try expect(
    comparison.contains("音频分析结果超出合理范围，未自动同步，请手动调整"),
    "comparison preview should explain when an implausible cached offset is ignored"
)
try expect(
    comparison.contains("置信度较低，可手动微调"),
    "comparison preview should keep reasonable low-confidence offsets applied while inviting manual adjustment"
)
try expect(
    summary.contains("onRestartAlignment:"),
    "completed AI analysis should pass manual re-alignment into the video alignment panel"
)
try expect(
    summary.contains("viewModel.restartAnalysis(context: modelContext)"),
    "manual re-alignment should restart analysis through the view model"
)
try expect(
    comparison.contains("重新自动对齐"),
    "video alignment panel should expose re-alignment as a secondary action"
)
try expect(
    !summary.contains("Label(\"重新 AI 对齐\""),
    "manual re-alignment should not sit above the video as a competing primary action"
)
try expect(
    summary.contains("func restartAnalysis(context: ModelContext)"),
    "view model should provide an explicit restart method for stale cached analysis"
)
try expect(
    summary.contains("analysis?.resetForReanalysis()"),
    "restarting analysis should clear stale offset and key frames before re-running"
)

print("VideoAlignmentTrustTests passed")

private func read(_ path: String) throws -> String {
    let url = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(path)
    return try String(contentsOf: url, encoding: .utf8)
}

private func expect(_ condition: Bool, _ message: String) throws {
    if !condition {
        throw TestFailure(message)
    }
}

private struct TestFailure: Error, CustomStringConvertible {
    let description: String

    init(_ description: String) {
        self.description = description
    }
}
