//
//  SettingsView.swift
//  DanceMirror
//
//  设置页面
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            List {
                // 数据管理
                Section {
                    NavigationLink {
                        SyncSettingsView()
                    } label: {
                        Label("数据管理", systemImage: "externaldrive.fill.badge.icloud")
                    }
                } header: {
                    Text("数据管理")
                }
                
                // 关于
                Section {
                    HStack {
                        Text("版本")
                        Spacer()
                        Text(AppConstants.appVersion)
                            .foregroundColor(.secondary)
                    }
                    
                    Button {
                        openURL(AppConstants.feedbackSurveyURL)
                    } label: {
                        Label("反馈建议", systemImage: "bubble.left.and.bubble.right")
                    }
                } header: {
                    Text("关于")
                }
            }
            .navigationTitle("设置")
            .background(Color(.systemGroupedBackground))
        }
    }
}

#Preview {
    SettingsView()
}
