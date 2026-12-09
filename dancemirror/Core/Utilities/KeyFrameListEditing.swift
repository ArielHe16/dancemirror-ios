import Foundation

enum KeyFrameListEditing {
    struct DeleteResult {
        let frames: [KeyFrameDifference]
        let selectedIndex: Int
    }

    static func appending(_ frame: KeyFrameDifference, to frames: [KeyFrameDifference]) -> [KeyFrameDifference] {
        (frames + [frame]).sorted { lhs, rhs in
            if lhs.timestamp == rhs.timestamp {
                return lhs.id.uuidString < rhs.id.uuidString
            }

            return lhs.timestamp < rhs.timestamp
        }
    }

    static func deleteRequiresConfirmation(_ frame: KeyFrameDifference) -> Bool {
        guard let note = frame.note else { return false }
        return !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    static func deleting(at index: Int, from frames: [KeyFrameDifference]) -> DeleteResult {
        guard frames.indices.contains(index) else {
            return DeleteResult(frames: frames, selectedIndex: safeSelectedIndex(index, count: frames.count))
        }

        var updatedFrames = frames
        updatedFrames.remove(at: index)

        return DeleteResult(
            frames: updatedFrames,
            selectedIndex: safeSelectedIndex(index, count: updatedFrames.count)
        )
    }

    private static func safeSelectedIndex(_ index: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        return min(max(index, 0), count - 1)
    }
}
