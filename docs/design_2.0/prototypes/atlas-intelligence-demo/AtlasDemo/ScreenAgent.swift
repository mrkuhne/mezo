import SwiftUI
import BoopDesign

// Többlépéses tervek (contract §3.7): one chat request becomes an ordered plan; ONE confirmation covers the whole plan,
// then every step shows its own state. Every step is checked again before it runs. Example data invented.

private enum AgentState: String, DemoState {
    case proposed, running, done, partial, retryRefused, retryNeedsYes, retryExpired, undone, partiallyUndone, offline

    var label: String {
        switch self {
        case .proposed: "Javasolt"
        case .running: "Folyamatban"
        case .done: "Kész"
        case .partial: "Részben sikerült"
        case .retryRefused: "Újrapróbálás: már nem engedett"
        case .retryNeedsYes: "Újrapróbálás: megerősítés kell"
        case .retryExpired: "Lejárt"
        case .undone: "Visszavonva"
        case .partiallyUndone: "Részben visszavonva"
        case .offline: "Nincs net"
        }
    }

    var note: String {
        switch self {
        case .proposed: "Atlas egy tervet ajánl négy lépéssel. Látszik, melyik vonható vissza, és melyik kér külön igent. Egyetlen jóváhagyás kell az egészhez, addig semmi nem íródik."
        case .running: "A jóváhagyás után minden lépés függőben van, és sorban fut. Közben a gombok nem nyomhatók."
        case .done: "Minden lépés megtörtént. 24 óráig visszavonhatod, ami visszavonható."
        case .partial: "Az egyik lépés nem sikerült, és az attól függő lépés kimaradt. A megtörtént lépések látszanak, és csak a sikertelent lehet újrapróbálni."
        case .retryRefused: "Újrapróbálás előtt a lépés újra átmegy a biztonsági ellenőrzésen. Közben kímélő módba kerültél, ezért már nem engedett: sikertelen marad, és semmi más nem változik."
        case .retryNeedsYes: "Ha egy lépés most már a te külön igenedet kérné, Atlas nem próbálja újra csendben, hanem új tervet ajánl."
        case .retryExpired: "24 óra után az újrapróbálás és a visszavonás már nem lehetséges, és ezt a kártya őszintén kimondja."
        case .undone: "A visszavonás minden visszavonható lépést visszaállított. Ami eleve nem volt visszavonható, az marad, és ez ki van mondva."
        case .partiallyUndone: "Az egyik lépés eredményét közben te is átírtad, ezért azt nem bántja a visszavonás, és megmondja, miért."
        case .offline: "Net nélkül a terv nem erősíthető meg, mert semmi nem íródhat el félig. A gomb ki van kapcsolva, és egy sor megmondja, miért."
        }
    }

    var fix: String? {
        switch self {
        case .retryRefused: "Újrapróbáláskor minden lépés újra átmegy a biztonsági ellenőrzésen; ami már nem engedett, nem fut le."
        case .retryNeedsYes: "Ha egy lépés most már a te külön igenedet kérné, nem próbálja újra csendben, hanem új tervet ajánl."
        case .retryExpired: "Újrapróbálni csak a 24 órás visszavonási időn belül lehet."
        default: nil
        }
    }
}

private enum AgentStepKind { case waiting, pending, done, failed, skipped, undone, kept }

private struct AgentStep {
    let symbol: String
    let hue: PCHue
    let title: String
    let detail: String
    let reversible: Bool
    var yes: String? = nil

    static let all: [AgentStep] = [
        AgentStep(symbol: "dumbbell.fill", hue: .load, title: "A heti két edzés áttétele jövő hétre",
                  detail: "Szerdai és pénteki edzés, egy héttel később.", reversible: true),
        AgentStep(symbol: "drop.fill", hue: .sky, title: "A mai 2 liter víz beírása",
                  detail: "Egy bejegyzés a mai napra.", reversible: true),
        AgentStep(symbol: "bell.fill", hue: .lavender, title: "Esti emlékeztető 22:00-ra",
                  detail: "Minden este lefekvésre, jövő hét végéig.", reversible: true),
        AgentStep(symbol: "bed.double.fill", hue: .recovery, title: "Pihenőhét jelölése holnaptól",
                  detail: "A heti terved könnyített változatra vált.", reversible: false,
                  yes: "Felülírja a heti tervedet: a „Mehet” gomb erre is igent jelent."),
    ]
}

