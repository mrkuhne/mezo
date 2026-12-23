import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the library behind the home's round button, the two pick lists of the empty state, and the one
// explaining sheet that replaces the six small stat sheets (`MezoStatSheet`).

extension MezoLibrarySheet {
    private var pDoors: Bool { PMcWords.newBlockDoors(canCreate: canCreate, rutin: RutinFeature.enabled) }

    var porcelainFace: some View {
        PCSheetPage(pDoors ? "Új és korábbi mezociklusok" : "Sablonok és korábbiak", onClose: { dismiss() }) {
            if pDoors {
                VStack(alignment: .leading, spacing: 10) {
                    PCTray { PMcRow(symbol: "sparkles", title: "Atlas javasol egy újat", line: "Két-három kész terv a heteidre és az idődre.", opens: true, action: onSuggest) }
                    if groups.running != nil { PMcNote(text: "Ha most indítasz újat, a futó lezárul.") }
                }
            }
            if !groups.upcoming.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    PCGroupHead("Tervezett")
                    PCTray {
                        ForEach(Array(groups.upcoming.enumerated()), id: \.element.id) { i, p in
                            if i > 0 { PCRule() }
                            PMcRow(symbol: "calendar", title: p.title, line: plannedLine(p), opens: true) { onOpen(p) }
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    ForEach(Tab.allCases, id: \.self) { t in
                        PCChip("\(t.rawValue) (\(t == .templates ? groups.templates.count : groups.closed.count))", selected: tab == t) { tab = t }
                    }
                }
                let items = tab == .templates ? groups.templates : groups.closed
                if items.isEmpty {
                    PMcNote(text: tab == .templates ? "Még nincs sablonod. A futó mezociklusodat bármikor elmentheted sablonnak."
                            : "Itt lesznek a befejezett mezociklusaid, a zárójelentésükkel.")
                }
                ForEach(items) { m in
                    PMcLibraryCard(card: m, report: m.blockId.flatMap { reports[$0] }) { onOpen(m) }
                }
            }
            if pDoors {
                PCTray { PMcRow(symbol: "calendar", title: "Éves terv", line: "A mezociklusok sorrendje az évben.", opens: true, action: onYear) }
            }
        } foot: { EmptyView() }
        .environment(\.pcSkin, .edzes)
    }
}

extension MezoPickSheet {
    var porcelainFace: some View {
        let items = kind == .templates ? groups.templates : groups.closed
        return PCSheetPage(kind == .templates ? "Sablonból" : "Korábbiból újra", onClose: { dismiss() }) {
            PMcNote(text: items.isEmpty ? (kind == .templates ? "Még nincs sablonod." : "Még nincs lezárt mezociklusod.")
                    : kind == .templates ? "Válassz egyet: előbb megnézed, aztán indíthatod." : "A lezárt mezociklus a mostani állapotában fut újra.")
            ForEach(items) { m in
                PMcLibraryCard(card: m, report: m.blockId.flatMap { reports[$0] }) { onOpen(m) }
            }
        } foot: { EmptyView() }
        .environment(\.pcSkin, .edzes)
    }
}

extension MezoStatSheet {
    /// One sheet per state of the block: what the weeks mean, and where the rest of it is told.
    var porcelainFace: some View {
        PCSheetPage(pTitle, onClose: { dismiss() }) {
            ForEach(Array(pParts.enumerated()), id: \.offset) { _, part in
                VStack(alignment: .leading, spacing: 4) {
                    Text(part.0).font(PCFont.tile).foregroundStyle(PC.ink)
                    Text(part.1).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        } foot: { EmptyView() }
        .environment(\.pcSkin, .edzes)
    }

    private var pTitle: String {
        switch kind {
        case .szunet, .hatra: "Mi történik szünet alatt"
        case .indul, .hossz: "Hogyan épül fel"
        default: "Hol tartasz"
        }
    }

    private var pParts: [(String, String)] {
        let light = card.phases.lastIndex(of: "Pihenőhét").map { $0 + 1 }
        let shape = ("A hetek magassága", "Minél magasabb egy hét, annál nagyobb a terhelése." +
                     (light.map { " A szaggatott \($0). hét könnyítő: kevesebb munka, hogy az izmaid kipihenjék magukat." } ?? ""))
        switch kind {
        case .szunet, .hatra:
            let left = max(0, card.weeks - week + 1)
            var parts = [("A heted megvár", "\(PMcWords.theWeek(week).capitalizedFirst) hétnél állt meg, és ott folytatod. Tizennégy nap után Atlas szól, hogy folytatod vagy újrakezded."),
                         ("\(left) hét van hátra", "A hátralévő hetek a folytatás napjától számítanak.")]
            if let waiting { parts.append(("Ami utána jön", "„\(waiting.title)” a szünet miatt vár, és ugyanennyivel később indul.")) }
            return parts
        case .indul, .hossz:
            return [("\(card.weeks) hét", card.startDate == nil ? "Hétről hétre emelkedik a terhelés." : "\(PMc.date(card.startDate).capitalizedFirst) indul, és hétről hétre emelkedik a terhelés."), shape]
        default:
            let after = max(0, card.weeks - week)
            return [("\(week). hét \(mezoOf(card.weeks))", "\(max(0, week - 1)) hét kész, ez a hét folyamatban, \(after) hét van még hátra."), shape,
                    ("Rekordok és kihagyott edzések", "A mezociklus végén a zárójelentés gyűjti össze őket. Addig minden gyakorlatod legjobbját a Gyakorlatok között találod.")]
        }
    }
}
