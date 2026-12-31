import SwiftUI
import BoopDesign

// MARK: - State plumbing

/// A screen's states: the chip row at the top switches between them, the hub's fix links and the `-demoState` flag
/// open one directly.
protocol DemoState: RawRepresentable, CaseIterable, Hashable where RawValue == String, AllCases: RandomAccessCollection {
    var label: String { get }
    /// What the owner sees in this state, in one or two plain sentences (the dashed „Bemutató" box).
    var note: String { get }
    /// When the independent review fixed something that this state shows.
    var fix: String? { get }
}

extension DemoState {
    var fix: String? { nil }
    /// The state a screen opens in: the hub's link or the launch flag, else `fallback`.
    @MainActor static func initial(_ fallback: Self) -> Self { DemoNav.take().flatMap(Self.init(rawValue:)) ?? fallback }
}

// MARK: - The audit verdict

/// What the 2026-12-30 audit said about the capability against today's app.
enum DemoVerdict {
    case valid, rework, superseded

    var label: String {
        switch self {
        case .valid: "Érvényes"
        case .rework: "Átdolgozandó"
        case .superseded: "Részben kiváltva"
        }
    }
    var hue: PCHue {
        switch self {
        case .valid: .recovery
        case .rework: .food
        case .superseded: .load
        }
    }
    var symbol: String {
        switch self {
        case .valid: "checkmark"
        case .rework: "wrench.and.screwdriver"
        case .superseded: "arrow.triangle.2.circlepath"
        }
    }
}

struct DemoVerdictPill: View {
    let verdict: DemoVerdict
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: verdict.symbol).font(.caption2.weight(.bold))
            Text(verdict.label).font(PCFont.label)
        }
        .foregroundStyle(verdict.hue.text)
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(Capsule().fill(verdict.hue.soft))
        .fixedSize()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Az átvizsgálás szerint: \(verdict.label)")
    }
}

// MARK: - The page frame

/// What a tap on a card that would open another page does in the demo: a short „Itt nyílna: …" notice, so nothing
/// raised is dead. `@Environment(\.demoOpen) private var open` then `Button { open("Szokások") } label: { … }`.
struct DemoOpen {
    let action: (String) -> Void
    init(_ action: @escaping (String) -> Void = { _ in }) { self.action = action }
    func callAsFunction(_ what: String) { action(what) }
}

private struct DemoOpenKey: EnvironmentKey { static let defaultValue = DemoOpen() }
extension EnvironmentValues {
    var demoOpen: DemoOpen {
        get { self[DemoOpenKey.self] }
        set { self[DemoOpenKey.self] = newValue }
    }
}

/// Every capability page: the Porcelán page of its area with a back button, its name and the audit's verdict in the
/// header; then the state chips, the dashed „Bemutató" box and the screen's own content.
struct DemoPage<S: DemoState, Content: View>: View {
    let screen: DemoScreen
    @Binding var state: S
    @ViewBuilder let content: (S) -> Content
    @Environment(\.dismiss) private var dismiss
    @State private var auditOpen = false
    @State private var toast: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        PCPage(tab: screen.tab) {
            // At the accessibility text sizes the verdict drops under the title, so the title never truncates.
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    PCRoundButton("chevron.left", label: "Vissza", size: 40, weight: .regular) { dismiss() }
                    Text(screen.title).font(PCFont.group).foregroundStyle(PC.ink)
                        .lineLimit(2).minimumScaleFactor(0.85)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    if !typeSize.isAccessibilitySize { verdictButton }
                }
            }
            .frame(minHeight: 48)
        } content: {
            VStack(alignment: .leading, spacing: PC.gap) {
                // the header's frosted shelf has one row's height: at the large sizes the verdict lives in the content
                if typeSize.isAccessibilitySize { verdictButton }
                DemoStateChips(state: $state)
                DemoExplain(note: state.note, fix: state.fix)
            }
            content(state)
        }
        .environment(\.demoOpen, DemoOpen { toast = "Itt nyílna: \($0)" })
        .modifier(PCToast(text: $toast))
        .navigationBarBackButtonHidden()
        .sheet(isPresented: $auditOpen) { DemoAuditSheet(screen: screen).pcSheetStyle([.medium, .large]) }
        .task { if UserDefaults.standard.bool(forKey: "demoAudit") { auditOpen = true } }
    }

    private var verdictButton: some View {
        Button { auditOpen = true } label: { DemoVerdictPill(verdict: screen.verdict) }
            .buttonStyle(PCPlain())
            .accessibilityHint("Megnyitja, mit talált az átvizsgálás")
    }
}

/// The audit's finding for one capability, in plain words.
struct DemoAuditSheet: View {
    let screen: DemoScreen
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        PCSheetPage("Mit talált az átvizsgálás", onClose: { dismiss() }) {
            VStack(alignment: .leading, spacing: PC.gap) {
                DemoVerdictPill(verdict: screen.verdict)
                Text(screen.audit).font(PCFont.body).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if !screen.auditTodo.isEmpty {
                    Text("Mielőtt bekerülhet").font(PCFont.bodyStrong).foregroundStyle(PC.ink).padding(.top, 4)
                    PCTray {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(screen.auditTodo.enumerated()), id: \.offset) { i, t in
                                HStack(alignment: .firstTextBaseline, spacing: 10) {
                                    Circle().fill(screen.verdict.hue.strong).frame(width: 7, height: 7).accessibilityHidden(true)
                                    Text(t).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                                }
                                .padding(.vertical, 10)
                                .padding(.horizontal, 16)
                                if i < screen.auditTodo.count - 1 { PCRule() }
                            }
                        }
                    }
                }
                DemoFinePrint(text: "Az átvizsgálás 2026. december 30-án vetette össze a decemberi fejlesztést a mai appal. Semmit nem futtatott.")
            }
        }
    }
}