struct AgentScreen: View {
    @State private var state = AgentState.initial(.proposed)
    @State private var closed = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        DemoPage(screen: .agent, state: $state) { s in
            if s == .offline { DemoOfflineLine(text: "Nincs internet · a tervet nem lehet megerősíteni") }
            request
            PCAtlasNote(text: intro(s))
            if closed {
                PCSecondaryButton("A terv megnyitása", symbol: "checklist") { closed = false }
            } else {
                plan(s)
            }
            if s == .partial || s == .retryRefused || s == .retryExpired || s == .retryNeedsYes {
                DemoFinePrint(text: "A kész lépések a helyükön maradtak, az újrapróbálás csak a sikertelent érinti.")
            }
        }
        .onChange(of: state) { closed = false }
    }

    /// What he asked for, on his own side of the conversation.
    private var request: some View {
        Text("Holnaptól pihenőhét: tedd át a heti két edzést jövő hétre, írd be a mai 2 liter vizet, és este 22:00-kor emlékeztess lefekvésre.")
            .font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16).padding(.vertical, 12)
            .background { PCPressed(radius: 20) }
            .padding(.leading, 40)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .pcNarrow()
            .accessibilityLabel("Te kérted: Holnaptól pihenőhét, a heti két edzés jövő hétre, a mai 2 liter víz beírása, lefekvési emlékeztető 22:00-kor.")
    }

    private func intro(_ s: AgentState) -> String {
        switch s {
        case .proposed, .offline: "Összeraktam egy négylépéses tervet. Nézd át, és egyetlen jóváhagyással megy az egész."
        case .running: "Rajta vagyok, sorban végzem a lépéseket."
        case .done: "Kész, mind a négy lépés megvan."
        case .undone, .partiallyUndone: "Visszavontam, amit lehetett."
        default: "Nem ment át minden, lent látod, melyik lépés akadt el és miért."
        }
    }

    // MARK: - The plan card

    private func plan(_ s: AgentState) -> some View {
        PCTile(tint: .recovery, lead: true) {
            VStack(alignment: .leading, spacing: 16) {
                // the close button steps above the title at the accessibility sizes, so no word breaks
                let head = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 8))
                    : AnyLayout(HStackLayout(spacing: 12))
                head {
                    if typeSize.isAccessibilitySize { close(s) }
                    DemoCardHead(symbol: "checklist", title: "Pihenőhét előkészítése", status: headline(s), hue: headHue(s))
                    if !typeSize.isAccessibilitySize { close(s) }
                }
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(AgentStep.all.enumerated()), id: \.offset) { i, step in
                        if i > 0 { PCRule(inset: 0) }
                        let r = result(s, i)
                        AgentStepRow(number: i + 1, step: step, kind: r.kind, reason: r.reason)
                    }
                }
                footer(s)
                buttons(s)
            }
        }
    }

    private func close(_ s: AgentState) -> some View {
        PCRoundButton("xmark", label: "A terv bezárása", size: 44) { closed = true }
            .disabled(s == .running)
            .opacity(s == .running ? 0.4 : 1)
    }

    private func headline(_ s: AgentState) -> String {
        switch s {
        case .proposed, .offline: "4 lépés, egy igennel"
        case .running: "Folyamatban"
        case .done: "Mind a 4 lépés kész"
        case .partial, .retryRefused, .retryExpired: "2 kész, 1 nem sikerült, 1 kimaradt"
        case .retryNeedsYes: "3 kész, 1 nem sikerült"
        case .undone: "3 lépés visszavonva, 1 marad"
        case .partiallyUndone: "2 visszavonva, 2 marad"
        }
    }

    private func headHue(_ s: AgentState) -> PCHue {
        switch s {
        case .partial, .retryRefused, .retryExpired, .retryNeedsYes: .food
        default: .recovery
        }
    }

    // What each step shows in this state.
    private func result(_ s: AgentState, _ i: Int) -> (kind: AgentStepKind, reason: String?) {
        switch s {
        case .proposed, .offline: return (.waiting, nil)
        case .running: return (.pending, nil)
        case .done: return (.done, nil)
        case .partial, .retryExpired:
            switch i {
            case 0: return (.failed, "Közben megváltozott az edzés időpontja, ezért nem mozgattam.")
            case 3: return (.skipped, "Az 1. lépéstől függ, ami nem sikerült.")
            default: return (.done, nil)
            }
        case .retryRefused:
            switch i {
            case 0: return (.failed, "Közben kímélő módba kerültél, ezért edzést nem teszek be.")
            case 3: return (.skipped, "Az 1. lépéstől függ, ami nem sikerült.")
            default: return (.done, nil)
            }
        case .retryNeedsYes:
            return i == 1 ? (.failed, "Ezzel a nap vize 4,6 liter lenne, a szokásos legfeljebb 4 liter fölött. Ehhez a te külön igened kell.") : (.done, nil)
        case .undone:
            return i == 3 ? (.done, "Ez nem vonható vissza, ezért marad.") : (.undone, nil)
        case .partiallyUndone:
            switch i {
            case 1: return (.kept, "Közben te is átírtad (2,5 liter), ezért megtartottam.")
            case 3: return (.done, "Ez nem vonható vissza, ezért marad.")
            default: return (.undone, nil)
            }
        }
    }

    /// One quiet line on the whole plan; what a row or the card's head already says is not repeated.
    @ViewBuilder private func footer(_ s: AgentState) -> some View {
        switch s {
        case .proposed: EmptyView()
        case .offline: line("lock.fill", "Net nélkül nem erősíthető meg: így biztos, hogy semmi nem íródik el félig.")
        case .running: line("hourglass", "Sorban futnak a lépések, ez pár másodperc.")
        case .done: line("clock.arrow.circlepath", "24 óráig visszavonható.")
        case .partial: line("clock.arrow.circlepath", "A sikertelen lépést 24 óráig újra lehet próbálni.")
        case .retryRefused: line("heart.fill", "Az újrapróbálás előtt újra megnéztem a biztonsági szabályokat: ez a lépés már nem engedett.")
        case .retryNeedsYes: line("lock.fill", "Csendben nem próbálom újra: ez most már a te külön igenedet kérné.")
        case .retryExpired: line("clock", "Több mint 24 óra telt el, ezért újrapróbálni és visszavonni már nem lehet.")
        // the rows themselves say what stayed and why
        case .undone, .partiallyUndone: EmptyView()
        }
    }

    private func line(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            PCSymbol(symbol, weight: .regular).foregroundStyle(PC.ink3).accessibilityHidden(true)
            Text(text).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .font(PCFont.footnote.weight(.medium))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func buttons(_ s: AgentState) -> some View {
        switch s {
        case .proposed:
            VStack(spacing: 10) {
                PCPrimaryButton(go, symbol: "checkmark") { state = .running }
                PCSecondaryButton("Mégse") { closed = true }
            }
            .frame(maxWidth: .infinity)
        case .offline:
            off(PCPrimaryButton(go, symbol: "checkmark") {})
        case .running:
            off(PCPrimaryButton("Folyamatban", symbol: "hourglass") {})
        case .done:
            PCSecondaryButton("Visszavonom", symbol: "arrow.uturn.backward", destructive: true) { state = .undone }
                .frame(maxWidth: .infinity)
        case .partial:
            PCPrimaryButton(again, symbol: "arrow.clockwise") { state = .retryRefused }
        case .retryRefused, .retryExpired:
            off(PCPrimaryButton(again, symbol: "arrow.clockwise") {})
        case .retryNeedsYes:
            PCPrimaryButton("Új terv kérése", symbol: "sparkles") { state = .proposed }
        case .undone, .partiallyUndone:
            EmptyView()
        }
    }

    // one-line buttons: shorter words at the accessibility sizes, so nothing is cut off
    private var go: String { typeSize.isAccessibilitySize ? "Mehet" : "Mehet mind a 4 lépés" }
    private var again: String { typeSize.isAccessibilitySize ? "Újra" : "Újrapróbálom a sikerteleneket" }

    private func off(_ button: PCPrimaryButton) -> some View {
        button.disabled(true).opacity(0.4)
    }
}

