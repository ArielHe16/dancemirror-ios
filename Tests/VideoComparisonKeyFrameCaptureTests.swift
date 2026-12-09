import Foundation

try testVideoComparisonCanCaptureKeyFrameWithoutSourceDistinction()
try testVideoComparisonCaptureUsesSelectedURLsAndPersistsChanges()
try testVideoComparisonCaptureToastCannotClearNewerMessages()
try testVideoComparisonCaptureFallsBackToResolvedPlayerURL()
try testKeyFrameCaptureDoesNotRunOnMainActor()
try testManualCaptureUsesBoundedSequentialFrameExtraction()
try testCaptureServiceUsesSendablePathsAcrossActorBoundary()
try testFrameExtractionTimeoutCanReturnWithoutWaitingForGenerator()
print("VideoComparisonKeyFrameCaptureTests passed")

private func testVideoComparisonCanCaptureKeyFrameWithoutSourceDistinction() throws {
    let comparison = try read("dancemirror/Features/Timeline/Views/VideoComparisonView.swift")
    let model = try read("dancemirror/Core/Models/AIAnalysisResult.swift")

    try expect(comparison.contains("onCaptureKeyFrame"), "video comparison should accept a key frame capture callback")
    try expect(comparison.contains("camera.viewfinder"), "video comparison should expose capture through a camera viewfinder icon")
    try expect(comparison.contains("accessibilityLabel(\"截取关键帧\")"), "capture button should have the required accessibility label")
    try expect(comparison.contains("captureKeyFrame()"), "video comparison should route capture button taps through captureKeyFrame()")
    try expect(comparison.contains("KeyFrameCaptureService.shared.capture"), "preview should capture stills through the shared key frame capture service")
    try expect(comparison.contains("KeyFrameListEditing.appending"), "preview should append captured key frames through list editing helper")
    try expect(comparison.contains("已加入关键帧对比"), "successful captures should show lightweight success feedback")
    try expect(comparison.contains("截取失败，请稍后再试"), "failed captures should show lightweight failure feedback")
    try expect(!model.contains("source"), "key frame model should not distinguish manual and AI frame sources")
    try expect(!model.contains("isManual"), "key frame model should not distinguish manual and AI frame sources")
}

private func testVideoComparisonCaptureUsesSelectedURLsAndPersistsChanges() throws {
    let comparison = try read("dancemirror/Features/Timeline/Views/VideoComparisonView.swift")

    try expect(comparison.contains("@Environment(\\.modelContext) private var modelContext"), "preview should access SwiftData model context")
    try expect(comparison.contains("((String, String, Double, Double) async throws -> Void)?"), "capture callback should receive stable video paths")
    try expect(comparison.contains("teacherCapturePath,\n                    practiceCapturePath"), "capture button should pass the selected storage paths")
    try expect(!comparison.contains("record.videos.first { $0.videoType == .teacher }!"), "capture should not force unwrap teacher video from record")
    try expect(!comparison.contains("record.videos.first { $0.videoType == .practice }!"), "capture should not force unwrap practice video from record")
    try expect(comparison.contains("guard let analysis = record.aiAnalysisResult else"), "manual capture should require an existing analysis result")
    try expect(comparison.contains("throw CaptureError.missingAnalysisResult"), "missing analysis should fail capture instead of synthesizing one")
    try expect(!comparison.contains("AIAnalysisResult(status: .completed)"), "capture should not synthesize a completed analysis result")
    try expect(comparison.contains("try modelContext.save()"), "capture should explicitly save SwiftData changes")
}

private func testVideoComparisonCaptureToastCannotClearNewerMessages() throws {
    let comparison = try read("dancemirror/Features/Timeline/Views/VideoComparisonView.swift")

    try expect(comparison.contains("captureMessageID"), "capture toast should track a message token")
    try expect(comparison.contains("let messageID = UUID()"), "each capture toast should get a fresh token")
    try expect(comparison.contains("if captureMessageID == messageID"), "delayed dismissal should only clear its own message")
}

