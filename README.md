# DanceMirror

[English](README.en.md)

**DanceMirror 是一款用来复盘舞蹈练习的 iOS App。** 把自己的练习视频和老师的示范放在同一条训练记录里，按音乐对齐后同步播放。看到想琢磨的动作时，可以截下两边的画面，写下差异和下次练习的重点。

## 从一条训练记录开始

1. 新建训练记录，填写舞种、课时和笔记，再从相册添加练习视频。示范视频可以稍后补上。
2. 打开视频对比，同步拖动进度或调整播放速度。自动对齐根据两段视频的音频估算时间差，也可以手动微调。
3. 播放时截取一对关键帧，逐帧写笔记。添加了示范和练习视频后，也可以用设备上的 Apple Vision 姿态检测辅助筛选差异较明显的画面。
4. 回到时间线、视频网格和训练统计查看积累。在「设置 → 数据管理」导出可恢复的备份，或生成便于在电脑上浏览的文件包。

训练记录和视频保存在设备上。视频对比和姿态检测在设备端运行，无需账号或 API 密钥。自动对齐效果取决于两段视频的音频质量，关键帧建议用于辅助人工复盘。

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
