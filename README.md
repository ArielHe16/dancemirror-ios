# DanceMirror

[English](README.en.md)

## 同一拍，看清自己和老师差在哪

上完舞蹈课，自己跳的那遍总觉得「有点不一样」，回放时却很难说清差在哪。DanceMirror 把老师示范和你的练习放在同一屏，按视频里的音乐对齐。慢放到同一拍，看手位、重心和动作时机，再写下下一遍要改的一件事。

**适合上完课自己复练，或跟着示范视频学舞的人。** 每节课都可以先记下舞种、课时和练习感受。有示范和练习视频时，就能在同一条记录里做动作对比。练过什么、上次卡在哪、这次改了什么，之后都能翻回来。

## 一次复盘怎么做

1. **对齐同一拍。** 导入示范和练习，App 根据两段音频估算时间差。左右画面同步拖动、同步慢放，必要时手动微调。
2. **看清差在哪。** 在想看的那一拍截取两边的画面。比如第 4 拍，老师的手肘已经抬到胸前，你的手肘还在腰侧。
3. **记下下一遍怎么练。** 在这一对画面下面写「第 4 拍前先抬右肘」。下次打开这条记录，可以直接回到画面和笔记。

训练记录和视频保存在设备上，无需账号。Apple Vision 在设备上辅助筛选值得复看的画面。训练时间线和视频网格方便回看，备份可导出至电脑。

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

欢迎通过 [GitHub Issues](https://github.com/ArielHe16/dancemirror-ios/issues) 提交问题。涉及视频时，请使用有权公开的素材。
