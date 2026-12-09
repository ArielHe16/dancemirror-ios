import Foundation

@main
struct StoragePersistenceTests {
    static func main() throws {
        try testStoredVideoPathUsesRelativeFileName()
        try testLegacyAbsoluteVideoPathResolvesInsideCurrentSandbox()
        try testLocalZipArchiveRoundTripsDirectoryContents()
        print("StoragePersistenceTests passed")
    }

    private static func testStoredVideoPathUsesRelativeFileName() throws {
        let videosDir = URL(fileURLWithPath: "/tmp/current/Documents/Videos", isDirectory: true)
        let fileURL = videosDir.appendingPathComponent("clip.mp4")

        let storedPath = StoragePathResolver.storedPath(for: fileURL, baseDirectory: videosDir)

        try expect(storedPath == "clip.mp4", "Expected relative file name, got \(storedPath)")
    }

    private static func testLegacyAbsoluteVideoPathResolvesInsideCurrentSandbox() throws {
        let videosDir = URL(fileURLWithPath: "/tmp/new-sandbox/Documents/Videos", isDirectory: true)
        let legacyPath = "/var/mobile/Containers/Data/Application/OLD/Documents/Videos/clip.mp4"

        let resolvedURL = StoragePathResolver.resolvedURL(for: legacyPath, baseDirectory: videosDir)

        try expect(
            resolvedURL.path == "/tmp/new-sandbox/Documents/Videos/clip.mp4",
            "Expected legacy path to resolve into current sandbox, got \(resolvedURL.path)"
        )
    }

    private static func testLocalZipArchiveRoundTripsDirectoryContents() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("StoragePersistenceTests-\(UUID().uuidString)", isDirectory: true)
        let source = root.appendingPathComponent("source", isDirectory: true)
        let extracted = root.appendingPathComponent("extracted", isDirectory: true)
        let archive = root.appendingPathComponent("backup.zip")
        defer { try? FileManager.default.removeItem(at: root) }

        try FileManager.default.createDirectory(
            at: source.appendingPathComponent("videos", isDirectory: true),
            withIntermediateDirectories: true
        )
        try Data("metadata".utf8).write(to: source.appendingPathComponent("metadata.json"))
        try Data([0x01, 0x02, 0x03, 0x04]).write(to: source.appendingPathComponent("videos/clip.mp4"))

        try LocalZipArchive.createArchive(from: source, to: archive)
        try LocalZipArchive.extractArchive(from: archive, to: extracted)

        let metadata = try Data(contentsOf: extracted.appendingPathComponent("metadata.json"))
        let video = try Data(contentsOf: extracted.appendingPathComponent("videos/clip.mp4"))

        try expect(metadata == Data("metadata".utf8), "Expected metadata to round-trip")
        try expect(video == Data([0x01, 0x02, 0x03, 0x04]), "Expected video bytes to round-trip")
    }

    private static func expect(_ condition: Bool, _ message: String) throws {
        if !condition {
            throw TestFailure(message)
        }
    }
}

private struct TestFailure: Error, CustomStringConvertible {
    let description: String

    init(_ description: String) {
        self.description = description
    }
}
