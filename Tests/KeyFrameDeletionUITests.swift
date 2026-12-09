import Foundation

let sourceURL = URL(fileURLWithPath: "dancemirror/Features/Timeline/Views/KeyFrameComparisonView.swift")
let source = try String(contentsOf: sourceURL, encoding: .utf8)

try expect(source.contains("deleteSelectedKeyFrame()"), "View should expose selected keyframe deletion action")
try expect(source.contains("KeyFrameListEditing.deleteRequiresConfirmation"), "Deletion should consult note-based confirmation helper")
try expect(source.contains("KeyFrameListEditing.deleting"), "Deletion should use shared selection/index helper")
try expect(source.contains("删除关键帧"), "Delete control and alert title should use required Chinese copy")
try expect(source.contains("删除后这帧的笔记也会移除"), "Alert should warn that the frame note will be removed")
try expect(source.contains("pendingDeleteTarget"), "Deletion should capture the tapped frame as a pending target")
try expect(source.contains("struct PendingDeleteTarget"), "Pending deletion should store a typed target")
try expect(source.contains("let id: UUID"), "Pending deletion should capture the keyframe id")
try expect(source.contains("let displayedIndex: Int"), "Pending deletion should capture the displayed index")
try expect(source.contains("let timestamp: Double"), "Pending deletion should capture the timestamp")
try expect(source.contains("let requiresConfirmation: Bool"), "Pending deletion should capture whether confirmation is needed")
try expect(source.contains("deleteKeyFrame(at: safeIndex)"), "Delete button should pass the displayed safe index")
try expect(source.contains("firstIndex(where: { $0.id == target.id })"), "Confirmed deletion should find the current frame by pending target id")
try expect(source.contains("let previousFrames = analysis.keyFrameDifferences"), "Deletion should preserve frames before saving")
try expect(source.contains("let previousSelectedIndex = selectedKeyFrameIndex"), "Deletion should preserve selected index before saving")
try expect(source.contains("let previousUpdatedAt = record.updatedAt"), "Deletion should preserve updatedAt before saving")
try expect(source.contains("do {"), "Deletion should handle save with do/catch")
try expect(source.contains("try modelContext.save()"), "Deletion should not ignore SwiftData save failures")
try expect(source.contains("catch"), "Deletion should restore state when save fails")
try expect(source.contains("删除失败，请稍后再试"), "Deletion should show a user-facing save failure message")
try expect(!source.contains("AI 关键帧"), "Deletion UI should not distinguish AI keyframes")
try expect(!source.contains("手动关键帧"), "Deletion UI should not distinguish manual keyframes")

print("KeyFrameDeletionUITests passed")

private func expect(_ condition: Bool, _ message: String) throws {
    if !condition {
        throw TestFailure(message)
    }
}

private struct TestFailure: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}
