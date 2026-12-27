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
        porcelainFace
    }

    func plannedLine(_ p: MezoCard) -> String {
        if current?.kind == .paused { return "Vár — a szünetelő mezociklus miatt" }
        return [p.dateText.isEmpty ? nil : "Indul \(p.dateText.replacingOccurrences(of: "-tól", with: "").replacingOccurrences(of: "-től", with: "")).",
                p.weeks > 0 ? "\(p.weeks) hét" : nil].compactMap { $0 }.joined(separator: " · ")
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
        porcelainFace
    }

}
