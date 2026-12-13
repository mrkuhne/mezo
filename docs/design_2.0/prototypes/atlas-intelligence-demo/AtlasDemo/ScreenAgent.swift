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
        case .retryNeedsYes: "Ha egy lépés most már a te külön igenedet kérné, nem próbálja újra csendben — új tervet ajánl."
        case .retryExpired: "Újrapróbálni csak a 24 órás visszavonási időn belül lehet."
        default: nil
        }
    }
}

private enum StepKind { case waiting, pending, done, failed, skipped, undone, kept }

private struct StepSpec {
    let title: String
    let detail: String
    let reversible: Bool
    var yes: String? = nil
}

private let steps: [StepSpec] = [
    StepSpec(title: "A heti két edzés áttétele jövő hétre", detail: "Szerdai és pénteki edzés, egy héttel később.", reversible: true),
    StepSpec(title: "A mai 2 liter víz beírása", detail: "Egy bejegyzés a mai napra.", reversible: true),
    StepSpec(title: "Esti emlékeztető 22:00-ra", detail: "Minden este lefekvésre, jövő hét végéig.", reversible: true),
    StepSpec(title: "Pihenőhét jelölése holnaptól", detail: "A heti terved könnyített változatra vált.", reversible: false,
             yes: "Felülírja a heti tervedet, ezért ehhez külön igen kell, és a „Mehet” gomb ezt is jelenti."),
]

struct AgentScreen: View {
    @State private var state = AgentState.initial(.proposed)

