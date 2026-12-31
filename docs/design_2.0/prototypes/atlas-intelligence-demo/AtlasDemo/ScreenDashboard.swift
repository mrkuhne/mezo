import SwiftUI
import BoopDesign

// Alkalmazkodó Ma (contract §3.3), shown on today's Ma page: the order is fixed (the lead card where Atlas speaks, the
// habits, the day's course, at most three messages). The server only decides what stands on the lead card and which one
// card is highlighted, and says why. Example data invented.

private enum DashState: String, DemoState {
    case `default`, workoutSoon, newDiscovery, restDay, recovery, pastDay, personalOff, loading

    var label: String {
        switch self {
        case .default: "Alap"
        case .workoutSoon: "Edzés hamarosan"
        case .newDiscovery: "Új felfedezés"
        case .restDay: "Pihenőnap"
        case .recovery: "Kímélő mód"
        case .pastDay: "Múltbeli nap"
        case .personalOff: "Személyre szabás ki"
        case .loading: "Betöltés"
        }
    }

    var note: String {
        switch self {
        case .default: "Nincs különleges helyzet: a vezető kártyán az üzenet és a következő teendő áll, kiemelés és gomb nélkül. Atlas ilyenkor is megmondja, miért."
        case .workoutSoon: "Hamarosan edzés jön: a vezető kártyára az edzés kerül, a nagy gomb elindítja, és a nap menetében ez van kiemelve."
        case .newDiscovery: "Atlas talált valamit az adataidban: a vezető kártya szól róla, a gomb a felfedezéshez visz, és az üzenetek között ez van kiemelve."
        case .restDay: "Pihenőnapon a regeneráció kerül a vezető kártyára, és a szokások vannak kiemelve."
        case .recovery: "Kímélő módban a vezető kártya a pihenésről szól, csak egy üzenet marad, hogy nyugodtabb legyen a kép."
        case .pastDay: "Egy régebbi napnál nincs gomb és nincs kiemelés: nincs mit sürgetni a múltban."
        case .personalOff: "Ha kikapcsolod a személyre szabást, mindig az alapállapot jön, kiemelés és gomb nélkül. Bármikor visszakapcsolhatod."
        case .loading: "Amíg a döntés töltődik, a vezető kártya helye vár, a többi kártya már látszik, így az oldal sosem üres."
        }
    }

    var fix: String? {
        switch self {
        case .pastDay: "A vezető kártyát, a nap menetét és az üzeneteket soha nem rejti el, a sorrend nem változik."
        default: nil
        }
    }
}

private enum DashSpot { case habits, course, messages }

private struct DashEntry: Identifiable {
    let time: String
    let title: String
    var done = false
    var lit = false
    var id: String { time + title }
}

private struct DashMessage: Identifiable {
    let symbol: String
    let title: String
    let line: String
    let time: String
    var hue: PCHue = .recovery
    var lit = false
    var id: String { title }
}

private struct DashPlan {
    var scene: String
    var object: String
    var headline: String
    var nextLabel: String? = "Következik"
    var next: String? = nil
    var cta: (label: String, symbol: String)? = nil
    var spot: DashSpot? = nil
    var spotWhy: String = ""
    var habitsDone: Int = 1
    var habitsLine: String = "Víz: 5 a 8-ból. Nyújtás: 4 napja megvan."
    var course: [DashEntry]
    var messages: [DashMessage]
    var why: [String]
}

private let dashMorning = DashMessage(symbol: "sun.max.fill", title: "Reggeli üzenet", line: "Tegnap szépen aludtál.", time: "07:40")
private let dashLesson = DashMessage(symbol: "book.closed.fill", title: "Olvasnivaló", line: "Egy rövid írás az alvásról.", time: "08:00", hue: .lavender)
private let dashExperts = DashMessage(symbol: "bubble.left.fill", title: "Szakértők", line: "Két vélemény vár rád.", time: "09:10", hue: .sky)

private let dashCourse = [
    DashEntry(time: "07:40", title: "Reggeli kitöltés", done: true),
    DashEntry(time: "12:30", title: "Ebéd"),
    DashEntry(time: "18:00", title: "Felsőtest edzés"),
]

