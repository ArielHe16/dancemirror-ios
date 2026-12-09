# DanceMirror

[简体中文](README.md)

## See what changed on the same beat

Ever left dance class knowing a move felt off but struggling to spot why on replay? DanceMirror puts your practice and your instructor's demo side by side on iOS. Line them up by the music, slow down to the same count, and see exactly what to work on in your next run.

**For dancers practicing after class or learning from a demo video.** Log a class with its style, length, and a quick note. When you have both clips, compare them in the same entry. Over time, your journal shows what you practiced, where you got stuck, and what changed.

## How a review works

1. **Get to the same beat.** Import the demo and your take. DanceMirror estimates the timing offset from the audio. Scrub or slow both clips together and fine-tune the offset when needed.
2. **Spot the difference.** Capture both frames on the count you want to study. On count four, for example, your instructor's right elbow might be at chest height while yours is still at your waist.
3. **Give yourself one thing to practice.** Add a note to the frame pair, such as “Lift the right elbow before count four.” The next time you open that session, the note is right there with the frames.

Practice videos and records stay on your device. Apple Vision can help surface frames worth reviewing, and no account is required. Revisit sessions in the timeline or video grid, and export your records for backup.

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
