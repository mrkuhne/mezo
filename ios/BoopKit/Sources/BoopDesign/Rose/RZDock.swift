import SwiftUI

/// One place in the dock.
public struct RZDockItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let symbol: String
    public init(id: String, title: String, symbol: String) { self.id = id; self.title = title; self.symbol = symbol }
}

/// **The dock** — three pieces of pearl glass floating over the page, as in the reference: the five places, the
/// Atlas medallion, and the copper „+".
///
/// It has two states and moves between them as one continuous, interruptible spring:
/// - **open**: five labelled places · the Atlas medallion · „+"
/// - **folded** (the reader is going down the page): the places fold to the left into the icon of the place you are
///   on · the medallion stretches into the long „Kérdezd Atlastól" field with the microphone · „+" stays.
/// A tap on the folded icon, or scrolling back up, opens it again.
public struct RZDock: View {
    let items: [RZDockItem]
    let selected: String
    let folded: Bool
    let onSelect: (String) -> Void
    let onOpen: () -> Void
    let onAsk: () -> Void
    let onMic: () -> Void
    let onPlus: () -> Void
    @Namespace private var ns
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(items: [RZDockItem], selected: String, folded: Bool, onSelect: @escaping (String) -> Void,
                onOpen: @escaping () -> Void, onAsk: @escaping () -> Void, onMic: @escaping () -> Void, onPlus: @escaping () -> Void) {
        self.items = items; self.selected = selected; self.folded = folded; self.onSelect = onSelect; self.onOpen = onOpen
        self.onAsk = onAsk; self.onMic = onMic; self.onPlus = onPlus
    }

    private let height: CGFloat = 62

    public var body: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                places
                ask
                plus
            }
        }
        .padding(.horizontal, 12)
        .animation(reduceMotion ? .easeOut(duration: 0.18) : RZMotion.nav, value: folded)
        .animation(reduceMotion ? nil : RZMotion.component, value: selected)
        .sensoryFeedback(.selection, trigger: selected)
        .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: folded)
    }

    // MARK: the places

    private var places: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                if !folded || item.id == selected {
                    place(item).transition(.opacity.combined(with: .scale(scale: 0.5, anchor: .leading)))
                }
            }
        }
        .padding(.horizontal, folded ? 0 : 5)
        .frame(maxWidth: folded ? height : .infinity)
        .frame(height: height)
        .glassEffect(.regular.interactive(), in: .capsule)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(folded ? "Menü, összecsukva" : "Főoldalak")
    }

    private func place(_ item: RZDockItem) -> some View {
        let on = item.id == selected
        return Button { if folded { onOpen() } else { onSelect(item.id) } } label: {
            VStack(spacing: 3) {
                Image(systemName: item.symbol).font(.system(size: 19, weight: on ? .semibold : .regular))
                    .symbolVariant(on ? .fill : .none)
                    .frame(height: 22)
                if !folded {
                    Text(item.title).font(.system(size: 10, weight: on ? .bold : .medium)).lineLimit(1).fixedSize()
                }
            }
            .foregroundStyle(on ? RZ.copperText : RZ.ink2)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background {
                if on && !folded {
                    Capsule().fill(RZ.copper.opacity(0.16))
                        .overlay(Capsule().strokeBorder(RZ.copper.opacity(0.35), lineWidth: 0.8))
                        .matchedGeometryEffect(id: "on", in: ns)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(RZPress(tick: false, scale: 0.92))
        .accessibilityLabel(folded ? "\(item.title), a menü megnyitása" : item.title)
        .accessibilityAddTraits(on && !folded ? .isSelected : [])
        .accessibilityShowsLargeContentViewer { Label(item.title, systemImage: item.symbol) }
    }

    // MARK: Atlas

    private var ask: some View {
        HStack(spacing: 0) {
            Button(action: onAsk) {
                HStack(spacing: 10) {
                    if folded {
                        RZEmblem(size: 30, filled: true)
                        Text("Kérdezd Atlastól").font(.subheadline).foregroundStyle(RZ.ink2).lineLimit(1).minimumScaleFactor(0.8)
                            .transition(.opacity)
                        Spacer(minLength: 0)
                    } else {
                        VStack(spacing: 3) {
                            RZEmblem(size: 24, filled: true).frame(height: 24)
                            Text("Atlas").font(.system(size: 10, weight: .semibold)).foregroundStyle(RZ.copperText).fixedSize()
                        }
                    }
                }
                .padding(.leading, folded ? 14 : 0)
                .frame(maxWidth: .infinity, minHeight: height, alignment: folded ? .leading : .center)
                .contentShape(.rect)
            }
            .buttonStyle(RZPress(scale: 0.97))
            .accessibilityLabel("Kérdezd Atlastól")
            .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
            if folded {
                Button(action: onMic) {
                    Image(systemName: "mic").font(.body.weight(.medium)).foregroundStyle(RZ.copperText)
                        .frame(width: 48, height: height).contentShape(.rect)
                }
                .buttonStyle(RZPress())
                .accessibilityLabel("Beszélj Atlasszal")
                .transition(.opacity.combined(with: .scale(scale: 0.6)))
            }
        }
        .frame(maxWidth: folded ? .infinity : height + 4)
        .frame(height: height)
        .glassEffect(.regular.interactive(), in: .capsule)
    }

    // MARK: +

    private var plus: some View {
        Button(action: onPlus) {
            Image(systemName: "plus").font(.system(size: 22, weight: .semibold)).foregroundStyle(RZ.onMetal)
                .frame(width: height, height: height)
                .background {
                    Circle().fill(RZ.metal)
                        .overlay(Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0), .black.opacity(0.14)],
                                                                      startPoint: .top, endPoint: .bottom), lineWidth: 1.2))
                        .shadow(color: Color(hex: 0x8A4B2A).opacity(0.35), radius: 10, x: 0, y: 6)
                }
                .contentShape(Circle())
        }
        .buttonStyle(RZPress(scale: 0.9))
        .accessibilityLabel("Rögzítés")
        .accessibilityHint("Megnyitja a gyors rögzítést")
    }
}

/// Under the dock, over the page: the page dissolves into the ground so nothing busy reads through the glass.
public struct RZDockFloor: View {
    public init() {}
    public var body: some View {
        LinearGradient(stops: [.init(color: RZ.groundLow.opacity(0), location: 0),
                               .init(color: RZ.groundLow.opacity(0.82), location: 0.45),
                               .init(color: RZ.groundLow, location: 0.78)],
                       startPoint: .top, endPoint: .bottom)
            .frame(height: 150)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
