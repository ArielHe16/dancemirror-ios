# DanceMirror

[简体中文](README.md) · [Run from source](#run-from-source)

## See where your move differs on the same beat

You finish a run and know one move felt off. DanceMirror puts your instructor's demo next to your practice on iOS. Line both up by the music, slow them down together, and look again at your arm placement, weight shift, or timing. Then give yourself one thing to work on in the next run.

<p align="center">
  <img src="docs/screenshots/synced-playback.jpg" width="255" alt="Full-screen synchronized playback shows the instructor on the left and your practice on the right, with shared playback and capture controls">
  <img src="docs/screenshots/keyframe-notes.jpg" width="255" alt="Keyframe comparison puts the two views of a move side by side with an editor for notes on the selected frame pair">
</p>

### Get back to the beat you want to study

Start with a section you're learning. Add a demo and your own take. DanceMirror estimates the time offset from the audio, gives you one scrubber for both videos, and lets you fine-tune the timing by hand.

Save both frames when you find a move worth studying. In the side step shown here, you can look at how low each dancer sinks and where their foot lands, then write down one thing to practice. On-device pose detection can also highlight joint-angle differences worth a closer look. [See the pose difference screen](docs/screenshots/pose-differences.jpg)

### Keep a record of each practice

Log the dance style, class length, and a note after class. When you have two clips, compare them in the same entry. Later, browse notes by date or filter your video library to see your own takes or instructor demos.

<p align="center">
  <img src="docs/screenshots/training-timeline.jpg" width="255" alt="Training timeline with class dates, dance styles, session lengths, notes, and video thumbnails">
  <img src="docs/screenshots/video-library.jpg" width="255" alt="Dance video library with filters for all clips, your practice, or instructor demos">
</p>

Records and videos stay on the device. No account is required. Export a backup from the data management settings. Screenshots are from the iPhone app.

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

If you try it after a class, tell me what made it easier to spot a difference or where you got stuck. Share only media you have permission to make public. [Share feedback on GitHub](https://github.com/ArielHe16/dancemirror-ios/issues)
