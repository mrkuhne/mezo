import SwiftUI

/// The frame of every Gleccser deep page (mezo-r36n9.430): one short row — back, the page's name, one optional
/// action — then the content on the page's sky. The main pages carry no title (owner, 2026-12-13); a deep page names
/// itself because it is reached from many places and must say where you are.
public struct GLDetailScaffold<Content: View, Trailing: View>: View {
    let title: String
    let tint: GLTint
    let onBack: () -> Void
    let trailing: Trailing
    let content: Content

    public init(_ title: String, tint: GLTint, onBack: @escaping () -> Void,
                @ViewBuilder trailing: () -> Trailing = { EmptyView() }, @ViewBuilder content: () -> Content) {
        self.title = title; self.tint = tint; self.onBack = onBack; self.trailing = trailing(); self.content = content()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: GL.s6) { content }
                .padding(.horizontal, GL.margin)
                .padding(.top, 8)
                .padding(.bottom, 60)
        }
        .scrollIndicators(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .safeAreaBar(edge: .top, spacing: 0) {
            ZStack {
                Text(title).font(GLType.strong).foregroundStyle(GL.ink).lineLimit(1).minimumScaleFactor(0.8)
                    .padding(.horizontal, 64)
                    .accessibilityAddTraits(.isHeader)
                HStack {
                    GlassEffectContainer { GLIconButton("chevron.backward", label: "Vissza", action: onBack) }
                    Spacer(minLength: 0)
                    GlassEffectContainer { trailing }
                }
            }
            .padding(.horizontal, GL.margin)
            .frame(height: 52)
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        }
        .background { GLAtmosphere(tint: tint) }
        .toolbar(.hidden, for: .navigationBar)
    }
}
