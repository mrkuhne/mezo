import SwiftUI
import BoopCore
import BoopDesign

// SPIKE (mezo-r36n9.635.1, „Atlas hangja"): throwaway, for the look round only.

/// What „Figyeljük" opens on a pattern's page: one concrete step (where the pattern has one), one or two weeks, and the
/// day Atlas reports back. Nothing starts without „Indulhat".
struct PAHetedTrialSheet: View {
    let ask: AHetedAsk
    /// `nil`: a timed watch, he changes nothing.
    let step: String?
    let onStart: (Int) -> Void
    let onClose: () -> Void
    @State private var weeks = 2

    var body: some View {
        PCSheetPage(step == nil ? "Figyeljük tovább" : "Próbáljuk ki", onClose: onClose) {
            PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: ask.pcHue, lead: true) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(step ?? "Nem kell semmin változtatnod.").font(PCFont.display(20, .semibold, relativeTo: .title3))
                        .foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    Text(step == nil ? "Csak élj úgy, ahogy szoktál, én közben figyelem a napjaidat."
                                     : "Ezt az egy dolgot kérem. Ha egy nap nem megy, az is válasz.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            PCChoiceTiles([1, 2], selected: weeks, name: { $0 == 1 ? "1 hét" : "2 hét" }, onPick: { weeks = $0 }) { w in
                VStack(spacing: 5) {
                    ForEach(0..<w, id: \.self) { _ in
                        HStack(spacing: 4) {
                            ForEach(0..<7, id: \.self) { _ in
                                RoundedRectangle(cornerRadius: 4).fill(weeks == w ? ask.pcHue.strong : PC.ink3.opacity(0.3))
                                    .frame(width: 14, height: 14)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityHidden(true)
            }
            Text("\(HangjaSpike.endDay(weeks: weeks).capitalized(with: Locale(identifier: "hu_HU")))-ig tart. Aznap reggel megírom az üzenetemben, a számokkal együtt, hogy tartotta-e magát.")
                .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
        } foot: {
            PCSheetFoot("Indulhat") { onStart(weeks) }
        }
    }
}
