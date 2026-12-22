import SwiftUI
import BoopCore
import BoopDesign

// MARK: - A célod: the goal, its pace and length; the day without training and what it burns

/// The four goals as today: name, line and the clay mark that says it.
let prvGoals: [(title: String, line: String, symbol: String)] = [
    ("Fogyás", "Zsírvesztés, az izom megtartásával", "flame.fill"),
    ("Tartás", "Súly marad, kevesebb zsír, több izom", "scalemass.fill"),
    ("Lean bulk", "Lassú, tiszta izomépítés", "leaf.fill"),
    ("Izomépítés", "Gyorsabb tömegnövelés", "figure.strengthtraining.traditional"),
]

/// 2 · „Merre tartasz?" The goal, its pace (kilos a week) and its length; what it leads to sits on top, live.
struct PRVCel: View {
    @Environment(RTModel.self) private var d

    var body: some View {
        PRVStep(step: .cel, title: "Merre tartasz?") {
            if let now = d.weightKg { PRVWeightWell(now: now, then: now + d.weekKg * d.weeks, weeks: Int(d.weeks)) }
            VStack(spacing: 10) {
                ForEach(0..<4, id: \.self) { i in
                    PIChoiceRow(symbol: prvGoals[i].symbol, title: prvGoals[i].title, line: prvGoals[i].line, picked: d.goal == i) {
                        d.goal = i
                    }
                }
            }
            .sensoryFeedback(.selection, trigger: d.goal)
            if d.goal != 1 {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Tempó, hetente").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    PRVPacePicker(labels: (0..<3).map { PRVLines.pace(d.paceSet[$0], weightKg: d.weightKg) }, selected: d.pace) { d.pace = $0 }
                    Text("A középső a legtöbbeknek tartható.").font(PCFont.footnote).foregroundStyle(PC.ink3)
                }
            }
            PCStepper(label: PRVLines.starts(d.draft, start: d.draft.startDate(today: d.clock(), calendar: .current), today: d.clock()),
                      value: "\(Int(d.weeks)) hét",
                      onDown: { d.weeks = max(4, d.weeks - 1) }, onUp: { d.weeks = min(8, d.weeks + 1) })
                .accessibilityHint("A Rutin hossza, 4 és 8 hét között; a blokkod is ennyi hetes lesz")
        }
    }
}

/// Three paces as low raised keys in a row (one under the other at the accessibility sizes): the drawn pace (rising
/// bars) and its amount; the chosen one pressed in.
struct PRVPacePicker: View {
    let labels: [String]
    let selected: Int
    let onPick: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
            ForEach(Array(labels.enumerated()), id: \.offset) { i, t in
                let on = i == selected
                Button { onPick(i) } label: {
                    HStack(spacing: 8) {
                        HStack(alignment: .bottom, spacing: 2) {
                            ForEach(1...3, id: \.self) { b in
                                Capsule().fill(b <= i + 1 ? (on ? PC.action : PC.ink3) : PC.ink3.opacity(0.22))
                                    .frame(width: 4, height: CGFloat(5 + b * 4))
                            }
                        }
                        Text(t).font(PCFont.number(16, .semibold, relativeTo: .body)).foregroundStyle(on ? PC.ink : PC.ink2)
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background { if on { PCPressed(radius: 18) } else { PCRaised(radius: 18) } }
                    .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(PCPress(tick: false))
                .accessibilityLabel(["Lassú", "Közepes", "Gyors"][i] + " tempó: heti \(t)")
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
        .sensoryFeedback(.selection, trigger: selected)
    }
}

/// Where the goal leads, read: today's weight quiet, a drawn arrow, the weight at the end, one size; the weeks beside.
struct PRVWeightWell: View {
    let now: Double
    let then: Double
    let weeks: Int
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let same = abs(then - now) < 0.05
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                                                  : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        layout {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                if same {
                    Text("\(rtDec(now)) kg").foregroundStyle(PC.ink)
                } else {
                    Text(rtDec(now)).foregroundStyle(PC.ink3)
                    PCSymbol("arrow.right").font(.title3.weight(.bold)).foregroundStyle(PC.ink3)
                    Text("\(rtDec(then)) kg").foregroundStyle(PC.ink).contentTransition(.numericText(value: then))
                }
            }
            .lineLimit(1).minimumScaleFactor(0.6)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 6) }
            Text(same ? "marad \(weeks) hétig" : "\(weeks) hét múlva").font(PCFont.bodyStrong).foregroundStyle(PRVChapter.cel.hue.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(PCFont.number(30, .semibold, relativeTo: .title))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18).padding(.vertical, 16)
        .background { PCPressed(radius: PC.wellRadius) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(same ? "Marad \(rtDec(now)) kilogramm" : "Most \(rtDec(now)) kilogramm, \(weeks) hét múlva \(rtDec(then)) kilogramm")
    }
}

