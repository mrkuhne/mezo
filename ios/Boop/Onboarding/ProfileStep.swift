import SwiftUI
import BoopCore
import BoopDesign

@MainActor func problemCard(_ text: String) -> some View {
    HStack(alignment: .top, spacing: 10) {
        Image(systemName: "exclamationmark.circle.fill").font(.body).foregroundStyle(VK.worse).accessibilityHidden(true)
        Text(text).font(.subheadline.weight(.medium)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
    }
    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(VK.worse.opacity(0.12)))
    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(VK.worse.opacity(0.6), lineWidth: 1))
    .accessibilityElement(children: .combine)
}
