//
//  ContentView.swift
//  DanceMirror
//
//  主内容视图 - 单页架构
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @State private var showSidebar = false
    @State private var showPublishSheet = false
    @State private var showComputerSync = false
    @State private var timelineMode: TimelineMode = .list
    
    enum TimelineMode {
        case list
        case grid
    }
    
    var body: some View {
        NavigationStack {
            ZStack(alignment: .leading) {
                // 主内容
                ZStack(alignment: .bottom) {
                    // 时间线内容
                    TimelineViewSwitcher(mode: timelineMode)
                    
                    // 底部悬浮发布按钮
                    PublishFloatingButton(action: {
                        showPublishSheet = true
                    })
                }
                .navigationTitle("时间线")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button {
                            showSidebar.toggle()
                        } label: {
                            Image(systemName: "line.3.horizontal")
                                .font(.title3)
                        }
                    }
                    
                    if !showSidebar {
                        ToolbarItem(placement: .principal) {
                            Picker("视图模式", selection: $timelineMode) {
                                Text("时间线").tag(TimelineMode.list)
                                Text("视频网格").tag(TimelineMode.grid)
                            }
                            .pickerStyle(.segmented)
                            .frame(maxWidth: 200)
                        }
                    }
                }
                .offset(x: showSidebar ? 300 : 0)
                .scaleEffect(showSidebar ? 0.9 : 1.0)
                .animation(.easeInOut(duration: 0.3), value: showSidebar)
                
                // 侧边栏遮罩
                if showSidebar {
                    Color.black.opacity(0.3)
                        .ignoresSafeArea()
                        .onTapGesture {
                            showSidebar = false
                        }
                        .transition(.opacity)
                }
                
                // 侧边栏
                if showSidebar {
                    SidebarView(onDismiss: {
                        showSidebar = false
                    }, onOpenComputerSync: {
                        showSidebar = false
                        showComputerSync = true
                    })
                    .frame(width: 300)
                    .transition(.move(edge: .leading))
                }
            }
            .sheet(isPresented: $showPublishSheet) {
                PublishSheetView()
            }
            .sheet(isPresented: $showComputerSync) {
                NavigationStack {
                    SyncSettingsView()
                }
            }
        }
    }
}

// MARK: - 时间线模式切换器

struct TimelineViewSwitcher: View {
    let mode: ContentView.TimelineMode
    
    var body: some View {
        Group {
            switch mode {
            case .list:
                TimelineListView()
            case .grid:
                VideoGridView()
            }
        }
    }
}

// MARK: - 底部浮动发布按钮

struct PublishFloatingButton: View {
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(Color.themePrimary)
                    .frame(width: 56, height: 56)
                    .shadow(color: Color.themePrimary.opacity(0.4), radius: 8, y: 4)
                
                Image(systemName: "plus")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)
            }
        }
        .padding(.bottom, 30)
        .frame(maxWidth: .infinity, alignment: .center)
        .background(Color.clear)
        .ignoresSafeArea(edges: .bottom)
    }
}

#Preview {
    ContentView()
        .modelContainer(for: TrainingRecord.self, inMemory: true)
}
