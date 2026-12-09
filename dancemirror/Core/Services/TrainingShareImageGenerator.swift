//
//  TrainingShareImageGenerator.swift
//  DanceMirror
//
//  训练分享图片生成服务（使用 SwiftUI ImageRenderer，@MainActor）
//

import SwiftUI
import UIKit
import Photos

@MainActor
class TrainingShareImageGenerator {
    static let shared = TrainingShareImageGenerator()

    private init() {}

    // MARK: - 生成图片

    /// 使用 ImageRenderer 将分享卡片渲染为高清图片（支持月度 / 年度）
    /// - 月度：TrainingShareCardView，暖白色调，含当月日历热力
    /// - 年度：YearlyShareCardView，深色设计，含12月热力格 + 舞种排行
    func generateImage(
        records:   [TrainingRecord],
        startDate: Date,
        endDate:   Date,
        mode:      ShareMode = .monthly
    ) -> UIImage? {
        let renderer: ImageRenderer<AnyView>
        switch mode {
        case .monthly:
            let card = TrainingShareCardView(
                records:   records,
                startDate: startDate,
                endDate:   endDate
            )
            renderer = ImageRenderer(content: AnyView(card))
        case .yearly:
            let year = Calendar.current.component(.year, from: startDate)
            let card = YearlyShareCardView(records: records, year: year)
            renderer = ImageRenderer(content: AnyView(card))
        }

        renderer.scale = 3.0   // 3× → 约 1170 px 宽

        guard let image = renderer.uiImage else {
            print("❌ ImageRenderer 生成图片失败（mode=\(mode.rawValue)）")
            return nil
        }
        print("✅ 分享图片生成成功（\(mode.rawValue)）：\(Int(image.size.width * image.scale)) × \(Int(image.size.height * image.scale)) px")
        return image
    }

    // MARK: - 保存到相册

    /// 将图片保存到系统相册（需要 NSPhotoLibraryAddUsageDescription）
    /// - Returns: 是否保存成功
    func saveToPhotoLibrary(_ image: UIImage) async -> Bool {
        // 申请相册写入权限
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            print("⚠️ 相册权限不足：\(status.rawValue)")
            return false
        }

        return await withCheckedContinuation { continuation in
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }, completionHandler: { success, error in
                if let error { print("❌ 保存相册失败：\(error.localizedDescription)") }
                continuation.resume(returning: success)
            })
        }
    }

    // MARK: - 系统分享面板

    /// 弹出 iOS 原生分享面板，可分享到微信、微博、存照片等
    func showShareSheet(image: UIImage) {
        guard
            let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
            let rootVC = windowScene.windows.first?.rootViewController
        else { return }

        let vc = UIActivityViewController(
            activityItems: [image],
            applicationActivities: nil
        )

        // iPad popover 适配
        if let pop = vc.popoverPresentationController {
            pop.sourceView = rootVC.view
            pop.sourceRect = CGRect(
                x: rootVC.view.bounds.midX,
                y: rootVC.view.bounds.midY,
                width: 0, height: 0
            )
            pop.permittedArrowDirections = []
        }

        rootVC.present(vc, animated: true)
    }
}
