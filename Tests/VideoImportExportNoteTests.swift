import Foundation

try testRestoreExportPreservesKeyFrameNotes()
print("VideoImportExportNoteTests passed")

private func testRestoreExportPreservesKeyFrameNotes() throws {
    let service = try read("dancemirror/Core/Services/VideoImportExportService.swift")

    try expect(
        service.contains("note: frame.note"),
        "restore export should preserve per-keyframe notes when rebuilding copied keyframe data"
    )
}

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