private func testVideoComparisonCaptureFallsBackToResolvedPlayerURL() throws {
    let comparison = try read("dancemirror/Features/Timeline/Views/VideoComparisonView.swift")

    try expect(comparison.contains("private func capturePath(for video: VideoAttachment, resolvedURL: URL) -> String"), "preview should derive a capture path with a playable URL fallback")
    try expect(comparison.contains("FileManager.default.fileExists(atPath: resolvedURL.path)"), "capture path should trust the URL currently used by the player when it exists")
    try expect(comparison.contains("return resolvedURL.path"), "capture should be able to pass an absolute playable file path into the capture actor")
    try expect(comparison.contains("teacherCapturePath: teacherCapturePath"), "preview should pass the resolved teacher capture path")
    try expect(comparison.contains("practiceCapturePath: practiceCapturePath"), "preview should pass the resolved practice capture path")
    try expect(!comparison.contains("throw CaptureError.missingVideo"), "capture service should surface side-specific missing-file errors instead of a generic preflight error")
}

private func testKeyFrameCaptureDoesNotRunOnMainActor() throws {
    let comparison = try read("dancemirror/Features/Timeline/Views/VideoComparisonView.swift")
    let service = try read("dancemirror/Core/Services/KeyFrameCaptureService.swift")

    try expect(!comparison.contains("Task.detached"), "capture caller should await the capture actor directly instead of bouncing back to MainActor through detached tasks")
    try expect(service.contains("actor KeyFrameCaptureService"), "capture work should be isolated on a dedicated actor")
    try expect(!service.contains("VideoService.shared.thumbnailsDirectory"), "capture actor should not depend on MainActor-isolated VideoService for storage")
    try expect(service.contains("private nonisolated static func defaultThumbnailsDirectory"), "capture storage lookup should stay independent from MainActor isolation")
}

private func testManualCaptureUsesBoundedSequentialFrameExtraction() throws {
    let service = try read("dancemirror/Core/Services/KeyFrameCaptureService.swift")

    try expect(!service.contains("async let teacherPath"), "manual capture should not run both frame generators concurrently")
    try expect(!service.contains("async let practicePath"), "manual capture should not run both frame generators concurrently")
    try expect(service.contains("imageGenerationTimeoutNanoseconds"), "manual frame extraction should have a timeout instead of waiting forever")
    try expect(service.contains("imageGenerationTimedOut"), "manual frame extraction timeout should surface as a capture error")
}

private func testCaptureServiceUsesSendablePathsAcrossActorBoundary() throws {
    let comparison = try read("dancemirror/Features/Timeline/Views/VideoComparisonView.swift")
    let service = try read("dancemirror/Core/Services/KeyFrameCaptureService.swift")

    try expect(service.contains("teacherVideoPath: String"), "capture service should receive a stable file path string across the actor boundary")
    try expect(service.contains("practiceVideoPath: String"), "capture service should receive a stable file path string across the actor boundary")
    try expect(service.contains("StoragePathResolver.resolvedURL(for: storedPath, baseDirectory: videosDirectory)"), "capture service should resolve stored paths inside the actor instead of trusting UI URL.path strings")
    try expect(!service.contains("func capture(\n        teacherVideoURL: URL"), "capture actor should not receive Foundation.URL values from the SwiftUI task")
    try expect(!comparison.contains("onCaptureKeyFrame(\n                    teacherVideoURL"), "capture button should not pass URL values through the async callback")
    try expect(!comparison.contains("teacherVideoPath: teacherVideoURL.path"), "preview should not access URL.path inside the async callback")
    try expect(!comparison.contains("teacherVideoPath = teacherVideoURL.path"), "comparison view should not derive capture paths from URL.path")
    try expect(comparison.contains("let teacherCapturePath: String"), "comparison view should receive a stable teacher storage path before capture taps")
    try expect(comparison.contains("let practiceCapturePath: String"), "comparison view should receive a stable practice storage path before capture taps")
    try expect(comparison.contains("let teacherCapturePath = capturePath(for: t, resolvedURL: teacherURL)"), "preview should derive the teacher capture path from stored data with URL fallback")
    try expect(comparison.contains("let practiceCapturePath = capturePath(for: p, resolvedURL: practiceURL)"), "preview should derive the practice capture path from stored data with URL fallback")
}

private func testFrameExtractionTimeoutCanReturnWithoutWaitingForGenerator() throws {
    let service = try read("dancemirror/Core/Services/KeyFrameCaptureService.swift")

    try expect(service.contains("withCheckedThrowingContinuation"), "frame extraction timeout should be able to resume without waiting on a stuck generator task")
    try expect(service.contains("copyCGImage"), "manual capture should use a bounded synchronous generator on a detached task")
    try expect(!service.contains("try await imageGenerator.image("), "manual capture should avoid the async generator API that was hanging under debugger")
    try expect(service.contains("[KeyFrameCapture]"), "capture failures should leave visible Xcode console diagnostics")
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
