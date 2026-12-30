import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — one workout of a day, on its own page (Átépítés 17b): everything the old page's open card held.
// The parts are the closing page's (`PZarasSection` and its rows, row 19, #300), so a workout reads the same on the
// evening it was done and a week later: the numbers, the new records, the last time, how hard it was, the exercises,
// the heart. A part with nothing to say is left out.

struct PNapiMozgasBlockPage: View {
    let block: MovementBlock
    /// „December 8., kedd": the page's name in the head, so the way back is clear.
    let dayTitle: String
    let onBack: () -> Void

    var body: some View {
        PMcPage(title: dayTitle, onBack: onBack) {
            EmptyView()
        } content: {
            lead
            let cells = PTobbiText.cells(block)
            if !cells.isEmpty {
                PZarasSection(PTobbiText.isGym(block) ? "Az edzés számokban" : "Számokban", icon: "chart.bar.fill") { PZarasCells(cells: cells) }
            }
            let records = PZarasFacts.records([], block: block)
            if !records.isEmpty {
                PZarasSection("Új csúcsok", icon: "trophy.fill") { PZarasRecords(records: records) }
            }
            if let c = block.comparison {
                PZarasSection("A legutóbbihoz képest", icon: "clock.fill", line: "\(PTobbiText.name(block)), \(shortDate(c.date))") {
                    PZarasCells(cells: PZarasFacts.comparison(c), columns: 3)
                }
            }
            if let e = block.effort {
                PZarasSection("Terhelés", icon: "bolt.fill") {
                    PZarasBars(rows: [PZarasBarRow(name: "Mennyire volt kemény", value: "\(e.score) / 10",
                                                   level: Double(e.score) / 10, line: PZarasFacts.effortLine(e))])
                }
            }
            if !block.exercises.isEmpty {
                PZarasSection("Gyakorlatok", icon: "dumbbell.fill") { PZarasExercises(exercises: block.exercises) }
            }
            if let heart = block.heart {
                PZarasSection("Pulzus", icon: "heart.fill") {
                    PZarasHeart(heart: heart, start: block.startAt, end: block.endAt).padding(.vertical, PC.tilePadding)
                }
            } else if PTobbiText.saysHeartMissing(block) {
                PZarasSection("Pulzus", icon: "heart.fill") {
                    Text(MovementCopy.heartMissing(block.device)).font(PCFont.body).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 16)
                }
            }
        } foot: {
            EmptyView()
        }
    }

    /// The workout's one coloured card: what it was and when, its name, and for a gym workout the stars and the verdict.
    private var lead: some View {
        // the page's own rose for a sport too: another kind's blue lives on its mark only (`kanon.md` §2.4)
        PCSceneCard(hue: .load, scene: PTobbiText.scene(block),
                    object: PTobbiText.isGym(block) ? "pc-obj-edzes" : "pc-obj-sport", fallback: PTobbiText.symbol(block), height: 178) {
            VStack(alignment: .leading, spacing: 10) {
                Text(PTobbiText.overline(block)).font(PCFont.label).foregroundStyle(PCHue.load.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(PTobbiText.name(block)).font(PCFont.display(28, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .fixedSize(horizontal: false, vertical: true)
                if let stars = block.stars { PZarasStars(stars: stars, size: 24) }
                if let verdict = block.verdict {
                    Text(verdict).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel([PTobbiText.name(block), PTobbiText.overline(block),
                                 block.stars.map { "\(PTobbiText.stars($0)) csillag" }, block.verdict]
                .compactMap { $0 }.joined(separator: ", "))
            .accessibilityAddTraits(.isHeader)
        }
    }

    private func shortDate(_ ymd: String) -> String {
        EdzesFulBuild.dateLine(ymd).split(separator: ",").first.map(String.init) ?? ymd
    }
}
