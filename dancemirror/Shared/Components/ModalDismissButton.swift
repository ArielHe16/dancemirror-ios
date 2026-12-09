//
//  ModalDismissButton.swift
//  DanceMirror
//
//  Shared close affordance for modal sheets.
//

import SwiftUI

struct ModalDismissButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.down")
                .font(.body.weight(.medium))
                .foregroundColor(.primary)
                .frame(width: 36, height: 36)
                .background(Color(.systemBackground), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("关闭")
    }
}