/// 3 · „Milyen egy napod?" Work and steps; the rest day's energy they add up to sits on top, „Hogyan számoltam?" behind it.
struct PRVEletmod: View {
    @Environment(RTModel.self) private var d
    @State private var how = false
    private let kinds: [(String, String, String)] = [
        ("Ülő", "Irodai munka, a nap nagy részében ülsz.", "doc.text.fill"),
        ("Vegyes", "Ülsz is, állsz is, jársz is napközben.", "figure.walk"),
        ("Fizikai", "Egész nap talpon vagy, fizikai munkát végzel.", "figure.strengthtraining.traditional"),
    ]

    var body: some View {
        PRVStep(step: .eletmod, title: "Milyen egy napod?", why: "Edzés nélkül, egy átlagos hétköznapon.") {
            HStack(spacing: 12) {
                PCSymbol("flame.fill", size: 26).foregroundStyle(PCHue.food.strong)
                (Text("\(prvK(d.base)) kcal").font(PCFont.number(30, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                 + Text("  egy\u{00A0}pihenőnapon").font(PCFont.bodyStrong).foregroundStyle(PRVChapter.cel.hue.text))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                PCRoundButton("info", label: "Hogyan számoltam?", size: 40) { how = true }
            }
            .padding(.leading, 18).padding(.trailing, 12).padding(.vertical, 12)
            .background { PCPressed(radius: PC.wellRadius) }
            .accessibilityElement(children: .contain)
            VStack(spacing: 10) {
                ForEach(0..<3, id: \.self) { i in
                    PIChoiceRow(symbol: kinds[i].2, title: kinds[i].0, line: kinds[i].1, picked: d.activity == i) { d.activity = i }
                }
            }
            .sensoryFeedback(.selection, trigger: d.activity)
            VStack(alignment: .leading, spacing: 10) {
                PRVGroupHead(title: "Lépés naponta")
                PCScale(label: "Lépés naponta", value: d.steps, step: 500, range: 2000...20000, hue: .recovery,
                        format: { piThousands(Int($0)) },
                        onChange: { d.steps = $0 },
                        onSet: { typed in
                            if let v = Double(typed.filter(\.isNumber)) { d.steps = min(20000, max(2000, (v / 500).rounded() * 500)) }
                        })
            }
        }
        .sheet(isPresented: $how) { PRVHowSheet().environment(d).pcSheetStyle([.large]) }
    }
}

/// „Hogyan számoltam?" The rest day's energy built up part by part: what the body burns at rest, the day, the goal; then
/// what a training day and a sport day add. Each part a row on one tray with its clay mark, its amount and its bar.
struct PRVHowSheet: View {
    @Environment(RTModel.self) private var d
    @Environment(\.dismiss) private var dismiss

    private var fat: Double? { d.profile?.bodyFatPct }
    private var restLine: String {
        if let w = d.weightKg, let f = fat { return "Ennyit éget a \(rtDec(w * (1 - f / 100))) kg sovány tömeged, ha egész nap fekszel." }
        return "Ennyit éget a tested, ha egész nap fekszel: a súlyodból, a magasságodból és a korodból számolva."
    }
    private var formulaLine: String {
        fat != nil
            ? "Az alapégetést a Katch–McArdle-képlettel számolom, mert ismerem a testzsírodat; ez pontosabb, mint a csak súlyból számoló képletek."
            : "Az alapégetést a Mifflin–St Jeor-képlettel számolom a súlyodból, a magasságodból és a korodból. Ha megadod a testzsírodat, pontosabb lesz."
    }

    var body: some View {
        let top = max(d.base + max(d.gymKcal, d.sportKcal), 1)
        let pace = String(format: "%+.2f", d.weekKg).replacingOccurrences(of: ".", with: ",")
        PCSheetPage("Hogyan számoltam?", onClose: { dismiss() }) {
            VStack(spacing: 0) {
                part("bed.double.fill", .lavender, "A tested nyugalomban", restLine, start: 0, amount: d.bmr, top: top, sign: "")
                PCRule(inset: 66)
                part("figure.walk", .recovery, "A napod",
                     "\(["Ülő", "Vegyes", "Fizikai"][d.activity]) munka és napi \(rtNum(d.steps)) lépés.",
                     start: d.bmr, amount: d.move, top: top, sign: "+")
                PCRule(inset: 66)
                part("target", .load, "A célod", d.goal == 1 ? "Tartás: nincs többlet és nincs hiány." : "\(prvGoals[d.goal].title): heti \(pace) kg.",
                     start: d.bmr + d.move, amount: d.balance, top: top, sign: d.balance < 0 ? "−" : "+")
            }
            .padding(.vertical, 4)
            .background { PCRaised(radius: PC.tileRadius) }
            HStack(spacing: 10) {
                PCSymbol("flame.fill", size: 22).foregroundStyle(PCHue.food.strong)
                Text("Pihenőnapi keret").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Spacer()
                Text("\(prvK(d.base)) kcal").font(PCFont.number(22, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
            }
            .padding(.horizontal, 18).padding(.vertical, 14)
            .background { PCPressed(radius: PC.wellRadius) }
            .accessibilityElement(children: .combine)
            VStack(spacing: 0) {
                part("dumbbell.fill", .load, "Edzésnapon", "Egy \([45, 60, 75, 90][d.minutes]) perces edzés, szénhidrátként visszaadva.",
                     start: d.base, amount: d.gymKcal, top: top, sign: "+")
                PCRule(inset: 66)
                part("figure.volleyball", .sky, "Sportnapon", "A sportod, a nehézsége szerint.", start: d.base, amount: d.sportKcal, top: top, sign: "+")
            }
            .padding(.vertical, 4)
            .background { PCRaised(radius: PC.tileRadius) }
            Text(formulaLine + " A fehérjéd \(d.goal == 0 ? "2,2" : "2,0") g testsúlykilónként: \(rtNum(d.protein)) g.")
                .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            Text("Kiinduló becslés, ±150 kcal. Két hét naplózás után a valódi súlyváltozásodból számolom újra.")
                .font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
        } foot: {
            PCStepFoot("Értem") { dismiss() }
        }
    }

    private func part(_ symbol: String, _ hue: PCHue, _ title: String, _ line: String, start: Double, amount: Double, top: Double,
                      sign: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
                PCGlyphSeat(symbol, hue: hue, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    Text(line).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 6)
                Text("\(sign)\(rtNum(abs(amount)))").font(PCFont.number(19, .semibold, relativeTo: .body)).foregroundStyle(hue.text)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(PC.well)
                    Capsule().fill(hue.strong)
                        .frame(width: max(6, g.size.width * abs(amount) / top))
                        .offset(x: g.size.width * min(start, start + amount) / top)
                }
            }
            .frame(height: 8)
            .padding(.leading, 50)
            .accessibilityHidden(true)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}
