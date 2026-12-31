import SwiftUI

// MARK: - Ground

/// Very soft lights in the page hue that drift slower than the scroll (spec §5.1b).
public struct FloatingLights: View {
    let hue: Hue
    public init(hue: Hue) { self.hue = hue }
    public var body: some View {
        GeometryReader { g in
            ZStack {
                light(360, g.size.width * 0.15, 60, 0.30)
                light(300, g.size.width * 0.85, g.size.height * 0.45, 0.24)
                light(380, g.size.width * 0.3, g.size.height * 0.85, 0.20)
            }
            .frame(width: g.size.width, height: g.size.height)
            .visualEffect { c, proxy in c.offset(y: -proxy.frame(in: .scrollView).minY * 0.35) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
    private func light(_ size: CGFloat, _ x: CGFloat, _ y: CGFloat, _ o: Double) -> some View {
        Circle().fill(hue.glow.opacity(o)).frame(width: size, height: size).blur(radius: size * 0.33).position(x: x, y: y)
    }
}

/// The deep-hue ground under every page (never black).
public struct NKGround: View {
    let sky: NKSky
    @Environment(\.nkRoomLook) private var look
    public init(hue: Hue) { self.sky = .hue(hue) }
    public init(sky: NKSky) { self.sky = sky }
    public var body: some View {
        LinearGradient(colors: look.ground ?? NK.deepGround(sky), startPoint: .top, endPoint: .bottom).ignoresSafeArea()
    }
}

// MARK: - Pages

public extension View {
}

// MARK: - Shared backdrop (one landscape across the five domains)

public extension EnvironmentValues {
}

private struct NKInitialScrollKey: EnvironmentKey { static let defaultValue: CGFloat? = nil }
public extension EnvironmentValues {
    /// Opens tab pages scrolled to this offset (simulator review of the lower sections); nil = the top.
    var nkInitialScrollY: CGFloat? {
        get { self[NKInitialScrollKey.self] }
        set { self[NKInitialScrollKey.self] = newValue }
    }
}

/// A detail sheet: 170 pt painted band with eyebrow + title, glass cards below.
/// Present with `.presentationDetents([.medium, .large])`, `.presentationBackground(NK.ground)`, `.presentationCornerRadius(34)`.
public struct NKSheetFrame<Content: View>: View {
    @Environment(\.nkRoomLook) private var look
    /// Without a picture the title keeps whatever scale factor the caller set, as before.
    @Environment(\.minimumScaleFactor) private var inheritedScale
    let hue: Hue, eyebrow: String, title: String, content: Content
    /// The glass close top-right (owner 2026-11-24, `mezo-r36n9.156`): every sheet has a way out that is not a
    /// drag — a tall sheet's drag competes with its scroll, and a medium one only steps down.
    let closable: Bool
    /// The character's picture in the painted band, beside the title; nil = words only.
    let scene: String?
    @Environment(\.dismiss) private var dismiss
    /// Simulator review (`-previewScroll`): the sheet opens scrolled, like the area pages.
    @Environment(\.nkInitialScrollY) private var initialScrollY
    @State private var position = ScrollPosition()
    public init(hue: Hue, eyebrow: String, title: String, closable: Bool = true, scene: String? = nil, @ViewBuilder content: () -> Content) {
        self.hue = hue; self.eyebrow = eyebrow; self.title = title; self.closable = closable; self.scene = scene; self.content = content()
    }
    public var body: some View {
        sheet
            .overlay(alignment: .topTrailing) {
                if closable { NKCloseButton { dismiss() }.padding(.top, 12).padding(.trailing, 12) }
            }
    }
    private var sheet: some View {
        ScrollView {
            VStack(spacing: 0) {
                ZStack(alignment: .bottomLeading) {
                    Color.clear.frame(height: 170).overlay {
                        // The Kaja shine (mezo-r36n9.298) has no painted sky: a soft glow of its accent over the grey.
                        if look.card?.shine == true, let accent = look.accent {
                            RadialGradient(colors: [accent.opacity(0.34), accent.opacity(0.08), .clear],
                                           center: .init(x: 0.25, y: 0), startRadius: 4, endRadius: 320)
                        } else {
                            PaintedLandscape(hue: hue)
                        }
                    }.clipped()
                        .overlay(LinearGradient(colors: [.clear, look.ground?.first ?? NK.ground], startPoint: .center, endPoint: .bottom))
                        .overlay {
                            if let shade = look.headShade {
                                LinearGradient(stops: [.init(color: shade.opacity(0), location: 0.3), .init(color: shade, location: 0.62)],
                                               startPoint: .top, endPoint: .bottom)
                                    .allowsHitTesting(false)
                            }
                        }
                    HStack(alignment: .bottom, spacing: 8) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(eyebrow.uppercased()).nkFont(12, .medium, design: .monospaced).tracking(1.6).foregroundStyle(VK.fg.opacity(0.75))
                            // Past accessibility1 a long word („Beállítások") breaks mid-word.
                            Text(title).nkFont(34, design: .serif).foregroundStyle(VK.fg)
                                .minimumScaleFactor(scene == nil ? inheritedScale : 0.7)
                                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        }
                        .padding(.bottom, 8)
                        if let scene {
                            Spacer(minLength: 0)
                            PCHeadFigure(scene, height: 142, maxWidth: 146).padding(.trailing, closable ? 36 : 0)
                        }
                    }
                    .padding(.horizontal, 22)
                }
                VStack(spacing: 12) { content }.padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 40)
            }
        }
        .scrollPosition($position)
        .task { if let y = initialScrollY { try? await Task.sleep(for: .seconds(2)); position.scrollTo(y: y) } }
        .scrollIndicators(.hidden)
        .background(look.ground.map { AnyShapeStyle(LinearGradient(colors: $0, startPoint: .top, endPoint: .bottom)) } ?? AnyShapeStyle(NK.ground))
        .vkScheme()
    }
}

/// A sheet's own way out: a glass circle with a hairline cross, drawn (the canon allows no SF Symbol here), the
/// Liquid Glass close every iOS 26 sheet carries top-right. 44 pt to the finger, 36 pt to the eye.
public struct NKCloseButton: View {
    let action: @MainActor @Sendable () -> Void
    public init(action: @escaping @MainActor @Sendable () -> Void) { self.action = action }
    public var body: some View {
        Button(action: action) {
            Canvas { ctx, s in
                var p = Path()
                p.move(to: CGPoint(x: 0, y: 0)); p.addLine(to: CGPoint(x: s.width, y: s.height))
                p.move(to: CGPoint(x: s.width, y: 0)); p.addLine(to: CGPoint(x: 0, y: s.height))
                ctx.stroke(p, with: .color(VK.fg), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            }
            .frame(width: 11, height: 11)
            .frame(width: 36, height: 36)
            .glassEffect(.regular.interactive(), in: .circle)
            .frame(width: 44, height: 44)
            .contentShape(Circle())
        }
        .buttonStyle(PCPlain())
        .accessibilityLabel("Bezárom")
    }
}
