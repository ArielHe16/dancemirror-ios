import Foundation

let playerSource = try read("dancemirror/Features/VideoPlayer/Views/VideoPlayerView.swift")

try expect(
    playerSource.contains("VideoPlayerOrientationController"),
    "single-video player should own a player-scoped orientation controller"
)

try expect(
    playerSource.contains("toggleOrientation()"),
    "single-video player should expose an orientation toggle action"
)

try expect(
    playerSource.contains("requestGeometryUpdate"),
    "orientation toggle should request a real system interface orientation change"
)

try expect(
    playerSource.contains("restorePortrait()"),
    "single-video player should restore portrait orientation when it closes"
)

try expect(
    playerSource.contains("accessibilityLabel(orientationController.isLandscape ? \"切换竖屏\" : \"切换横屏\")"),
    "orientation button should have clear accessibility labels"
)

try expect(
    playerSource.contains("private var orientationToggleButton: some View"),
    "orientation button should be factored as a reusable bottom-control button"
)

try expect(
    playerSource.contains("orientationIconName"),
    "orientation button should use a named icon helper so portrait and landscape symbols stay visible"
)

try expect(
    playerSource.contains("arrow.up.left.and.arrow.down.right") &&
    playerSource.contains("arrow.down.right.and.arrow.up.left"),
    "orientation button should use high-contrast expand/collapse symbols instead of low-visibility rectangle symbols"
)

try expect(
    !playerSource.contains("\"rectangle.landscape\""),
    "landscape toggle should not use the low-visibility rectangle.landscape symbol"
)

try expect(
    playerSource.contains(".renderingMode(.template)") &&
    playerSource.contains(".foregroundStyle(.white)"),
    "orientation icon should force template rendering with a white foreground"
)

try expect(
    playerSource.contains("Button { onToggleOrientation() } label:") &&
    playerSource.range(of: "Button { onToggleOrientation() } label:")!.lowerBound >
    playerSource.range(of: "private var bottomControls: some View")!.lowerBound,
    "orientation button should live in the bottom playback controls, not the top bar"
)

try expect(
    !playerSource.contains("private var topBar: some View") ||
    playerSource.range(of: ".accessibilityLabel(orientationController.isLandscape ? \"切换竖屏\" : \"切换横屏\")")!.lowerBound >
    playerSource.range(of: "private var bottomControls: some View")!.lowerBound,
    "top bar should not own the orientation toggle"
)

try expect(
    playerSource.contains("MagnificationGesture"),
    "video layer should support pinch zoom"
)

try expect(
    playerSource.contains("DragGesture"),
    "video layer should support panning while zoomed"
)

try expect(
    playerSource.contains("onTapGesture(count: 2)"),
    "video layer should support double-tap zoom reset"
)

try expect(
    playerSource.contains("resetVideoZoom()"),
    "double tap and teardown should reset zoom state"
)

try expect(
    playerSource.contains("clampedVideoOffset"),
    "zoomed panning should be clamped to usable bounds"
)

print("VideoPlayerOrientationZoomTests passed")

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
