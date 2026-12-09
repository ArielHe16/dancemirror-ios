import Foundation

@main
struct KeyFrameCaptureTimingTests {
    static func main() throws {
        try testNormalizedTimeSanitizesNonFiniteAndNegativeValues()
        try testClampedTimeSanitizesBeforeDurationClamp()
        print("KeyFrameCaptureTimingTests passed")
    }

    private static func testNormalizedTimeSanitizesNonFiniteAndNegativeValues() throws {
        try expect(KeyFrameCaptureTiming.normalizedTime(.nan) == 0, "NaN should normalize to zero")
        try expect(KeyFrameCaptureTiming.normalizedTime(.infinity) == 0, "Positive infinity should normalize to zero")
        try expect(KeyFrameCaptureTiming.normalizedTime(-.infinity) == 0, "Negative infinity should normalize to zero")
        try expect(KeyFrameCaptureTiming.normalizedTime(-1.5) == 0, "Negative time should clamp to zero")
        try expect(KeyFrameCaptureTiming.normalizedTime(2.25) == 2.25, "Finite positive time should be preserved")
    }

    private static func testClampedTimeSanitizesBeforeDurationClamp() throws {
        try expect(KeyFrameCaptureTiming.clampedTime(.nan, duration: 12) == 0, "NaN should clamp to zero")
        try expect(KeyFrameCaptureTiming.clampedTime(.infinity, duration: 12) == 0, "Infinity should clamp to zero")
        try expect(KeyFrameCaptureTiming.clampedTime(-2, duration: 12) == 0, "Negative time should clamp to zero")
        try expect(KeyFrameCaptureTiming.clampedTime(14, duration: 12) == 11.999, "Time should clamp just before duration")
        try expect(KeyFrameCaptureTiming.clampedTime(6, duration: 12) == 6, "Valid time inside duration should be preserved")
        try expect(KeyFrameCaptureTiming.clampedTime(1, duration: 0.0005) == 0, "Very short durations should clamp to zero")
        try expect(KeyFrameCaptureTiming.clampedTime(6, duration: .nan) == 6, "Invalid duration should preserve normalized request")
    }

    private static func expect(_ condition: Bool, _ message: String) throws {
        if !condition {
            throw TestFailure(message)
        }
    }

    private struct TestFailure: Error, CustomStringConvertible {
        let description: String
        init(_ description: String) { self.description = description }
    }
}
