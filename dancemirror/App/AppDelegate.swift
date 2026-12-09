//
//  AppDelegate.swift
//  DanceMirror
//
//  App 生命周期管理
//

import UIKit

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // App 启动配置
        print("DanceMirror App 启动")
        return true
    }
    
    func applicationWillTerminate(_ application: UIApplication) {
        // App 即将退出
        print("DanceMirror App 即将退出")
    }
}
