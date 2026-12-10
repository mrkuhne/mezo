import SwiftUI
import BoopCore
import BoopDesign

/// What the Mezociklus hero shows (Edzés redesign, spec 2026-11-27 §5.2 and §6.1, mezo-r36n9.197.2). A block — fresh
/// or cached — always wins; without one, the hero waits calmly until the first answer decided, so a cold start never
/// flashes „Nincs futó mezociklusod" before the block arrives.
enum MezoHeroState: Equatable {
    case loading
    case running(BlockPlan)
    case none(planned: MezoCard?)
    case failed(String)

    static func resolve(block: BlockPlan?, firstAnswerArrived: Bool, failure: String?, planned: MezoCard?) -> MezoHeroState {
        if let block { return .running(block) }
        if let failure { return .failed(failure) }
        return firstAnswerArrived ? .none(planned: planned) : .loading
    }
}

/// **The hero of the Mezociklus tab** — the page's one point: the running mezociklus with its weeks' arc and
/// Szerkesztés; its rarer actions (Újraindítás, Lezárás, Mentés a sablonba) in the head's „…" menu (#129). Without a
/// running one it says so, with the planned one (if any) as its body and Új mezociklus as its action.
struct MezoHero: View {
    let state: MezoHeroState
    let hue: Hue
    /// Set while the server cannot be reached: the actions that write say why they do nothing.
    var offlineReason: String?
    /// Whether a new mezociklus can be started from here.
    var canCreate = true
    var onEdit: () -> Void = {}
    var onRestart: () -> Void = {}
    var onClose: () -> Void = {}
    var onSaveTemplate: () -> Void = {}
    var onNew: () -> Void = {}
    var onOpenPlanned: (MezoCard) -> Void = { _ in }

