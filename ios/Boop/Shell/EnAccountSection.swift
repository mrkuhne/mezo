import SwiftUI
import BoopCore
import BoopDesign

/// Én: who is signed in; the sign-out confirmation lives on the account sheet.
struct EnAccountSection: View {
    let me: Me
    @Binding var asking: Bool

    var body: some View {
        VKCard(padding: 20) {
            VStack(alignment: .leading, spacing: 16) {
                Text("A fiókod").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                HStack(spacing: 14) {
                    Text(String(me.name.prefix(1))).font(.system(.title2, design: .rounded).weight(.semibold)).foregroundStyle(VK.ink)
                        .frame(width: 54, height: 54)
                        .background(Circle().fill(VK.alvas.opacity(0.35)))
                        .overlay(Circle().strokeBorder(.white.opacity(0.14)))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(me.name).font(.headline).foregroundStyle(VK.ink)
                        Text(me.email).font(.subheadline).foregroundStyle(VK.ink2)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
                VKButton("Kijelentkezés", primary: false) { asking = true }
            }
        }
    }
}
