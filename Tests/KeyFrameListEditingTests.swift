import Foundation

struct KeyFrameDifference: Identifiable, Codable {
    let id: UUID
    let timestamp: Double
    let teacherFrameURL: String?
    let practiceFrameURL: String?
    let differences: [DifferencePoint]
    let suggestions: [String]
    var note: String?
}

struct DifferencePoint: Identifiable, Codable {
    var id: UUID = UUID()
    let joint: String
    let angle: Double
    let description: String
    let x: Double
    let y: Double
}

@main
struct KeyFrameListEditingTests {
    static func main() throws {
        try testAppendCapturedFrameSortsByTimestampAndKeepsEmptyReviewFields()
        try testDeleteWithoutNoteDoesNotRequireConfirmation()
        try testDeleteWithNoteRequiresConfirmation()
        try testDeleteSelectionRules()
        print("KeyFrameListEditingTests passed")
    }

    private static func testAppendCapturedFrameSortsByTimestampAndKeepsEmptyReviewFields() throws {
        let existing = [
            frame(timestamp: 4.0, note: nil),
            frame(timestamp: 1.0, note: "watch shoulder")
        ]
        let captured = frame(timestamp: 2.5, note: nil)

        let result = KeyFrameListEditing.appending(captured, to: existing)

        try expect(result.map(\.timestamp) == [1.0, 2.5, 4.0], "Captured frame should be sorted chronologically")
        let inserted = try unwrap(result.first { $0.id == captured.id }, "Captured frame should remain in the list")
        try expect(inserted.differences.isEmpty, "Captured frame should not invent difference points")
        try expect(inserted.suggestions.isEmpty, "Captured frame should not invent suggestions")
        try expect(inserted.note == nil, "Captured frame should start with no note")
    }

    private static func testDeleteWithoutNoteDoesNotRequireConfirmation() throws {
        try expect(!KeyFrameListEditing.deleteRequiresConfirmation(frame(timestamp: 1.0, note: nil)), "Nil note should delete immediately")
        try expect(!KeyFrameListEditing.deleteRequiresConfirmation(frame(timestamp: 1.0, note: "")), "Empty note should delete immediately")
        try expect(!KeyFrameListEditing.deleteRequiresConfirmation(frame(timestamp: 1.0, note: "   ")), "Whitespace note should delete immediately")
    }

    private static func testDeleteWithNoteRequiresConfirmation() throws {
        try expect(KeyFrameListEditing.deleteRequiresConfirmation(frame(timestamp: 1.0, note: "keep this thought")), "Non-empty note should require confirmation")
    }

    private static func testDeleteSelectionRules() throws {
        let frames = [frame(timestamp: 1.0), frame(timestamp: 2.0), frame(timestamp: 3.0)]

        let first = KeyFrameListEditing.deleting(at: 0, from: frames)
        try expect(first.frames.map(\.timestamp) == [2.0, 3.0], "Deleting first frame should remove index 0")
        try expect(first.selectedIndex == 0, "Deleting first frame should select the next frame at index 0")

        let middle = KeyFrameListEditing.deleting(at: 1, from: frames)
        try expect(middle.frames.map(\.timestamp) == [1.0, 3.0], "Deleting middle frame should remove index 1")
        try expect(middle.selectedIndex == 1, "Deleting middle frame should select the next frame at the same index")

        let last = KeyFrameListEditing.deleting(at: 2, from: frames)
        try expect(last.frames.map(\.timestamp) == [1.0, 2.0], "Deleting last frame should remove index 2")
        try expect(last.selectedIndex == 1, "Deleting last frame should select the previous frame")

        let only = KeyFrameListEditing.deleting(at: 0, from: [frame(timestamp: 1.0)])
        try expect(only.frames.isEmpty, "Deleting only frame should empty the list")
        try expect(only.selectedIndex == 0, "Empty list should reset selected index to 0")
    }

    private static func frame(timestamp: Double, note: String? = nil) -> KeyFrameDifference {
        KeyFrameDifference(
            id: UUID(),
            timestamp: timestamp,
            teacherFrameURL: "teacher-\(timestamp).jpg",
            practiceFrameURL: "practice-\(timestamp).jpg",
            differences: [],
            suggestions: [],
            note: note
        )
    }

    private static func expect(_ condition: Bool, _ message: String) throws {
        if !condition {
            throw TestFailure(message)
        }
    }

    private static func unwrap<T>(_ value: T?, _ message: String) throws -> T {
        guard let value else { throw TestFailure(message) }
        return value
    }

    private struct TestFailure: Error, CustomStringConvertible {
        let description: String
        init(_ description: String) { self.description = description }
    }
}
