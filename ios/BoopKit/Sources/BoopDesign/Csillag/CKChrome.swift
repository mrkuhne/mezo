import SwiftUI
import Observation

// MARK: - tabs

/// The five equal main pages, in bar order.
public enum CKTab: String, CaseIterable, Sendable, Identifiable {
    case ma, etel, naplo, edzes, test
    public var id: String { rawValue }
    public var title: String {
        switch self { case .ma: "Ma"; case .etel: "Étel"; case .naplo: "Napló"; case .edzes: "Edzés"; case .test: "Test" }
    }
    /// The page's quiet tint in its sky and its marks.
    public var hue: Color {
        switch self { case .ma: CK.cyan; case .etel: CK.gold; case .naplo: CK.rose; case .edzes: CK.amber; case .test: CK.mint }
    }
}

/// A tab's own glyph, drawn like a figure on a star chart: thin lines, and a point of light at each joint.
public struct CKTabGlyph: View {
    let tab: CKTab
    let lit: Bool
    let size: CGFloat
    public init(_ tab: CKTab, lit: Bool, size: CGFloat = 26) { self.tab = tab; self.lit = lit; self.size = size }

    public var body: some View {
        let g = Self.geometry(tab)
        ZStack {
            g.lines.scale(size / 24, anchor: .topLeading)
                .stroke(lit ? AnyShapeStyle(CK.ink) : AnyShapeStyle(CK.ink3), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            g.nodes.scale(size / 24, anchor: .topLeading)
                .fill(lit ? AnyShapeStyle(CK.light) : AnyShapeStyle(CK.ink3))
                .shadow(color: lit ? CK.cyan.opacity(0.8) : .clear, radius: 3)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private static func geometry(_ tab: CKTab) -> (lines: Path, nodes: Path) {
        var l = Path(), n = Path()
        func line(_ a: (CGFloat, CGFloat), _ b: (CGFloat, CGFloat)) { l.move(to: CGPoint(x: a.0, y: a.1)); l.addLine(to: CGPoint(x: b.0, y: b.1)) }
        func node(_ p: (CGFloat, CGFloat), _ r: CGFloat = 1.5) { n.addEllipse(in: CGRect(x: p.0 - r, y: p.1 - r, width: r * 2, height: r * 2)) }
        switch tab {
        case .ma:   // the sun rising over the horizon
            line((3, 17.5), (21, 17.5))
            l.addArc(center: CGPoint(x: 12, y: 17.5), radius: 5.5, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            line((12, 8.2), (12, 6)); line((5.9, 11.4), (4.3, 9.8)); line((18.1, 11.4), (19.7, 9.8))
            node((12, 4.6)); node((3.2, 8.7), 1.2); node((20.8, 8.7), 1.2)
        case .etel:   // a bowl, something rising from it
            line((3.5, 11.5), (20.5, 11.5))
            l.move(to: CGPoint(x: 5, y: 11.5))
            l.addArc(center: CGPoint(x: 12, y: 11.5), radius: 7, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: true)
            line((9, 20.5), (15, 20.5))
            line((9.5, 8.6), (9.5, 6.4)); line((14.5, 8.6), (14.5, 5.2))
            node((9.5, 5), 1.2); node((14.5, 3.8))
        case .naplo:   // an open book
            line((12, 7.2), (4.8, 6)); line((4.8, 6), (4.8, 17.4)); line((4.8, 17.4), (12, 18.8))
            line((12, 7.2), (19.2, 6)); line((19.2, 6), (19.2, 17.4)); line((19.2, 17.4), (12, 18.8))
            line((12, 7.2), (12, 18.8))
            line((14.4, 10.4), (16.9, 10)); line((14.4, 13.4), (16.9, 13))
            node((12, 5.4)); node((4.8, 6), 1.1); node((19.2, 6), 1.1)
        case .edzes:   // a barbell
            line((7, 12), (17, 12))
            line((7, 7.4), (7, 16.6)); line((17, 7.4), (17, 16.6))
            line((4, 9.6), (4, 14.4)); line((20, 9.6), (20, 14.4))
            node((7, 7.4), 1.2); node((17, 7.4), 1.2); node((7, 16.6), 1.2); node((17, 16.6), 1.2)
        case .test:   // a figure, the way constellations draw one
            l.addEllipse(in: CGRect(x: 10, y: 2.8, width: 4, height: 4))
            line((7, 10.2), (17, 10.2)); line((12, 6.8), (12, 14.6))
            line((7, 10.2), (5.4, 14.8)); line((17, 10.2), (18.6, 14.8))
            line((12, 14.6), (8.6, 21)); line((12, 14.6), (15.4, 21))
            node((7, 10.2), 1.3); node((17, 10.2), 1.3); node((12, 14.6), 1.3); node((8.6, 21), 1.2); node((15.4, 21), 1.2)
        }
        return (l, n)
    }
}

// MARK: - scroll-driven chrome

/// What the page's scrolling tells the chrome: fold the bar, show the compact header. One per shell; each page's
/// scroll view reports into it while it is the visible tab.
@MainActor @Observable
public final class CKChromeState {
    /// The tab row is folded into the active tab's star.
    public var folded = false
    /// The page has scrolled under the top row; the row closes the night over it.
    public var compact = false
    @ObservationIgnored private var anchor: CGFloat = 0
    @ObservationIgnored private var last: CGFloat = 0

    public init() {}

    /// A new page (or the top of one): everything open.
    public func reset() {
        anchor = 0; last = 0
        if folded { folded = false }
        if compact { compact = false }
    }

    public func unfold() { if folded { folded = false }; anchor = last }

    func scrolled(to y: CGFloat, limit: CGFloat) {
        let offset = min(max(y, 0), max(limit, 0))   // ignore both rubber bands
        defer { last = offset }
        let headerGone = offset > 12   // the page runs under the top row: the row gets its shade
        if headerGone != compact { compact = headerGone }
        // the direction turned: measure from here
        if (offset - last) * (last - anchor) < 0 { anchor = last }
        if !folded, offset - anchor > 36, offset > 80 { folded = true; anchor = offset }
        else if folded, anchor - offset > 36 || offset < 24 { folded = false; anchor = offset }
    }
}

private struct CKScrollSample: Equatable { var y: CGFloat; var limit: CGFloat }

public extension View {
    /// On a page's scroll view: reports its offset to the chrome (only while `active`, so a hidden tab stays quiet).
    func ckChromeScroll(_ chrome: CKChromeState?, active: Bool = true) -> some View {
        onScrollGeometryChange(for: CKScrollSample.self) { g in
            CKScrollSample(y: g.contentOffset.y + g.contentInsets.top,
                           limit: g.contentSize.height - g.containerSize.height + g.contentInsets.top + g.contentInsets.bottom)
        } action: { _, new in
            if active { chrome?.scrolled(to: new.y, limit: new.limit) }
        }
    }
}

public extension EnvironmentValues {
    /// The shell's chrome state, for pages to report scrolling into.
    @Entry var ckChrome: CKChromeState? = nil
}

// MARK: - the bar

/// **The bar** — seven controls in two rows: above, the Atlas entry („Kérdezd Atlastól" with the microphone) and the
/// `+`; below, the five pages as a row of stars. Folded (the page scrolled down) the row draws itself into the active
/// page's star on the left and the Atlas entry becomes the long field; the microphone and the `+` never leave.
/// Every frame is laid out from `folded` alone, so the spring that moves it can be turned around mid-flight.
public struct CKBar: View {
    let selected: CKTab
    let folded: Bool
    let onTab: (CKTab) -> Void
    let onUnfold: () -> Void
    let onAsk: () -> Void
    let onMic: () -> Void
    let onPlus: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.colorScheme) private var scheme

    public init(selected: CKTab, folded: Bool, onTab: @escaping (CKTab) -> Void, onUnfold: @escaping () -> Void,
                onAsk: @escaping () -> Void, onMic: @escaping () -> Void, onPlus: @escaping () -> Void) {
        self.selected = selected; self.folded = folded; self.onTab = onTab; self.onUnfold = onUnfold
        self.onAsk = onAsk; self.onMic = onMic; self.onPlus = onPlus
    }

    private let row: CGFloat = 52
    private let tabsHeight: CGFloat = 62
    private let gap: CGFloat = 8
    public static let expandedHeight: CGFloat = 122
    public static let foldedHeight: CGFloat = 52

    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack(alignment: .bottomLeading) {
                tabs(width: w)
                ask
                    .frame(width: folded ? w - (row + gap) * 2 : w - row - gap, height: row)
                    .offset(x: folded ? row + gap : 0, y: folded ? 0 : -(tabsHeight + gap))
                plus
                    .offset(x: w - row, y: folded ? 0 : -(tabsHeight + gap))
            }
            .frame(width: w, height: geo.size.height, alignment: .bottomLeading)
        }
        .frame(height: folded ? Self.foldedHeight : Self.expandedHeight)
        .animation(CK.motion(CK.navigation, reduce: reduce), value: folded)
        .animation(CK.motion(CK.component, reduce: reduce), value: selected)
        .sensoryFeedback(.selection, trigger: selected)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    // the five stars; folded, the capsule is the active one alone
    private func tabs(width w: CGFloat) -> some View {
        let slot = w / CGFloat(CKTab.allCases.count)
        return ZStack(alignment: .leading) {
            // the lens under the active page
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(CK.ink.opacity(scheme == .dark ? 0.07 : 0.055))
                .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(CK.light.opacity(0.55), lineWidth: 1) }
                .frame(width: slot - 8, height: tabsHeight - 12)
                .offset(x: CGFloat(index(selected)) * slot + 4)
                .opacity(folded ? 0 : 1)
            ForEach(CKTab.allCases) { tab in
                let on = tab == selected
                Button { folded ? onUnfold() : onTab(tab) } label: {
                    VStack(spacing: 3) {
                        CKTabGlyph(tab, lit: on, size: 26)
                        if !folded {
                            Text(tab.title)
                                .font(.ckFixed(10.5, on ? .medium : .regular))
                                .foregroundStyle(on ? CK.ink : CK.ink3)
                                .lineLimit(1).fixedSize()
                                .transition(.opacity)
                        }
                    }
                    .frame(width: folded ? row : slot, height: folded ? row : tabsHeight)
                    .contentShape(.rect)
                }
                .buttonStyle(CKPressStyle())
                .offset(x: folded ? 0 : CGFloat(index(tab)) * slot)
                .opacity(folded && !on ? 0 : 1)
                .allowsHitTesting(!folded || on)
                .accessibilityLabel(folded ? "Oldalak megnyitása, most: \(tab.title)" : tab.title)
                .accessibilityAddTraits(on && !folded ? [.isSelected] : [])
                .accessibilityHidden(folded && !on)
            }
        }
        .frame(width: folded ? row : w, height: folded ? row : tabsHeight, alignment: .leading)
        .ckChrome(in: Capsule())
        .clipShape(Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Oldalak")
    }

    private var ask: some View {
        HStack(spacing: 0) {
            Button(action: onAsk) {
                HStack(spacing: 10) {
                    CKAtlasMark(size: 17)
                    Text("Kérdezd Atlastól").font(.ckFixed(16)).foregroundStyle(CK.ink2).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                }
                .padding(.leading, 18)
                .frame(maxHeight: .infinity)
                .contentShape(.rect)
            }
            .buttonStyle(CKPressStyle())
            .accessibilityLabel("Kérdezd Atlastól")
            .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
            Button(action: onMic) {
                Image(systemName: "mic").font(.system(size: 17)).foregroundStyle(CK.ink2)
                    .frame(width: row, height: row).contentShape(.rect)
            }
            .buttonStyle(CKPressStyle())
            .accessibilityLabel("Kérdés hanggal")
        }
        .ckChrome(in: Capsule())
    }

    private var plus: some View {
        Button(action: onPlus) {
            Image(systemName: "plus").font(.system(size: 21, weight: .medium)).foregroundStyle(CK.onLight)
                .frame(width: row, height: row)
                .background { Circle().fill(CK.lightFill) }
                .shadow(color: CK.cyan.opacity(scheme == .dark ? 0.45 : 0.3), radius: 12, y: 3)
                .contentShape(.circle)
        }
        .buttonStyle(CKPressStyle())
        .accessibilityLabel("Rögzítés")
        .accessibilityHint("Megnyitja a gyorsrögzítőt")
    }

    private func index(_ tab: CKTab) -> Int { CKTab.allCases.firstIndex(of: tab) ?? 0 }
}

/// A pushed page is on top of a tab's stack: the Csillagkép bar leaves. Every pushed page carries it through
/// `vkPage()` (the shipped pushed-page modifier), so the shipped shell ignores it and the new one needs no list.
public struct CKPushedKey: PreferenceKey {
    public static let defaultValue = false
    public static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

public extension View {
    /// Marks a pushed page (the Csillagkép shell hides its bar while one is up).
    func ckPushed() -> some View { preference(key: CKPushedKey.self, value: true) }
}
