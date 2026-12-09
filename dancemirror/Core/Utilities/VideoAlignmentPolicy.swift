//
//  VideoAlignmentPolicy.swift
//  DanceMirror
//
//  Shared trust rules for audio-derived video alignment.
//

import Foundation

struct VideoAlignmentPolicy {
    nonisolated static let maximumTrustedOffset: Double = 15.0

    nonisolated static func isTrusted(offset: Double) -> Bool {
        abs(offset) <= maximumTrustedOffset
    }

    nonisolated static func trustedOffset(_ offset: Double) -> Double {
        isTrusted(offset: offset) ? offset : 0
    }
}
