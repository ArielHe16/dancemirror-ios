import Foundation

let comparison = try read("dancemirror/Features/Timeline/Views/VideoComparisonView.swift")
let aiService = try read("dancemirror/Core/Services/AIAnalysisService.swift")

try expect(
    comparison.contains("应用微调并重做关键帧"),
    "manual alignment controls should expose an apply action that regenerates key-frame comparison"
)
try expect(
    comparison.contains("@State private var isAdjustmentExpanded"),
    "manual alignment controls should be collapsed by default and expandable on demand"
)
try expect(
    comparison.contains("Label(isAdjustmentExpanded ? \"收起微调\" : \"手动微调\""),
    "manual adjustment should use a clear expand/collapse control"
)
try expect(
    comparison.contains("if isModified || isRegeneratingKeyFrames"),
    "key-frame regeneration action should only become prominent after manual changes"
)
try expect(
    comparison.contains("@State private var isRegeneratingKeyFrames"),
    "video comparison preview should track key-frame regeneration progress"
)
try expect(
    comparison.contains("regenerateKeyFrames()"),
    "manual alignment button should trigger key-frame regeneration from the current offset"
)
try expect(
    comparison.contains("alignmentOffset: currentOffset"),
    "key-frame regeneration should use the manually adjusted offset"
)
try expect(
    aiService.contains("func regenerateKeyFrames("),
    "AI analysis service should expose a focused key-frame regeneration method"
)
try expect(
    aiService.contains("analysis.keyFrameDifferences = keyFrames"),
    "regeneration should replace stale key frames with frames from the adjusted offset"
)
try expect(
    aiService.contains("analysis.alignmentOffset = alignmentOffset"),
    "regeneration should persist the manually confirmed alignment offset"
)

print("ManualAlignmentKeyFrameRegenerationTests passed")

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
