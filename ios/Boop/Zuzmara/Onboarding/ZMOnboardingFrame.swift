import SwiftUI
import BoopCore
import BoopDesign

// Atlas · Zúzmara onboarding (mezo-r36n9.439 §5): "Atlas megrajzolja a tájadat". One frame for the four first-run
// steps — a winter window at the top that is drawn out step by step, the step dots, the question, the content and the
// primary action pinned at the bottom.

/// The four steps and the landscape each one draws.
enum ZMOnbStage: Int, CaseIterable {
    case rolad = 1, suly, health, koszones

    /// The inner weather of the window at this stage: 1–2 a hushed twilight, 3 the night with the cabin's windows lit
    /// (`lights`: 0 until the data comes, then it follows the backfill), 4 sunrise with alpenglow.
    func weather(lights: Double) -> ZMWeather {
        switch self {
        case .rolad: ZMWeather(sun: 0.3, clouds: 0.1, wind: 0.04, fog: 0.22, dawn: 0.28)
        case .suly: ZMWeather(sun: 0.3, clouds: 0.1, wind: 0.04, fog: 0.12, dawn: 0.22)
        case .health: ZMWeather(sun: 0.3, clouds: 0.05, wind: 0.03, fog: 0.05, dawn: 0.05, lights: lights)
        case .koszones: ZMWeather(sun: 0.55, clouds: 0.08, wind: 0.03, fog: 0.1, dawn: 0.38, lights: 0.7, glow: 0.9)
        }
    }
}

/// The stage the last onboarding window showed: each step is its own view, so the next window starts from it and
/// draws on to its own — the landscape keeps growing instead of restarting.
@MainActor enum ZMOnbStageMemory { static var last = 0 }

/// The window picture alone: the Ma scene at `stage`, drawn in on appearing.
struct ZMOnbWindowArt: View {
    let stage: ZMOnbStage
    var lights: Double = 0
    @State private var shown: Int

    init(stage: ZMOnbStage, lights: Double = 0) {
        self.stage = stage; self.lights = lights
        _shown = State(initialValue: ZMOnbStageMemory.last == 0 ? 0 : min(ZMOnbStageMemory.last, stage.rawValue))
    }

    var body: some View {
        ZMDrawnScene(scene: .ma, weather: ZMOnbStage(rawValue: max(shown, 1))?.weather(lights: lights) ?? stage.weather(lights: lights),
                     stage: shown)
            .onAppear {
                shown = stage.rawValue
                ZMOnbStageMemory.last = stage.rawValue
            }
            .onChange(of: stage) { _, s in shown = s.rawValue; ZMOnbStageMemory.last = s.rawValue }
    }
}

struct ZMOnboardingFrame<Content: View, Footer: View>: View {
    let stage: ZMOnbStage
    let eyebrow: String
    let title: String
    let sub: String
    var lights: Double = 0
    var onBack: (() -> Void)?
    let content: Content
    let footer: Footer
    @Environment(\.dynamicTypeSize) private var type

    init(stage: ZMOnbStage, eyebrow: String, title: String, sub: String, lights: Double = 0, onBack: (() -> Void)? = nil,
         @ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {
        self.stage = stage; self.eyebrow = eyebrow; self.title = title; self.sub = sub; self.lights = lights
        self.onBack = onBack; self.content = content(); self.footer = footer()
    }

    var body: some View {
        GeometryReader { geo in
            let top = geo.safeAreaInsets.top
            let compact = geo.size.height < 720 || type.isAccessibilitySize
            let h: CGFloat = type.isAccessibilitySize ? 104 : (compact ? 150 : 220)
            VStack(spacing: 0) {
                Color.clear.frame(height: h)
                    .overlay(alignment: .bottom) { ZMOnbStepDots(current: stage.rawValue, total: ZMOnbStage.allCases.count).padding(.bottom, 12) }
                    .overlay(alignment: .topLeading) { backButton }
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 6) {
                            ZMLabel(eyebrow, ink: .accent)
                            Text(title).font(.largeTitle.weight(.light)).zmInk(.primary)
                                .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                            Text(sub).font(.subheadline).zmInk(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                        content
                    }
                    .padding(.horizontal, ZM.margin).padding(.top, 20).padding(.bottom, 24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollIndicators(.hidden)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    VStack(spacing: 4) { footer }
                        .padding(.horizontal, ZM.margin).padding(.top, 12).padding(.bottom, 8)
                        .background(alignment: .top) {
                            LinearGradient(colors: [ZM.ground2.opacity(0), ZM.ground2], startPoint: .top, endPoint: .init(x: 0.5, y: 0.35))
                                .padding(.top, -14)
                        }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(alignment: .top) {
                ZMOnbWindowArt(stage: stage, lights: lights)
                    .frame(height: h + top)
                    .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 30, bottomTrailingRadius: 30, style: .continuous))
                    .overlay(alignment: .bottom) {
                        LinearGradient(colors: [.clear, ZMOnbScrim.ink.opacity(0.35)], startPoint: .top, endPoint: .bottom).frame(height: 56)
                            .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 30, bottomTrailingRadius: 30, style: .continuous))
                    }
                    .shadow(color: ZM.milkShade, radius: 8, y: 3)
                    .ignoresSafeArea(edges: .top)
            }
        }
        .background { ZMGround().ignoresSafeArea() }
    }

    @ViewBuilder private var backButton: some View {
        if let onBack {
            Button(action: onBack) {
                ZMGlyphView(.back, size: 18, weight: 1.8).foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(ZMOnbScrim.ink.opacity(0.35)))
                    .overlay(Circle().strokeBorder(.white.opacity(0.22), lineWidth: 1))
            }
            .buttonStyle(ZMPressStyle(tick: false))
            .padding(.leading, 12).padding(.top, 6)
            .accessibilityLabel("Vissza")
        }
    }
}
