import Foundation

let sourceURL = URL(fileURLWithPath: "dancemirror/Features/Timeline/Views/VideoGridView.swift")
let source = try String(contentsOf: sourceURL, encoding: .utf8)

try expect(
    source.contains("struct VideoGridItem: Identifiable"),
    "Video grid should use value-type items so tap targets are detached from SwiftData relationship object reuse"
)

try expect(
    source.contains("let danceDate: Date"),
    "Video grid items should carry the parent training record date for dancing-time ordering"
)

try expect(
    source.contains("record.videos.map") && source.contains("danceDate: record.createdAt"),
    "Video grid should build each item with its parent record.createdAt dancing time"
)

try expect(
    source.contains("$0.danceDate > $1.danceDate"),
    "Video grid should sort videos by dancing time descending"
)

try expect(
    source.contains("ForEach(Array(filteredVideos.enumerated()), id: \\.element.id) { index, item in"),
    "Video grid should render stable value items with their visible index instead of raw VideoAttachment objects"
)

try expect(
    source.contains("selectedVideo = VideoPlayerSelection(item: item)"),
    "Video grid tap should select a fresh player payload from the exact value item rendered by the tapped cell"
)

try expect(
    source.contains("VideoPlayerSelection("),
    "Video grid should create a fresh player selection for each tap"
)

try expect(
    source.contains("print(\"GRID TAP index=\\(index)") && source.contains("file=\\(item.videoURL.lastPathComponent)"),
    "Video grid should log tapped indices and filenames while diagnosing selection mismatches"
)

try expect(
    source.contains(".contentShape(Rectangle())") && source.contains(".onTapGesture(perform: onTap)"),
    "Video grid cells should use an explicit rectangular tap target instead of relying on Button/GeometryReader hit testing"
)

try expect(
    source.contains(".id(item.id)"),
    "Video grid cells should reset thumbnail state when SwiftUI reuses a cell for a different video"
)

try expect(
    source.contains(".onChange(of: item.id)"),
    "Video grid cells should reload their thumbnail when the represented video changes"
)

try expect(
    source.contains(".id(item.id)") && source.contains("VideoPlayerView("),
    "Video grid should give each full-screen player presentation the selected video's identity"
)

let playerSourceURL = URL(fileURLWithPath: "dancemirror/Features/VideoPlayer/Views/VideoPlayerView.swift")
let playerSource = try String(contentsOf: playerSourceURL, encoding: .utf8)

try expect(
    playerSource.contains(".onChange(of: videoURL)"),
    "Video player should replace the AVPlayer item when the selected video URL changes"
)

let viewModelSourceURL = URL(fileURLWithPath: "dancemirror/Features/VideoPlayer/ViewModels/VideoPlayerViewModel.swift")
let viewModelSource = try String(contentsOf: viewModelSourceURL, encoding: .utf8)

try expect(
    viewModelSource.contains("print(\"PLAYER SETUP"),
    "Video player should log loaded filenames while diagnosing selection mismatches"
)

print("VideoGridSelectionTests passed")

private func expect(_ condition: Bool, _ message: String) throws {
    if !condition {
        throw TestFailure(message)
    }
}

private struct TestFailure: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}