/// One step: its state's mark, its clay icon, what it does in one line; below, only what this state adds.
private struct AgentStepRow: View {
    let number: Int
    let step: AgentStep
    let kind: AgentStepKind
    let reason: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let big = typeSize.isAccessibilitySize
        let layout = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
        layout {
            HStack(spacing: 8) {
                badge.frame(width: 24, height: 38)
                PCGlyphSeat(step.symbol, hue: step.hue, size: 38)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(step.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                Text(step.detail).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                DemoFlow(spacing: 6) {
                    if let (text, hue) = status { DemoTag(text: text, hue: hue) }
                    // a step already taken back (or kept) says only that
                    if kind != .undone && kind != .kept {
                        DemoTag(text: step.reversible ? "Visszavonható" : "Nem vonható vissza", hue: step.reversible ? .neutral : .food)
                    }
                }
                if let yes = step.yes, kind == .waiting { note(yes, PCHue.food.text) }
                if let reason { note(reason, kind == .failed ? PC.worseText : PC.ink2) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }

    private func note(_ text: String, _ color: Color) -> some View {
        Text(text).font(PCFont.footnote.weight(.medium)).foregroundStyle(color).fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var badge: some View {
        switch kind {
        case .waiting:
            Text("\(number)").font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(PC.ink2)
                .frame(width: 24, height: 24).background(Circle().strokeBorder(PC.ink3.opacity(0.6), lineWidth: 1.5))
                .accessibilityLabel("\(number). lépés")
        case .pending: ProgressView().controlSize(.small).tint(PC.ink).accessibilityLabel("Folyamatban")
        case .done: symbol("checkmark", PC.better)
        case .failed: symbol("xmark", PC.worse)
        case .skipped: symbol("minus", PC.ink3)
        case .undone: symbol("arrow.uturn.backward", PC.ink2)
        case .kept: symbol("lock.fill", PCHue.food.text)
        }
    }

    /// Drawn marks; the word in the tag says the same for VoiceOver.
    private func symbol(_ name: String, _ color: Color) -> some View {
        Image(systemName: name).font(.system(size: 12, weight: .heavy)).foregroundStyle(color)
            .frame(width: 24, height: 24).background(Circle().fill(color.opacity(0.18)))
            .accessibilityHidden(true)
    }

    private var status: (String, PCHue)? {
        switch kind {
        case .waiting: nil
        case .pending: ("függőben", .neutral)
        case .done: ("kész", .recovery)
        case .failed: ("nem sikerült", .load)
        case .skipped: ("kihagyva", .neutral)
        case .undone: ("visszavonva", .neutral)
        case .kept: ("megtartva", .food)
        }
    }
}