    var body: some View {
        VKGlassCard {
            VStack(alignment: .leading, spacing: 16) {
                head
                switch state {
                case .loading:
                    HStack(spacing: 10) {
                        ProgressView().tint(VK.ink2).controlSize(.small)
                        Text("Töltöm a mezociklusodat…").font(.subheadline).foregroundStyle(VK.ink2)
                    }
                    .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
                    .accessibilityElement(children: .combine)
                case .running(let b):
                    running(b)
                case .none(let planned):
                    none(planned)
                case .failed(let line):
                    Text(line).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var head: some View {
        VKMezoHead(icon: "arrow.triangle.2.circlepath", title: "A mezociklusod") {
            if case .running = state {
                Menu {
                    Button { onRestart() } label: { Label("Újraindítás", systemImage: "arrow.counterclockwise") }
                    Button(role: .destructive) { onClose() } label: { Label("Lezárás", systemImage: "flag.checkered") }
                    Button { onSaveTemplate() } label: { Label("Mentés a sablonba", systemImage: "square.and.arrow.down") }
                } label: {
                    Image(systemName: "ellipsis").font(.system(size: 15, weight: .semibold)).foregroundStyle(VK.ink)
                        .frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle)
                }
                .accessibilityLabel("Továbbiak")
                .accessibilityHint("Újraindítás, lezárás, mentés a sablonba")
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            }
        }
        .frame(minHeight: 44)
    }

    @ViewBuilder private func running(_ b: BlockPlan) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            title(b.title)
            Text("\(b.currentWeek). hét \(mezoOf(b.weeks)) · \(b.split)")
                .font(.subheadline).foregroundStyle(VK.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        EdzesWeeksArc(weeks: edzesTimeline(b), hue: hue)
        MezoButton(title: "Szerkesztés", style: .secondary, action: onEdit)
            .vkZoomSource(PlanZoom.builder, radius: 22)
        if let offlineReason {
            Text(offlineReason).font(.footnote).foregroundStyle(VK.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private func none(_ planned: MezoCard?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            title("Nincs futó mezociklusod")
            if planned == nil {
                Text("Amint elindítasz egyet, itt áll, hányadik hetén jársz, mit hoz a hét, és melyik izomcsoport mennyit kap.")
                    .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        if let planned {
            // The planned one is the hero's body: look at it first, then decide about starting it.
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Következik").font(.footnote.weight(.semibold)).foregroundStyle(VK.terheles2)
                    Text(planned.title).font(.headline).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text([planned.dateText, mezoLine(planned)].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                MezoMiniCurve(loads: planned.loads).frame(width: 64).accessibilityHidden(true)
            }
            .padding(14)
            .background { VKGlass(radius: 18) }
            .accessibilityElement(children: .combine)
        }
        if canCreate {
            MezoButton(title: "Új mezociklus", action: onNew)
            if let planned { MezoButton(title: "Megnézem", style: .secondary) { onOpenPlanned(planned) } }
        } else if let planned {
            MezoButton(title: "Megnézem") { onOpenPlanned(planned) }
        }
    }

    /// The block's title: wraps between words, shrinks a little before it would break inside one, and stops growing
    /// past the first accessibility size (spike glitch „Hypertrop / hy").
    private func title(_ text: String) -> some View {
        Text(text).font(.title2.weight(.bold)).foregroundStyle(VK.ink)
            .lineLimit(3).minimumScaleFactor(0.8)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The two tiles under the week: every mezociklus, and the year — one card, the two doors side by side.
struct MezoTiles: View {
    let hue: Hue
    let groups: MezoGroups
    /// Nil while the year plan is unknown or absent.
    let year: WireYearPlan?
    /// False with the Rutin on: the year plan is gone (owner R2).
    var showYear = true
    let onAll: () -> Void
    let onYear: () -> Void

    var body: some View {
        VKGlassCard(padding: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 0) { allTile.vkZoomSource("mezo-all", radius: 16); if showYear { Rectangle().fill(VK.hairline).frame(width: 1).padding(.vertical, 12); yearTile.vkZoomSource("edzes-year", radius: 16) } }
                VStack(spacing: 0) { allTile.vkZoomSource("mezo-all", radius: 16); if showYear { Rectangle().fill(VK.hairline).frame(height: 1).padding(.horizontal, 12); yearTile.vkZoomSource("edzes-year", radius: 16) } }
            }
        }
    }

    private var allSub: String {
        let parts = [groups.templates.isEmpty ? nil : "\(groups.templates.count) sablon",
                     groups.closed.isEmpty ? nil : "\(groups.closed.count) lezárt"].compactMap { $0 }
        return parts.isEmpty ? "A futó, a következők és a sablonjaid" : parts.joined(separator: " · ")
    }

    private var allTile: some View {
        tile(icon: "square.stack.3d.up.fill", title: "Mezociklusaim", sub: allSub, action: onAll) {
            // Up to three cards' weeks side by side, each with its own curve.
            let curves = Array((groups.templates + groups.closed).prefix(3).map(\.loads))
            let shown = curves.isEmpty ? [[0.45, 0.72, 0.72, 1.0, 1.0, 0.3]] : curves
            HStack(spacing: 8) {
                ForEach(Array(shown.enumerated()), id: \.offset) { i, loads in
                    MezoMiniCurve(loads: loads, lit: i == shown.count - 1, height: 40)
                        .padding(6)
                        .frame(maxWidth: .infinity)
                        .background { VKGlass(radius: 10) }
                }
            }
        }
        .accessibilityLabel("Mezociklusaim, \(allSub)")
    }

    private var yearSub: String {
        guard let year else { return "Melyik mezociklus mikor jön" }
        let blocks = year.blocks.filter { !$0.isConsolidation }
        let left = blocks.filter { $0.status == "planned" }.count
        return "\(blocks.count) mezociklus · \(left) hátra"
    }

    private var yearTile: some View {
        tile(icon: "calendar", title: "Az év íve", sub: yearSub, action: onYear) {
            // The year as a strip of its blocks, the running one lit.
            let blocks = year?.blocks ?? []
            let total = max(1, blocks.reduce(0) { $0 + $1.weeks })
            GeometryReader { g in
                HStack(spacing: 3) {
                    if blocks.isEmpty {
                        ForEach(0..<5, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 4, style: .continuous).fill(VK.track).frame(height: 30)
                        }
                    } else {
                        ForEach(Array(blocks.enumerated()), id: \.offset) { _, b in
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(b.status == "running" ? AnyShapeStyle(VK.terheles)
                                      : AnyShapeStyle(VK.ink.opacity(b.status == "done" ? 0.42 : 0.16)))
                                .frame(width: max(4, (g.size.width - CGFloat(blocks.count - 1) * 3) * CGFloat(b.weeks) / CGFloat(total)),
                                       height: b.isConsolidation ? 14 : 30)
                        }
                    }
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 44)
        }
        .accessibilityLabel("Éves terv, \(yearSub)")
    }

    private func tile<G: View>(icon: String, title: String, sub: String, action: @escaping () -> Void,
                               @ViewBuilder graphic: () -> G) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                graphic().frame(maxWidth: .infinity).accessibilityHidden(true)
                HStack(spacing: 6) {
                    Image(systemName: icon).font(.subheadline).foregroundStyle(VK.terheles2).accessibilityHidden(true)
                    Text(title).font(.headline).foregroundStyle(VK.ink).lineLimit(2).minimumScaleFactor(0.8)
                }
                Text(sub).font(.footnote).foregroundStyle(VK.ink2).lineLimit(3)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
    }
}
