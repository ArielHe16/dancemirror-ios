//
//  KeyFrameCaptureTiming.swift
//  DanceMirror
//

import Foundation

enum KeyFrameCaptureTiming {
    private nonisolated static let finalFrameEpsilon = 0.001

    nonisolated static func normalizedTime(_ seconds: Double) -> Double {
        guard seconds.isFinite else { return 0 }
        return max(0, seconds)
    }

    nonisolated static func clampedTime(_ seconds: Double, duration: Double) -> Double {
        let requestedTime = normalizedTime(seconds)
        guard duration.isFinite, duration > 0 else {
            return requestedTime
        }
        let latestFrameTime = max(0, duration - finalFrameEpsilon)
        return min(requestedTime, latestFrameTime)
    }
}