    var body: some View {
        DemoPage(screen: .agent, state: $state) { s in
            if s == .offline { DemoOfflineLine(text: "Nincs internet · a tervet nem lehet megerősíteni") }
            ChatUserBubble(text: "Holnaptól pihenőhét: tedd át a heti két edzést jövő hétre, írd be a mai 2 liter vizet, és este 22:00-kor emlékeztess lefekvésre.")
            ChatAtlasAnswer(text: intro(s))
            PlanCard(state: s, set: { state = $0 })
            if s == .partial || s == .retryRefused || s == .retryExpired || s == .retryNeedsYes {
                DemoFinePrint(text: "A kész lépések helyükön maradtak, csak a sikertelent érinti az újrapróbálás.")
            }
        }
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
}

// MARK: - The plan card (laid out like the app's chat action card)

private struct PlanCard: View {
    let state: AgentState
    let set: (AgentState) -> Void
    @State private var closed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if closed {
            Button("A terv bezárva · megnyitom") { closed = false }
                .font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2).frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 16) {
                titleRow
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { i, spec in
                        let r = result(i)
                        StepRow(number: i + 1, spec: spec, kind: r.kind, reason: r.reason, last: i == steps.count - 1)
                    }
                }
                footer
                buttons
            }
            .padding(18)
            .background { VKCardBackground() }
            .vkTint(VK.terheles, at: .topLeading, strength: 0.2)
            .accessibilityElement(children: .contain)
        }
    }

    private var titleRow: some View {
        HStack(spacing: 10) {
            Image(systemName: "list.bullet.rectangle").font(.title3).foregroundStyle(VK.terheles2).frame(width: 34, height: 34)
                .accessibilityHidden(true)
            Text("Pihenőhét előkészítése").font(.headline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            Button { closed = true } label: {
                Image(systemName: "xmark").font(.footnote.weight(.bold)).foregroundStyle(VK.ink2)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel("Mégse")
            .disabled(state == .running)
            .padding(.trailing, -12)
        }
    }

    // What each step shows in this state.
    private func result(_ i: Int) -> (kind: StepKind, reason: String?) {
        switch state {
        case .proposed, .offline: return (.waiting, nil)
        case .running: return (.pending, nil)
        case .done: return (.done, nil)
        case .partial:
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
        case .retryExpired:
            switch i {
            case 0: return (.failed, "Közben megváltozott az edzés időpontja, ezért nem mozgattam.")
            case 3: return (.skipped, "Az 1. lépéstől függ, ami nem sikerült.")
            default: return (.done, nil)
            }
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

    @ViewBuilder private var footer: some View {
        switch state {
        case .proposed:
            VStack(alignment: .leading, spacing: 6) {
                note("arrow.uturn.backward", "Az 1., 2. és 3. lépés visszavonható, a 4. nem.")
                note("hand.raised", "A 4. lépés külön igent kér, ezt a jóváhagyásod is jelenti.")
            }
        case .offline:
            note("wifi.slash", "Net nélkül nem erősíthető meg: így biztos, hogy semmi nem íródik el félig.")
        case .running: note("hourglass", "Sorban futnak a lépések, ez pár másodperc.")
        case .done: note("clock.arrow.circlepath", "24 óráig visszavonható.")
        case .partial: note("exclamationmark.triangle", "2 lépés kész, 1 nem sikerült, 1 kimaradt. A sikerteleneket újra lehet próbálni.")
        case .retryRefused: note("shield.lefthalf.filled", "Az újrapróbálás előtt újra megnéztem a biztonsági szabályokat: ez a lépés már nem engedett.")
        case .retryNeedsYes: note("hand.raised", "Csendben nem próbálom újra: ez most már a te külön igenedet kérné.")
        case .retryExpired: note("clock.badge.xmark", "Több mint 24 óra telt el, ezért újrapróbálni és visszavonni már nem lehet.")
        case .undone: note("arrow.uturn.backward.circle", "Visszavonva: 3 lépés. A pihenőhét jelölése nem vonható vissza.")
        case .partiallyUndone: note("arrow.uturn.backward.circle", "Visszavonva: 2 lépés, 1 megtartva, 1 nem vonható vissza.")
        }
    }

    private func note(_ icon: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: icon).font(.footnote).foregroundStyle(VK.ink3)
            Text(text).font(.footnote.weight(.medium)).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private var buttons: some View {
        switch state {
        case .proposed:
            HStack(spacing: 10) {
                VKButton("Mehet mind a 4 lépés", primary: true) { set(.running) }
                VKButton("Mégse", primary: false) { closed = true }.frame(maxWidth: 120)
            }
        case .offline:
            VKButton("Mehet mind a 4 lépés", primary: true) {}.disabled(true)
        case .running:
            HStack(spacing: 10) {
                VKButton("Mehet mind a 4 lépés", primary: true, busy: true) {}.disabled(true)
                VKButton("Mégse", primary: false) {}.disabled(true).frame(maxWidth: 120)
            }
        case .done:
            VKButton("Visszavonom", style: .destructive, icon: "arrow.uturn.backward") { set(.undone) }
        case .partial:
            VKButton("Újrapróbálom a sikerteleneket", primary: true, icon: "arrow.clockwise") { set(.retryRefused) }
        case .retryRefused:
            VKButton("Újrapróbálom a sikerteleneket", primary: true, icon: "arrow.clockwise") {}.disabled(true)
        case .retryNeedsYes:
            VKButton("Új terv kérése", primary: true, icon: "sparkles") { set(.proposed) }
        case .retryExpired:
            VKButton("Újrapróbálom a sikerteleneket", primary: true, icon: "arrow.clockwise") {}.disabled(true)
        case .undone, .partiallyUndone:
            EmptyView()
        }
    }
}

private struct StepRow: View {
    let number: Int
    let spec: StepSpec
    let kind: StepKind
    let reason: String?
    let last: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                badge.frame(width: 28, height: 28)
                if !last { Rectangle().fill(VK.hairline).frame(width: 1).frame(maxHeight: .infinity) }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(spec.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                Text(spec.detail).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    DemoTag(spec.reversible ? "Visszavonható" : "Nem vonható vissza", color: spec.reversible ? VK.better : VK.terheles2)
                    if let (text, color) = status { DemoTag(text, color: color) }
                }
                if spec.yes != nil, kind == .waiting {
                    reasonLine("exclamationmark.circle", spec.yes!, VK.terheles2)
                }
                if let reason { reasonLine(kind == .failed ? "exclamationmark.circle" : "info.circle", reason, kind == .failed ? VK.worse : VK.ink2) }
            }
            .padding(.bottom, last ? 0 : 16)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var badge: some View {
        switch kind {
        case .pending: ProgressView().controlSize(.small)
        case .done: Image(systemName: "checkmark.circle.fill").font(.title3).foregroundStyle(VK.better)
        case .failed: Image(systemName: "xmark.circle.fill").font(.title3).foregroundStyle(VK.worse)
        case .skipped: Image(systemName: "minus.circle").font(.title3).foregroundStyle(VK.ink3)
        case .undone: Image(systemName: "arrow.uturn.backward.circle").font(.title3).foregroundStyle(VK.ink2)
        case .kept: Image(systemName: "lock.circle").font(.title3).foregroundStyle(VK.terheles2)
        case .waiting:
            Text("\(number)").font(.footnote.weight(.bold)).foregroundStyle(VK.ink2)
                .frame(width: 26, height: 26).background(Circle().fill(VK.track))
        }
    }

    private var status: (String, Color)? {
        switch kind {
        case .waiting: nil
        case .pending: ("függőben", VK.ink2)
        case .done: ("kész", VK.better)
        case .failed: ("nem sikerült", VK.worse)
        case .skipped: ("kihagyva", VK.ink3)
        case .undone: ("visszavonva", VK.ink2)
        case .kept: ("megtartva", VK.terheles2)
        }
    }

    private func reasonLine(_ icon: String, _ text: String, _ color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: icon).font(.caption).foregroundStyle(color)
            Text(text).font(.footnote).foregroundStyle(color).fixedSize(horizontal: false, vertical: true)
        }
    }
}
