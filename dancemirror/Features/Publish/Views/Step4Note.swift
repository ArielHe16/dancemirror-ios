//
//  Step4Note.swift
//  DanceMirror
//
//  步骤4：复盘心得
//

import SwiftUI

struct Step4Note: View {
    @Binding var note: String

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            PublishSectionHeader(
                title: "复盘心得",
                subtitle: "记录这节课的感受、要改的点或下次目标",
                icon: nil
            )

            VStack(alignment: .trailing, spacing: 8) {
                ZStack(alignment: .topLeading) {
                    if note.isEmpty {
                        Text("今天学到了什么？有哪些动作需要重点打磨？")
                            .font(.subheadline)
                            .foregroundColor(Color.textSecondary.opacity(0.72))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 14)
                    }

                    TextEditor(text: $note)
                        .font(.subheadline)
                        .foregroundColor(.textPrimary)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 150)
                        .padding(10)
                        .background(Color.clear)
                        .textContentType(.none)
                        .toolbar {
                            ToolbarItemGroup(placement: .keyboard) {
                                Spacer()
                                Button("完成") {
                                    UIApplication.shared.sendAction(
                                        #selector(UIResponder.resignFirstResponder),
                                        to: nil, from: nil, for: nil
                                    )
                                }
                                .fontWeight(.semibold)
                            }
                        }
                }
                .background(Color.themeSoftSurface.opacity(0.72))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(
                            note.count > 200 ? Color.themeAction.opacity(0.7) : Color.themeSubtleBorder,
                            lineWidth: 1
                        )
                )

                Text("\(note.count)/200")
                    .font(.caption)
                    .foregroundColor(note.count > 200 ? .themeAction : .textSecondary)
            }

            PublishInfoCard(title: "复盘思路", icon: "lightbulb") {
                VStack(alignment: .leading, spacing: 4) {
                    NoteBulletPoint(text: "今天最大的收获是什么？")
                    NoteBulletPoint(text: "哪个动作还不到位，下次重点练？")
                    NoteBulletPoint(text: "对自己说一句下次训练的目标")
                }
                .padding(.leading, 20)
            }

            PublishSkipHint()
        }
        .padding()
    }
}

private struct NoteBulletPoint: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•")
                .font(.caption)
                .foregroundColor(.textSecondary)
            Text(text)
                .font(.caption)
                .foregroundColor(.textSecondary)
        }
    }
}

#Preview {
    Step4Note(note: .constant(""))
}
