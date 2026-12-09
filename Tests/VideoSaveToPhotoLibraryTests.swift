import Foundation

let videoService = try read("dancemirror/Core/Services/VideoService.swift")
let playerSource = try read("dancemirror/Features/VideoPlayer/Views/VideoPlayerView.swift")
let infoPlist = try read("Config/dancemirror-Info.plist")

try expect(videoService.contains("import Photos"), "VideoService should import Photos for photo-library writes")
try expect(videoService.contains("enum VideoPhotoLibrarySaveResult"), "VideoService should expose a typed video photo-library save result")
try expect(videoService.contains("func saveVideoToPhotoLibrary(_ videoURL: URL) async -> VideoPhotoLibrarySaveResult"), "VideoService should expose an async video save method")
try expect(videoService.contains("PHPhotoLibrary.requestAuthorization(for: .addOnly)"), "Video save should request add-only photo-library authorization")
try expect(videoService.contains("creationRequestForAssetFromVideo(atFileURL: videoURL)"), "Video save should create a Photos asset from the source video URL")
try expect(videoService.contains("fileExists(atPath: videoURL.path)"), "Video save should check that the source file exists before requesting permission")

try expect(playerSource.contains("VideoSaveStatus"), "Video player should track save-to-album UI state")
try expect(playerSource.contains("@State private var videoSaveStatus"), "VideoPlayerView should own transient save status")
try expect(playerSource.contains("onSaveToPhotos: saveVideoToPhotos"), "VideoPlayerView should wire save action into overlay controls")
try expect(playerSource.contains("saveToPhotosButton"), "Player overlay should expose a save-to-album button")
try expect(playerSource.contains(".accessibilityLabel(videoSaveStatus.accessibilityLabel)"), "Save button should have state-aware accessibility copy")
try expect(playerSource.contains(".alert(\"需要相册权限\""), "Video player should show a permission alert for denied Photos access")
try expect(playerSource.contains("UIApplication.openSettingsURLString"), "Permission alert should link to Settings")

try expect(infoPlist.contains("保存训练视频和训练分享图片"), "Photo-library add usage copy should mention saving videos and share images")

print("VideoSaveToPhotoLibraryTests passed")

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