private func dashPlan(_ s: DashState) -> DashPlan {
    let base = DashPlan(scene: "reggel", object: "pc-obj-reggel", headline: "Jó reggelt! A mai nap nyugodt.", next: "Ebéd · 12:30",
                        course: dashCourse, messages: [dashMorning, dashLesson, dashExperts], why: ["Nincs eltérés az alapsorrendtől."])
    var p = base
    switch s {
    case .default, .loading:
        break
    case .workoutSoon:
        p.scene = "terem"; p.object = "pc-obj-edzes"
        p.headline = "48 perc múlva jön a felsőtest edzés."
        p.next = "Felsőtest edzés · 18:00"
        p.cta = ("Edzés indítása", "dumbbell.fill")
        p.spot = .course; p.spotWhy = "Ma ez a következő nagy dolog."
        p.course = [DashEntry(time: "07:40", title: "Reggeli kitöltés", done: true), DashEntry(time: "12:30", title: "Ebéd", done: true),
                    DashEntry(time: "18:00", title: "Felsőtest edzés", lit: true)]
        p.why = ["Hamarosan kezdődik egy tervezett edzés.", "Ezért a nap menete kap kiemelést, és az edzés indítása a fő gomb."]
    case .newDiscovery:
        p.scene = "joslat"; p.object = "pc-obj-naplo"
        p.headline = "Találtam valamit: jobb alvás után könnyebb az edzés."
        p.cta = ("Megnézem a felfedezést", "sparkles")
        p.spot = .messages
        p.messages = [DashMessage(symbol: "sparkles", title: "Új felfedezés", line: "Jobb alvás után könnyebb az edzés.", time: "07:45", hue: .lavender, lit: true),
                      dashMorning, dashExperts]
        p.why = ["Új felfedezés vár rád.", "Nem sürgős, ezért a napod sorrendjét nem tolja félre."]
    case .restDay:
        p.scene = "piheno"; p.object = "pc-obj-sleep"
        p.headline = "Ma pihenőnap van. Töltődj fel."
        p.next = "Esti levezetés · 21:30"
        p.cta = ("Regeneráció megnyitása", "bed.double.fill")
        p.spot = .habits; p.spotWhy = "Pihenőnapon a szokások viszik a napot."
        p.course = [DashEntry(time: "07:40", title: "Reggeli kitöltés", done: true), DashEntry(time: "12:30", title: "Ebéd"),
                    DashEntry(time: "21:30", title: "Esti levezetés")]
        p.why = ["Pihenőnap: a regenerálódás kerül előre.", "A szokások most a legfontosabbak."]
    case .recovery:
        p.scene = "regen"; p.object = "pc-obj-sleep"
        p.headline = "Ma nem kell edzeni: a szervezeted pihenést kér."
        p.next = "Pihenés"
        p.cta = ("Regeneráció megnyitása", "bed.double.fill")
        p.spot = .habits; p.spotWhy = "Csak a víz és a pihenés számít."
        p.habitsDone = 1; p.habitsLine = "Víz: 5 a 8-ból. A nyújtás ma elmaradhat."
        p.course = [DashEntry(time: "07:40", title: "Reggeli kitöltés", done: true), DashEntry(time: "12:30", title: "Ebéd"),
                    DashEntry(time: "21:30", title: "Korai lefekvés")]
        p.messages = [DashMessage(symbol: "heart.fill", title: "Mai üzenet", line: "Ma csak lazán, a pihenésre figyelj.", time: "07:40")]
        p.why = ["Kímélő módban vagy, ezért a pihenés áll elöl.", "A többi üzenet most nem jön, hogy nyugodt maradjon a kép."]
    case .pastDay:
        p.scene = "kesz"; p.object = "pc-obj-tegnap"
        p.headline = "Hétfőn minden megvolt."
        p.nextLabel = nil; p.next = nil
        p.habitsDone = 3; p.habitsLine = "Víz: 8 a 8-ból. Nyújtás: megvolt."
        p.course = [DashEntry(time: "07:40", title: "Reggeli kitöltés", done: true), DashEntry(time: "12:30", title: "Ebéd", done: true),
                    DashEntry(time: "18:00", title: "Felsőtest edzés", done: true)]
        p.messages = [dashMorning]
        p.why = ["Múltbeli nap: csak az ehhez a naphoz tartozó dolgok látszanak.", "Nincs gomb, mert a múltat már nem lehet elindítani."]
    case .personalOff:
        p.why = ["A személyre szabás ki van kapcsolva, ezért nincs kiemelés."]
    }
    return p
}

