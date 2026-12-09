//
//  PublishButton.swift
//  DanceMirror
//
//  中间发布按钮（+）
//

import SwiftUI

struct PublishButton: View {
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            ZStack {
                // 背景圆形
                Circle()
                    .fill(Color.themePrimary)
                    .frame(width: 60, height: 60)
                    .shadow(color: Color.themePrimary.opacity(0.4), radius: 8, y: 4)
                
                // 加号图标
                Image(systemName: "plus")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)
            }
        }
    }
}

#Preview {
    PublishButton(action: {})
        .padding()
}
