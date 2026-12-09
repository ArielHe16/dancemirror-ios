import Foundation

let sourceURL = URL(fileURLWithPath: "dancemirror/Features/Timeline/Views/KeyFrameComparisonView.swift")
let source = try String(contentsOf: sourceURL, encoding: .utf8)

try expect(source.contains("noteBinding(for: safeIndex)"), "Keyframe editor should bind to the selected frame note")
try expect(source.contains("analysis.keyFrameDifferences[index].note"), "Keyframe note binding should read per-frame notes")
try expect(source.contains("frames[index].note = newValue.isEmpty ? nil : newValue"), "Keyframe note binding should write per-frame notes")
try expect(source.contains("KeyFrameReflectionEditor("), "Keyframe comparison should still render the reflection editor")
try expect(source.contains("frameIndex: safeIndex"), "Editor should receive the selected frame index")
try expect(!source.contains("KeyFrameReflectionEditor(reflection: $record.keyFrameReflection)"), "Keyframe editor must not bind to record-level reflection")

print("KeyFramePerFrameNoteTests passed")

private func expect(_ condition: Bool, _ message: String) throws {
    if !condition {
        throw TestFailure(message)
    }
}

private struct TestFailure: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}