/// The state chips: one row he swipes sideways, the chosen one centred.
struct DemoStateChips<S: DemoState>: View {
    @Binding var state: S

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(Array(S.allCases), id: \.self) { s in
                        PCChip(s.label, selected: s == state) { state = s }
                            .id(s.rawValue)
                    }
                }
                .padding(.horizontal, PC.margin)
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -PC.margin)
            .onAppear { proxy.scrollTo(state.rawValue, anchor: .center) }
            .onChange(of: state) { _, s in withAnimation(.smooth) { proxy.scrollTo(s.rawValue, anchor: .center) } }
        }
        .pcNarrow()
        .accessibilityLabel("Állapot")
    }
}

/// The dashed „Bemutató" box: not part of the app, it says what the owner is looking at and what was fixed.
struct DemoExplain: View {
    let note: String
    var fix: String? = nil
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "rectangle.dashed").font(.caption.weight(.semibold))
                Text("Bemutató").font(PCFont.label)
            }
            .foregroundStyle(PC.ink3)
            Text(note).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            if let fix {
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                    : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
                layout {
                    Text("Javítva").font(PCFont.label).foregroundStyle(PCHue.lavender.text)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(PCHue.lavender.soft))
                        .fixedSize()
                    Text(fix).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: PC.wellRadius, style: .continuous)
                .strokeBorder(PC.ink3.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Bemutató: \(note)\(fix.map { " Javítva: \($0)" } ?? "")")
    }
}

// MARK: - Pieces the screens share

/// The Ma-card head (#341): a small clay icon, the name, under it a short coloured state.
struct DemoCardHead: View {
    let symbol: String
    let title: String
    var status: String? = nil
    var hue: PCHue = .recovery

    var body: some View {
        HStack(spacing: 12) {
            PCSymbol(symbol, size: 26).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                if let status {
                    Text(status).font(PCFont.footnote.weight(.semibold)).foregroundStyle(hue.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// How sure Atlas is: one small pill.
enum DemoCertainty {
    case sure, medium, unsure, thin

    var label: String {
        switch self {
        case .sure: "Elég biztos"
        case .medium: "Közepesen biztos"
        case .unsure: "Bizonytalan"
        case .thin: "Kevés adat"
        }
    }
    var hue: PCHue {
        switch self {
        case .sure: .recovery
        case .medium: .sky
        case .unsure: .food
        case .thin: .neutral
        }
    }
}

struct DemoCertaintyPill: View {
    let level: DemoCertainty
    var body: some View {
        DemoTag(text: level.label, hue: level.hue)
            .accessibilityLabel("Bizonyosság: \(level.label)")
    }
}

/// A small tag in a chosen hue (a source, a kind, „Visszavonható").
struct DemoTag: View {
    let text: String
    var hue: PCHue = .neutral
    var body: some View {
        Text(text).font(PCFont.label).foregroundStyle(hue.text)
            .padding(.horizontal, 9).padding(.vertical, 4)
            .background(Capsule().fill(hue.soft))
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// „Nincs net · …": one quiet line in a well.
struct DemoOfflineLine: View {
    let text: String
    var body: some View {
        HStack(spacing: 8) {
            PCSymbol("wifi.slash").font(.footnote.weight(.semibold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
            Text(text).font(PCFont.footnote.weight(.medium)).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14).padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { PCPressed(radius: 18) }
        .pcNarrow()
        .accessibilityElement(children: .combine)
    }
}

/// A data category he switched off: no value shows, only how to switch it back.
struct DemoDataOff: View {
    let domain: String
    let text: String
    var body: some View {
        PCTile {
            VStack(alignment: .leading, spacing: 12) {
                DemoCardHead(symbol: "lock.fill", title: "Kikapcsolva: \(domain)", status: "Ebből semmit nem használ", hue: .neutral)
                Text(text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                PCSecondaryButton("Adathasználat beállítása", symbol: "gearshape") {}
            }
        }
    }
}

/// Something failed: what happened in one sentence, and one way on.
struct DemoError: View {
    let title: String
    let text: String
    var retry: String? = "Újra"
    var body: some View {
        PCTile {
            VStack(alignment: .leading, spacing: 12) {
                DemoCardHead(symbol: "exclamationmark.triangle", title: title, hue: .load)
                Text(text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                if let retry { PCSecondaryButton(retry, symbol: "arrow.clockwise") {} }
            }
        }
    }
}

/// Loading: skeleton cards the width of the page.
struct DemoLoading: View {
    var count = 3
    var body: some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            ForEach(0..<count, id: \.self) { i in
                PCBone(height: i == 0 ? 150 : 84, radius: PC.tileRadius).pcWide()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Töltöm")
    }
}

/// A quiet line under a card: the source, the time, a caveat.
struct DemoFinePrint: View {
    let text: String
    var body: some View {
        Text(text).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
    }
}

/// A wrapping row of small views (tags, choices).
struct DemoFlow: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.init(width: width, height: nil))
            if x > 0, x + s.width > width { x = 0; y += row + spacing; row = 0 }
            x += s.width + spacing; row = max(row, s.height)
        }
        return CGSize(width: width == .infinity ? x : width, height: y + row)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.init(width: bounds.width, height: nil))
            if x > bounds.minX, x + s.width > bounds.maxX { x = bounds.minX; y += row + spacing; row = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: .init(width: min(s.width, bounds.width), height: s.height))
            x += s.width + spacing; row = max(row, s.height)
        }
    }
}
