# DanceMirror

[English](README.en.md) · [从源码体验](#在-xcode-中运行)

## 同一拍，看清自己和老师差在哪

跳完一遍，总觉得有个动作没到位。DanceMirror 把老师示范和你的练习放在同一屏，按音乐对齐、一起慢放。看清手位、重心和时机，再给下一遍留一个具体的练习目标。

<p align="center">
  <img src="docs/screenshots/synced-playback.jpg" width="255" alt="DanceMirror 全屏同步播放，左边是老师示范，右边是练习，底部有倍速、进度和截图按钮">
  <img src="docs/screenshots/keyframe-notes.jpg" width="255" alt="DanceMirror 的关键帧对比，两段视频停在同一个动作，下方可以写这一帧的复盘笔记">
</p>

### 找到想反复看的那一拍

拿一段上课刚学的舞，导入老师示范和自己的练习。App 会根据两段音频估算时间差。用同一条进度轴反复看，必要时手动把时间对齐。

看到值得细看的动作，点一下就能保存两边的画面。截图中的侧跨动作，可以对照两边的下沉幅度和脚落地的位置，再写下下一遍要注意的一点。设备端姿态检测也能提示值得复看的关节角度差异。 [查看差异提示截图](docs/screenshots/pose-differences.jpg)

### 给每次练习留一条记录

每节课都可以先记舞种、课时和练习感受。有示范时，把两段视频放进同一条记录。一段时间以后，可以沿时间线翻笔记，也可以在视频库里直接筛选自己的练习或老师示范。

<p align="center">
  <img src="docs/screenshots/training-timeline.jpg" width="255" alt="训练时间线按日期展示舞种、课时、笔记以及老师和练习视频">
  <img src="docs/screenshots/video-library.jpg" width="255" alt="视频网格展示舞蹈视频封面，可筛选全部、我的练习或老师视频">
</p>

训练记录和视频保存在设备上，无需账号。可以在「设置 → 数据管理」导出备份。以上是真实 iPhone 界面。

## 在 Xcode 中运行

需要装有 **Xcode 26.3** 的 Mac，以及 **iOS 26.2 或更高版本**的模拟器或设备。项目使用 SwiftUI、SwiftData、AVFoundation、Accelerate 和 Vision，全部来自 Apple SDK。

```bash
git clone https://github.com/ArielHe16/dancemirror-ios.git
cd dancemirror-ios
open dancemirror.xcodeproj
```

在 Xcode 中选择 `dancemirror` scheme 和一个 iPhone 模拟器，按 **⌘R**。使用真机时，在 App target 的 **Signing & Capabilities** 里选择自己的开发团队，按需换成自己的 Bundle Identifier。导入视频前，可以把两段使用相同音乐的短视频拖到模拟器，存入照片图库。

## 代码入口

| 想了解的实现 | 从这里开始 |
| --- | --- |
| 音频对齐与播放控制 | [AudioAlignmentService.swift](dancemirror/Core/Services/AudioAlignmentService.swift)、[VideoComparisonView.swift](dancemirror/Features/Timeline/Views/VideoComparisonView.swift) |
| 姿态检测与关键帧选取 | [AIAnalysisService.swift](dancemirror/Core/Services/AIAnalysisService.swift)、[KeyFrameCaptureService.swift](dancemirror/Core/Services/KeyFrameCaptureService.swift) |
| 本地数据与文件导出 | [TrainingRecord.swift](dancemirror/Core/Models/TrainingRecord.swift)、[ComputerSyncPackageService.swift](dancemirror/Core/Services/ComputerSyncPackageService.swift) |

## 复用与引用

iOS App 源码按 [MIT 许可证](LICENSE)发布。复用或分发代码时，请随附原版权声明和许可证文本。

在文章、演示或项目文档中引用时，可以在 GitHub 仓库首页点击 **Cite this repository**，或使用 [CITATION.cff](CITATION.cff) 中的作者和项目地址。涉及具体实现时，建议同时注明使用的提交哈希。

> ArielHe16. *DanceMirror for iOS* [软件]. https://github.com/ArielHe16/dancemirror-ios

如果你拿它复盘了一节课，欢迎告诉我你在哪一步看清了动作差异，或在哪一步卡住了。涉及视频时，请使用有权公开的素材。 [反馈使用体验](https://github.com/ArielHe16/dancemirror-ios/issues)