struct DashboardScreen: View {
    @State private var state = DashState.initial(.default)
    @State private var whyOpen = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        DemoPage(screen: .dashboard, state: $state) { s in
            let p = dashPlan(s)
            if s == .loading {
                PCBone(height: 200, radius: PC.tileRadius).pcWide().accessibilityLabel("Atlas még dönt")
            } else {
                lead(p)
                why(p, s: s)
            }
            habits(p)
            course(p)
            messages(p)
        }
    }

    // MARK: the lead card

    private func lead(_ p: DashPlan) -> some View {
        PCSceneCard(hue: .recovery, scene: p.scene, object: p.object, fallback: "sun.max.fill", height: 184) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 7) {
                    PCAtlasMark(size: 20)
                    Text("Atlas üzenete").font(PCFont.label).foregroundStyle(PCHue.recovery.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(p.headline).font(PCFont.display(24, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        } foot: {
            VStack(alignment: .leading, spacing: 12) {
                if let label = p.nextLabel, let next = p.next {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(label).font(PCFont.label).foregroundStyle(PC.ink3)
                        Text(next).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                } else {
                    Text("Ez a nap lezárult.").font(PCFont.body).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let cta = p.cta {
                    PCPrimaryButton(cta.label, symbol: cta.symbol) {}
                        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                }
            }
        }
    }

    private func why(_ p: DashPlan, s: DashState) -> some View {
        PCTile {
            VStack(alignment: .leading, spacing: 12) {
                Button { withAnimation(.smooth) { whyOpen.toggle() } } label: {
                    HStack(spacing: 10) {
                        Text("Miért ez van elöl?").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Image(systemName: whyOpen ? "chevron.up" : "chevron.down").font(.footnote.weight(.bold))
                            .foregroundStyle(PC.ink3).accessibilityHidden(true)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPlain())
                .accessibilityValue(whyOpen ? "nyitva" : "csukva")
                if whyOpen || s == .personalOff {
                    ForEach(p.why, id: \.self) { t in
                        Text(t).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    PCRule(inset: 0)
                    Toggle(isOn: Binding(get: { s != .personalOff }, set: { state = $0 ? .default : .personalOff })) {
                        Text("Személyre szabott Ma oldal").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .tint(PC.action)
                    Text("Kikapcsolva nincs kiemelés és nincs gomb.").font(PCFont.footnote).foregroundStyle(PC.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: the day's cards

    private func spotTag(_ p: DashPlan, _ spot: DashSpot) -> some View {
        Group {
            if p.spot == spot {
                VStack(alignment: .leading, spacing: 6) {
                    DemoTag(text: "Atlas kiemelte", hue: .recovery)
                    if !p.spotWhy.isEmpty {
                        Text(p.spotWhy).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func habits(_ p: DashPlan) -> some View {
        Button {} label: {
            PCTile {
                VStack(alignment: .leading, spacing: 12) {
                    DemoCardHead(symbol: "checklist", title: "Szokások", status: "\(p.habitsDone) kész a 3-ból")
                    spotTag(p, .habits)
                    PCBar(fraction: Double(p.habitsDone) / 3, hue: .recovery)
                    Text(p.habitsLine).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .combine)
    }

    private func course(_ p: DashPlan) -> some View {
        Button {} label: {
            PCTile {
                VStack(alignment: .leading, spacing: 12) {
                    DemoCardHead(symbol: "calendar", title: "A nap menete")
                    spotTag(p, .course)
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(p.course) { e in DashCourseRow(entry: e) }
                    }
                }
            }
        }
        .buttonStyle(PCPress())
    }

    private func messages(_ p: DashPlan) -> some View {
        PCTray {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(p.messages.enumerated()), id: \.element.id) { i, m in
                    Button {} label: {
                        let line = m.lit ? "Atlas kiemelte. \(m.line)" : m.line
                        // largest sizes: no icon and no side column, so no word breaks in the middle
                        if typeSize.isAccessibilitySize {
                            PCShelfRow(title: m.title, line: "\(line) \(m.time)", opens: true)
                        } else {
                            PCShelfRow(symbol: m.symbol, hue: m.hue, title: m.title, line: line, opens: true) {
                                Text(m.time).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize()
                            }
                        }
                    }
                    .buttonStyle(PCPress())
                    if i < p.messages.count - 1 { PCRule() }
                }
            }
        }
    }
}

private struct DashCourseRow: View {
    let entry: DashEntry
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let big = typeSize.isAccessibilitySize
        let layout = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                         : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        layout {
            Text(entry.time).font(PCFont.number(15, .regular, relativeTo: .footnote)).foregroundStyle(PC.ink3).fixedSize()
            Text(entry.title).font(entry.lit ? PCFont.bodyStrong : PCFont.body)
                .foregroundStyle(entry.lit ? PCHue.load.text : (entry.done ? PC.ink3 : PC.ink))
                .fixedSize(horizontal: false, vertical: true)
            if !big { Spacer(minLength: 0) }
            if entry.done {
                Image(systemName: "checkmark").font(.footnote.weight(.bold)).foregroundStyle(PCHue.recovery.text)
            } else if entry.lit {
                Image(systemName: "star.fill").font(.footnote).foregroundStyle(PCHue.load.text)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(entry.time), \(entry.title)\(entry.done ? ", kész" : "")\(entry.lit ? ", kiemelve" : "")")
    }
}
