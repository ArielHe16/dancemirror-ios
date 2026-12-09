# DanceMirror

[简体中文](README.md)

**DanceMirror is an iOS app for reviewing dance practice.** Save your practice and an instructor's demonstration in one session, line them up with the music, and play them together. When a move is worth a closer look, capture both frames and note what you want to work on next.

## What you can do

- Keep a training journal with dance styles, class duration, notes, and videos. Browse it in a timeline or video grid and see training statistics over time.
- Compare a demonstration with a practice video using synchronized playback, speed controls, and manual timing adjustments. Audio matching can estimate the initial offset.
- Capture paired frames during playback and annotate them. On-device Apple Vision pose detection can also help surface frames with visible differences.
- Export restorable backups or a collection of training media you can browse on a computer.

Training records and videos are stored on the device. Comparison and pose analysis run locally without an account or API key. Audio alignment depends on the quality of the recordings, and the suggested frames are a starting point for your own review.

## Run from source

Use a Mac with **Xcode 26.3** and an **iOS 26.2 or later** simulator or device. The app uses SwiftUI, SwiftData, AVFoundation, Accelerate, and Vision from the Apple SDK.

```bash
git clone https://github.com/ArielHe16/dancemirror-ios.git
cd dancemirror-ios
open dancemirror.xcodeproj
```

Select the `dancemirror` scheme and an iPhone simulator in Xcode, then press **⌘R**. For a physical device, select your development team in the app target's **Signing & Capabilities** and set a unique bundle identifier if needed. To try comparison, add two clips with the same music to the simulator's Photos library and import them into a session.

## Explore the source

| Area | Start here |
| --- | --- |
| Audio alignment and synchronized playback | [AudioAlignmentService.swift](dancemirror/Core/Services/AudioAlignmentService.swift), [VideoComparisonView.swift](dancemirror/Features/Timeline/Views/VideoComparisonView.swift) |
| Pose detection and keyframes | [AIAnalysisService.swift](dancemirror/Core/Services/AIAnalysisService.swift), [KeyFrameCaptureService.swift](dancemirror/Core/Services/KeyFrameCaptureService.swift) |
| Local records and export | [TrainingRecord.swift](dancemirror/Core/Models/TrainingRecord.swift), [ComputerSyncPackageService.swift](dancemirror/Core/Services/ComputerSyncPackageService.swift) |

## Reuse and citation

The iOS app source is available under the [MIT License](LICENSE). Keep the copyright and license notice with redistributed copies.

Use **Cite this repository** on GitHub or see [CITATION.cff](CITATION.cff) for the author and repository URL. Include the commit hash when citing a particular implementation.

> ArielHe16. *DanceMirror for iOS* [Computer software]. https://github.com/ArielHe16/dancemirror-ios

Report bugs or suggest changes in [GitHub Issues](https://github.com/ArielHe16/dancemirror-ios/issues). Share only media you have permission to make public.
