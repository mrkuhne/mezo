import SwiftUI
import BoopCore
import BoopDesign

/// Behind the home's „…" (spec 2026-12-08 §7.1): a new mezociklus (Boop javasol), the planned run, the library
/// (Sablonok · Lezártak, one carousel) and the year plan. Every card opens the detail page; nothing starts here.
struct MezoLibrarySheet: View {
    let groups: MezoGroups
    let reports: [String: WireReport]
    let hue: Hue
    let canCreate: Bool
    let onSuggest: () -> Void
    let onOpen: (MezoCard) -> Void
    let onYear: () -> Void
    @State var tab: Tab = .templates
    @ScaledMetric(relativeTo: .body) private var cardHeight: CGFloat = 186
    private let vh = VKHue.terheles

    @Environment(\.dismiss) var dismiss

    enum Tab: String, CaseIterable { case templates = "Sablonok", closed = "Lezártak" }

    private var current: MezoCard? { groups.running }

    var body: some View {
        if PorcelanLook.on { porcelainFace } else { classicFace }
    }

    private var classicFace: some View {
        VKSheetFrame(tone: .terheles, title: "Új és korábbi mezociklusok", scene: "tervez") {
            VStack(alignment: .leading, spacing: VK.gap) {
                if canCreate {
                    VKSectionTitle("Új mezociklus")
                    MezoDoorRow(icon: "sparkles", title: "Boop javasol", line: "2–3 kész terv a heteidre és az idődre",
                                recommended: true, tinted: true, action: onSuggest)
                    if current != nil {
                        Text("Sablonból vagy egy lezártból is indíthatsz: koppints rá lent. Ha most indítasz újat, a futó lezárul.")
                            .font(.caption).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                    }
                }
                if !groups.upcoming.isEmpty {
                    VKSectionTitle("Tervezett").padding(.top, 6)
                    ForEach(groups.upcoming) { p in
                        MezoDoorRow(icon: "calendar", title: p.title, line: plannedLine(p)) { onOpen(p) }
                    }
                }
                library.padding(.top, 6)
                if canCreate {
                    MezoDoorRow(icon: "calendar", title: "Éves terv", line: "A mezociklusok sorrendje az évben", action: onYear)
                        .padding(.top, 6)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    func plannedLine(_ p: MezoCard) -> String {
        if current?.kind == .paused { return "Vár — a szünetelő mezociklus miatt" }
        return [p.dateText.isEmpty ? nil : "Indul \(p.dateText.replacingOccurrences(of: "-tól", with: "").replacingOccurrences(of: "-től", with: "")).",
                p.weeks > 0 ? "\(p.weeks) hét" : nil].compactMap { $0 }.joined(separator: " · ")
    }

    private var library: some View {
        VStack(alignment: .leading, spacing: 12) {
            VKSectionTitle("Könyvtár")
            HStack(spacing: 8) {
                ForEach(Tab.allCases, id: \.self) { t in
                    VKChip("\(t.rawValue) · \(t == .templates ? groups.templates.count : groups.closed.count)", on: tab == t) { tab = t }
                }
                Spacer(minLength: 0)
            }
            let items = tab == .templates ? groups.templates : groups.closed
            if items.isEmpty {
                Text(tab == .templates ? "Még nincs sablonod. Egy új mezociklus végén elmentheted sablonként."
                                       : "Itt jelennek meg a befejezett mezociklusaid a zárójelentéssel.")
                    .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(16).background { VKGlass(radius: VK.cardRadius) }
            } else {
                VKMezoCarousel(items: items, height: min(cardHeight, 380), widthFraction: 0.6) { m in
                    Button { onOpen(m) } label: {
                        MezoLibraryCard(card: m, report: m.blockId.flatMap { reports[$0] }, hue: hue)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

/// The empty state's „Sablonból" / „Korábbiból": the carousel's cards as a list; a card opens its detail page.
struct MezoPickSheet: View {
    enum Kind { case templates, closed }
    let kind: Kind
    let groups: MezoGroups
    let reports: [String: WireReport]
    let hue: Hue
    let onOpen: (MezoCard) -> Void
    @ScaledMetric(relativeTo: .body) private var cardHeight: CGFloat = 170

    @Environment(\.dismiss) var dismiss

    var body: some View {
        if PorcelanLook.on { porcelainFace } else { classicFace }
    }

    @ViewBuilder private var classicFace: some View {
        let items = kind == .templates ? groups.templates : groups.closed
        VKSheetFrame(tone: .terheles, eyebrow: "Új mezociklus", title: kind == .templates ? "Sablonból" : "Korábbiból újra", scene: "tervez") {
            Text(kind == .templates ? "Koppints egyre: előbb megnézed, aztán indíthatod."
                                    : "A lezárt mezociklus a mostani állapotában fut újra.")
                .font(.footnote).foregroundStyle(VK.ink2).frame(maxWidth: .infinity, alignment: .leading)
            if items.isEmpty {
                Text(kind == .templates ? "Még nincs sablonod." : "Még nincs lezárt mezociklusod.")
                    .font(.footnote).foregroundStyle(VK.ink2).frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16).background { VKGlass(radius: VK.cardRadius) }
            }
            ForEach(items) { m in
                Button { onOpen(m) } label: {
                    MezoLibraryCard(card: m, report: m.blockId.flatMap { reports[$0] }, hue: hue)
                        .frame(minHeight: min(cardHeight, 340))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
