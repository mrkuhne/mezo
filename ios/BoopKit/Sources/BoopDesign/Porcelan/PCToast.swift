import SwiftUI

/// **The toast of Atlas · Porcelán**: a raised porcelain capsule that slides in from the top for 2.2 s („Víz ·
/// hozzáadva"), with a success haptic, or the error one when it says that something did not work. With an action („Visszavonom") it stays 6 s and the action is a capsule at its
/// end. Zárás Z5 (`mezo-r36n9.421.76`): `vkToast` / `nkToast` show this face too, so every page that says something
/// says it the same way.
public struct PCToast: ViewModifier {
    @Binding var text: String?
    var action: String?
    var onAction: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(text: Binding<String?>, action: String? = nil, onAction: @escaping () -> Void = {}) {
        _text = text; self.action = action; self.onAction = onAction
    }

    /// How long a toast stays: an action needs time to be read and reached.
    public static func seconds(action: String?) -> Double { action == nil ? 2.2 : 6 }

    /// A toast that says something did not work is felt as an error. Pages pass only the sentence, so the words decide.
    nonisolated static func haptic(for text: String) -> PCHaptic {
        let failed = ["nem sikerült", "nem tud", "nem érem el", "nem találom", "nem fogadta el", "nem adta oda", "nem értettem",
                      "nem lehet", "nem változott", "nem történt semmi", "nem indít", "nincs net", "net nélkül", "csak nettel",
                      "internet kell", "internetet kér", "nincs engedélyezve", "nincs edzés", "nincs edzőtermi", "nincs mit",
                      "nincs mögé", "próbáld újra", "kérj új vázlatot", "lejárt a bejelentkezésed", "elakadt", "kevés a kredit",
                      "már fut", "most fut", "fejezd be előbb", "már megvolt —", "csak futó", "belecsúszna", "túl nagy", "legfeljebb",
                      "karakter között"]
        let said = text.lowercased(with: Locale(identifier: "hu_HU"))
        return failed.contains { said.contains($0) } ? .error : .success
    }

    public func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let t = text {
                    let stacked = typeSize.isAccessibilitySize && action != nil
                    let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
                    layout {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill").font(.subheadline).foregroundStyle(PC.better)
                                .accessibilityHidden(true)
                            Text(t).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(stacked ? 4 : 3).minimumScaleFactor(0.8)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if let action {
                            Button {
                                onAction()
                                withAnimation(.easeInOut) { text = nil }
                            } label: {
                                Text(action).font(.system(.subheadline, design: .rounded).weight(.bold))
                                    .foregroundStyle(PC.onAction).lineLimit(1).minimumScaleFactor(0.7)
                                    .padding(.horizontal, 14).frame(minHeight: 44)
                                    .background(Capsule().fill(PC.action))
                            }
                            .buttonStyle(PCPress(.primary))
                        }
                    }
                    .padding(.leading, 16).padding(.trailing, action == nil || stacked ? 16 : 6).padding(.vertical, stacked ? 12 : 6)
                    .frame(minHeight: 48)
                    // the surface is a background that takes no touches, so the action gets its taps
                    .background { PCRaised(radius: 26, floating: true).allowsHitTesting(false) }
                    .padding(.top, 6).padding(.horizontal, 16)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                    .accessibilityElement(children: .combine)
                    .task(id: t) {
                        try? await Task.sleep(for: .seconds(Self.seconds(action: action)))
                        withAnimation(.easeInOut) { if text == t { text = nil } }
                    }
                }
            }
            .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.8), value: text)
            .onChange(of: text) { if let text { PCHaptics.play(Self.haptic(for: text)) } }
    }
}

public extension View {
}
