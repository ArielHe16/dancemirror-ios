//
//  DanceMirrorApp.swift
//  DanceMirror
//
//  AI 舞蹈成长 App - 主入口
//

import SwiftUI
import SwiftData

@main
struct DanceMirrorApp: App {
    // MARK: - SwiftData 容器配置
    
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            TrainingRecord.self,
            VideoAttachment.self,
            AIAnalysisResult.self
        ])
        
        // TODO: CloudKit 同步需要在模型稳定后启用
        // CloudKit 要求所有属性为可选或有默认值，且不支持 @Attribute(.unique)
        // 当前开发阶段暂时使用本地存储
        let modelConfiguration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false
        )
        
        do {
            return try ModelContainer(
                for: schema,
                configurations: [modelConfiguration]
            )
        } catch {
            // 开发阶段：如果 schema 不匹配，删除旧数据库重建
            print("ModelContainer 创建失败，尝试重置数据库: \(error)")
            
            // 删除 SwiftData 默认存储目录中的数据库文件
            let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            let defaultStoreURL = url.appendingPathComponent("default.store")
            try? FileManager.default.removeItem(at: defaultStoreURL)
            try? FileManager.default.removeItem(at: defaultStoreURL.appendingPathExtension("-shm"))
            try? FileManager.default.removeItem(at: defaultStoreURL.appendingPathExtension("-wal"))
            
            do {
                return try ModelContainer(
                    for: schema,
                    configurations: [modelConfiguration]
                )
            } catch {
                fatalError("无法创建 ModelContainer: \(error)")
            }
        }
    }()
    
    // MARK: - App Body
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }
}
