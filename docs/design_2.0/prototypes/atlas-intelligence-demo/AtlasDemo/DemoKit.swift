import SwiftUI
import BoopDesign

// The demo's own frame: a page with the kit's hero panel, the state chips, and the dashed „Bemutató" note that says what
// the state shows. Everything inside the content area is drawn with the kit as the app would draw it.

/// One state of a demo screen. `note` says in plain words what the owner sees; `fix` names a final-review fix it proves.
protocol DemoState: CaseIterable, Hashable, RawRepresentable where RawValue == String, AllCases: RandomAccessCollection {
    var label: String { get }
    var note: String { get }
    var fix: String? { get }
}

extension DemoState {
    var fix: String? { nil }
    /// The state a screen opens in: the hub's link or the launch flag, else `fallback`.
    @MainActor static func initial(_ fallback: Self) -> Self { DemoNav.take().flatMap(Self.init(rawValue:)) ?? fallback }
}

struct DemoPage<S: DemoState, Content: View>: View {
    let screen: DemoScreen
    @Binding var state: S
    var tone: VKHeroTone? = nil
    @ViewBuilder let content: (S) -> Content
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: VK.gap) {
                    hero.id("top")
                    VStack(spacing: VK.gap) {
                        DemoExplain(note: state.note, fix: state.fix)
                        content(state).id("content")
                    }
                    .padding(.horizontal, 16)
                    .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: state)
                }
                .padding(.bottom, 60)
            }
            .scrollIndicators(.hidden)
            .task {
                guard let anchor = UserDefaults.standard.string(forKey: "demoScroll") else { return }
                try? await Task.sleep(for: .milliseconds(700))
                proxy.scrollTo(anchor, anchor: .top)
            }
        }
        .background(VK.ground.ignoresSafeArea())
        .vkPageBar(onBack: { dismiss() })
        .vkScheme()
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                DemoBadgeView(badge: screen.badge)
                Text(screen.title).font(.title.weight(.bold)).foregroundStyle(VK.ink)
                    .accessibilityAddTraits(.isHeader).fixedSize(horizontal: false, vertical: true)
                Text(screen.line).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
            DemoStateChips(state: $state)
        }
        .padding(.horizontal, 16).padding(.top, 58).padding(.bottom, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { VKHeroPanel(tone: tone ?? screen.tone) }
    }
}

/// The states of a screen as a row of chips („Állapot").
struct DemoStateChips<S: DemoState>: View {
    @Binding var state: S
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Állapot").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(Array(S.allCases), id: \.self) { s in
                            VKChip(s.label, on: s == state) { state = s }.id(s)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
                .onAppear { proxy.scrollTo(state, anchor: .center) }
                .onChange(of: state) { withAnimation(.smooth(duration: 0.3)) { proxy.scrollTo(state, anchor: .center) } }
            }
        }
    }
}

/// The demo-only note (dashed, so it never passes for part of the app): what this state shows, and the fix it proves.
struct DemoExplain: View {
    let note: String
    var fix: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "rectangle.dashed").font(.caption.weight(.bold))
                Text("Bemutató").font(.caption.weight(.bold))
            }
            .foregroundStyle(VK.ink3)
            Text(note).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            if let fix {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    DemoTag("Javítva", color: VK.better)
                    Text(fix).font(.footnote.weight(.medium)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 18).strokeBorder(VK.ink3, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
        }
        .accessibilityElement(children: .combine)
    }
}

enum DemoBadge { case new, improved, safety }

struct DemoBadgeView: View {
    let badge: DemoBadge
    var body: some View {
        switch badge {
        case .new: DemoTag("Új képesség", color: VK.alvas2)
        case .improved: DemoTag("Meglévő, javítva", color: VK.regen2)
        case .safety: DemoTag("Biztonság", color: VK.terheles2)
        }
    }
}

/// A small capsule label.
struct DemoTag: View {
    let text: String
    let color: Color
    init(_ text: String, color: Color) { self.text = text; self.color = color }
    var body: some View {
        Text(text).font(.caption.weight(.semibold)).foregroundStyle(color)
            .padding(.horizontal, 9).padding(.vertical, 4)
            .background(Capsule().fill(color.opacity(0.16)))
            .overlay(Capsule().strokeBorder(color.opacity(0.35), lineWidth: 1))
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Uncertainty, offline, switched-off data, errors, loading

enum DemoUncertainty {
    case low, moderate, high, insufficient
    var label: String {
        switch self {
        case .low: "Elég biztos"
        case .moderate: "Közepesen biztos"
        case .high: "Bizonytalan"
        case .insufficient: "Kevés adat"
        }
    }
    var color: Color {
        switch self {
        case .low: VK.better
        case .moderate: VK.terheles2
        case .high: VK.worse
        case .insufficient: VK.ink2
        }
    }
}

struct UncertaintyChip: View {
    let level: DemoUncertainty
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: level == .low ? "checkmark.seal" : "questionmark.circle").font(.caption2.weight(.bold))
            Text(level.label).font(.caption.weight(.semibold))
        }
        .foregroundStyle(level.color)
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(Capsule().fill(level.color.opacity(0.14)))
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityLabel("Bizonyosság: \(level.label)")
    }
}

/// „Nincs internet" line over a screen that shows its last saved copy.
struct DemoOfflineLine: View {
    let text: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "wifi.slash").font(.footnote.weight(.semibold))
            Text(text).font(.footnote.weight(.medium)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .foregroundStyle(VK.ink2)
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(Capsule().fill(VK.track))
    }
}

/// A data category the owner switched off: says what is left out and offers the setting.
struct DemoDataOffCard: View {
    let domain: String
    let text: String
    var body: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "eye.slash").font(.headline).foregroundStyle(VK.ink2)
                    Text("Kikapcsolva: \(domain)").font(.headline).foregroundStyle(VK.ink)
                }
                Text(text).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                VKButton("Adathasználat beállítása", primary: false, icon: "slider.horizontal.3", height: 44) {}.vkHug()
            }
        }
    }
}

/// A load that failed, with a retry.
struct DemoErrorCard: View {
    let title: String
    let line: String
    var body: some View { VKBlockState(title: title, failed: line, retry: {}) }
}

/// The loading look: the kit's skeleton cards.
struct DemoLoading: View {
    let label: String
    var heights: [CGFloat] = [150, 110, 110]
    var body: some View { VKSkeletonList(label, heights: heights) }
}

/// A plain „what it is / what it is not" line in small print (disclaimers, limits).
struct DemoFinePrint: View {
    let text: String
    var icon = "info.circle"
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: icon).font(.footnote).foregroundStyle(VK.ink3)
            Text(text).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
