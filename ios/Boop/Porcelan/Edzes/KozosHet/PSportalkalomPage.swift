import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — one sport session's own page (spec §5.2): when and where it is, what was logged, and the two things
// he can do with it. What he sees depends on where the session stands.

struct SportalkalomActions {
    var back: () -> Void = {}
    var log: () -> Void = {}
    var edit: () -> Void = {}
    var skip: () -> Void = {}
    var unskip: () -> Void = {}
    var openPlan: () -> Void = {}
    /// nil = the sentence has no reason page.
    var why: (() -> Void)?
}

struct PSportalkalomPage: View {
    let item: HetAlkalom
    let today: String
    var offline = false
    let actions: SportalkalomActions

    private var kind: SportKind { item.sport ?? .other }

    var body: some View {
        PMcPage(title: item.name, onBack: actions.back) {
            if item.state == .done {
                PCRoundButton("pencil", label: "Módosítás", size: 40, weight: .regular, action: actions.edit)
            }
        } content: {
            if offline { PSportOffline(text: "Nincs net. Rögzíteni így is tudsz, elteszem és később elküldöm.") }
            hero
            switch item.state {
            case .recorded: watch
            case .done: logged
            case .skipped: skipped
            case .planned, .missed: EmptyView()
            }
            if let a = item.atlas {
                HetUzenet(text: a, why: actions.why)
            }
            PCQuietButton(title: "Heti rend beállítása", chevron: true, action: actions.openPlan)
        } foot: {
            EmptyView()
        }
    }

    // MARK: The session

    private var hero: some View {
        let o = PSportText.object(kind)
        return PCSceneCard(hue: .load, scene: TrainScene.sport(kind, label: item.name), object: o.name, fallback: o.symbol, height: 210, zoom: 1.12,
                           footShown: item.state != .done) {
            VStack(alignment: .leading, spacing: 8) {
                Text(hetDayLine(item.date, today: today)).font(PCCalm.says).foregroundStyle(PC.ink2)
                if let t = item.time {
                    Text(hetClock(t)).font(PCFont.number(40, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                }
                let facts = [item.state == .done || item.state == .recorded ? nil : item.minutes.map { "\($0) perc" },
                             item.match ? "meccs" : nil, item.place].compactMap { $0 }
                if !facts.isEmpty {
                    Text(facts.joined(separator: " · ")).font(PCFont.body).foregroundStyle(PC.ink2)
                }
                if item.state == .missed { PCStatusPill("Kimaradt", hue: .neutral) }
                if item.state == .skipped { PCStatusPill("Kihagyva", hue: .neutral) }
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
        } foot: {
            VStack(alignment: .leading, spacing: 14) {
                switch item.state {
                case .planned, .missed:
                    if item.date <= today {
                        PCPrimaryButton("Megvolt, rögzítem", symbol: "checkmark", action: actions.log)
                    }
                    if item.date == today, item.state == .planned {
                        Text("Ha az órádon is elindítod, innen kitöltöm a naplót.").font(PCFont.body).foregroundStyle(PC.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if item.date >= today {
                        PCSecondaryButton(item.date == today ? "Ma kihagyom" : "Kihagyom", action: actions.skip).disabled(offline).opacity(offline ? 0.45 : 1)
                    }
                case .recorded: PCPrimaryButton("Kiegészítem", symbol: "pencil", action: actions.log)
                case .skipped: PCSecondaryButton("Mégis megyek", symbol: "arrow.uturn.backward", action: actions.unskip).disabled(offline).opacity(offline ? 0.45 : 1)
                case .done: EmptyView()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: What is known of it

    private var watch: some View {
        PCCalmCard("Az órád mérte", icon: "applewatch", hue: PEdzes.sport) {
            rows([item.minutes.map { ("Hossz", "\($0) perc") },
                  range.map { ("Időpont", $0) },
                  item.pulse.map { ("Átlagpulzus", "\($0) ütés/perc") },
                  item.kcal.map { ("Elégetve", "\($0) kcal") }])
        }
    }

    private var logged: some View {
        PCCalmCard("Így ment", icon: "checkmark.circle.fill", hue: PEdzes.sport, status: item.fromWatch ? "részben az órádról" : nil, quiet: true) {
            rows([item.minutes.map { ("Hossz", "\($0) perc") },
                  item.rpe.map { ("Mennyire volt nehéz", "\($0) / 10") },
                  item.load.map { ("Terhelés", "\($0) pont") },
                  item.kcal.map { ("Elégetve", "\($0) kcal") },
                  item.sets.map { ("Játszma", "\($0)") },
                  item.shoulder.map { ("A vállad utána", "\($0) / 10") }])
            if let n = item.note, !n.isEmpty {
                PCRule(inset: PCCalm.rowInset)
                Text(n).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, PCCalm.rowInset).padding(.vertical, 14)
                    .accessibilityLabel("Megjegyzésed: \(n)")
            }
        }
    }

    private var skipped: some View {
        PCTile(padding: PCCalm.padding) {
            VStack(alignment: .leading, spacing: 6) {
                if let r = item.skipReason { Text(r).font(PCFont.bodyStrong).foregroundStyle(PC.ink) }
                Text("Nem számít bele a heti alkalmaidba, így nem is hiányzik belőlük." + (item.skipFree ? " A heti egy szabad kihagyásod ez lett." : "")).font(PCFont.body).foregroundStyle(PC.ink2)
            }
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var range: String? {
        guard let t = item.time, let m = item.minutes else { return nil }
        return "\(hetClock(t))–\(hetClock(sportShiftTime(t, by: m)))"
    }

    private func rows(_ r: [(String, String)?]) -> some View {
        let all = r.compactMap { $0 }
        return ForEach(Array(all.enumerated()), id: \.offset) { i, v in
            if i > 0 { PCRule(inset: PCCalm.rowInset) }
            HetSor(name: v.0, value: v.1)
        }
    }
}

/// A fact on one line: what it is, and its value.
struct HetSor: View {
    let name: String
    let value: String
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let line = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 12))
        line {
            Text(name).font(PCFont.body).foregroundStyle(PC.ink2)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
            Text(value).font(PCFont.bodyStrong).monospacedDigit().foregroundStyle(PC.ink)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PCCalm.rowInset).padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}
