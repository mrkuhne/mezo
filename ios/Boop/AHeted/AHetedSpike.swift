#if DEBUG
import SwiftUI
import BoopCore
import BoopDesign

// THROWAWAY SPIKE (`mezo-r36n9.320`, branch spike/boop-a-heted): „A heted" — the Monday card on Ma, the weekly page,
// the Napló row. Invented, real-looking data; no server. Launch: `-spikeAHeted card|page|naplo|sheet`, `-hetedScroll N`.

@MainActor @Observable final class AHetedSpikeNav {
    static let shared = AHetedSpikeNav()
    var open = false
    var mode: String? { UserDefaults.standard.string(forKey: "spikeAHeted") }
}

// MARK: - Invented week

struct SpikeDay: Identifiable { let id: Int; let letter: String; let sleep: Double; let workout: Bool; let mood: Int? }
struct SpikePattern: Identifiable { let id: Int; let title: String; let mechanism: String; let hits: Int; let misses: Int; let chips: [String] }
struct SpikeFact: Identifiable { let id: Int; let text: String; let from: String }
struct SpikeKept: Identifiable { let id: Int; let title: String; let confirmed: Bool }

enum SpikeWeek {
    static let range = "dec. 1–7."
    static let days: [SpikeDay] = [
        .init(id: 0, letter: "H", sleep: 7.2, workout: true, mood: 4), .init(id: 1, letter: "K", sleep: 6.1, workout: false, mood: 3),
        .init(id: 2, letter: "Sze", sleep: 7.8, workout: true, mood: 4), .init(id: 3, letter: "Cs", sleep: 5.4, workout: false, mood: 2),
        .init(id: 4, letter: "P", sleep: 6.6, workout: true, mood: 3), .init(id: 5, letter: "Szo", sleep: 8.3, workout: false, mood: 5),
        .init(id: 6, letter: "V", sleep: 7.5, workout: false, mood: nil),
    ]
    static let monthTitle = "November"
    static let month = "Novemberben a hét közepi edzések lettek a gerinc: négy hétből háromban megvolt a szerdai alkalom, és ezeken a heteken a csütörtöki energiád is jobb volt. A hónap második felében rövidebbek lettek az éjszakák, főleg hétköznap.\n\nA vasárnapi előkészítés két hétvégén is megmentette a hétfőt."
    static let storyTitle = "A hét, ami szerdán fordult"
    static let story = "A hét lassan indult: kedden rövid éjszaka után kihagytad a sétát, és este fáradtnak írtad magad. Szerdán viszont minden összeállt — reggel edzés, ebédre rendes fehérje, és a check-inben is felfelé mozdult a hangulatod.\n\nCsütörtökön visszajött a fáradtság, de pénteken újra edzettél, és a hétvége kipihent volt: szombaton több mint nyolc órát aludtál.\n\nA hét mintája ismerős: ahol megvan az alvás, ott megvan az edzés is."
    static let wentWell = "Három edzés a héten, és mindhárom után jobb volt a másnapod."
    static let watchOut = "A csütörtöki rövid éjszaka után kétszer is elmaradt az ebéd — ez a hét legrosszabb napja lett."
    static let patterns: [SpikePattern] = [
        .init(id: 1, title: "Edzésnapok után jobban alszol", mechanism: "Az edzéses napok éjszakáján átlagosan fél órával többet alszol, mint a pihenőnapokon.", hits: 6, misses: 2, chips: ["8 hétből", "6-szor igaz", "edzés · alvás"]),
        .init(id: 2, title: "A késői vacsora rontja a reggeli energiát", mechanism: "Ha 21 óra után eszel, másnap reggel alacsonyabbra jelölöd az energiád.", hits: 4, misses: 1, chips: ["5 alkalom", "4-szer igaz", "étel · energia"]),
        .init(id: 3, title: "Hétfőn ritkábban jut idő ebédre", mechanism: "Az utolsó hat hétfőből négyen hiányzik az ebéd a naplóból.", hits: 4, misses: 2, chips: ["6 hétfő", "4-szer igaz"]),
    ]
    static let facts: [SpikeFact] = [
        .init(id: 1, text: "Szerdán reggel edzel a legszívesebben.", from: "A heti visszatekintésből"),
        .init(id: 2, text: "A kávét délután 2 után kerülöd, mert rontja az alvásod.", from: "Egy beszélgetésből"),
        .init(id: 3, text: "Hétvégén később kelsz, de ugyanannyit alszol.", from: "A heti visszatekintésből"),
        .init(id: 4, text: "A futás helyett most a kerékpárt szereted.", from: "Egy beszélgetésből"),
        .init(id: 5, text: "A fehérjecélod napi 140 gramm körül van.", from: "Több tény összevonásából"),
    ]
    static let kept: [SpikeKept] = [
        .init(id: 1, title: "Rövid éjszaka után nehezebb az edzés", confirmed: true),
        .init(id: 2, title: "A reggeli séta javítja a délutáni energiát", confirmed: true),
        .init(id: 3, title: "Stresszes napokon többet nassolsz", confirmed: false),
        .init(id: 4, title: "Az esti képernyő későbbre tolja az elalvást", confirmed: true),
    ]
}

// MARK: - Week shape

/// Seven columns: sleep as a bar, a workout mark, the check-in mood as a dot.
struct SpikeWeekShape: View {
    var compact = false
    var body: some View {
        HStack(alignment: .bottom, spacing: compact ? 6 : 10) {
            ForEach(SpikeWeek.days) { d in
                VStack(spacing: compact ? 4 : 6) {
                    Circle().fill(moodColor(d.mood)).frame(width: compact ? 5 : 7, height: compact ? 5 : 7)
                    RoundedRectangle(cornerRadius: compact ? 3 : 5, style: .continuous)
                        .fill(LinearGradient(colors: [VK.alvas2, VK.alvas], startPoint: .top, endPoint: .bottom))
                        .frame(height: (compact ? 30 : 76) * max(0.18, (d.sleep - 4.5) / 4))
                        .overlay(alignment: .bottom) {
                            if d.workout {
                                Circle().fill(VK.terheles).frame(width: compact ? 6 : 10, height: compact ? 6 : 10)
                                    .padding(.bottom, compact ? 3 : 5)
                            }
                        }
                    if !compact { Text(d.letter).font(.caption2.weight(.medium)).foregroundStyle(VK.ink3) }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A hét formája: három edzés, a leghosszabb éjszaka szombaton, a legrövidebb csütörtökön.")
    }
    private func moodColor(_ m: Int?) -> Color {
        guard let m else { return VK.track }
        return m >= 4 ? VK.better : (m == 3 ? VK.terheles2 : VK.worse)
    }
}

private struct SpikeLegend: View {
    var body: some View {
        HStack(spacing: 14) {
            item(Capsule().fill(VK.alvas).frame(width: 12, height: 6), "alvás")
            item(Circle().fill(VK.terheles).frame(width: 8, height: 8), "edzés")
            item(Circle().fill(VK.better).frame(width: 7, height: 7), "hangulat")
        }
        .font(.caption).foregroundStyle(VK.ink2)
    }
    private func item(_ s: some View, _ t: String) -> some View { HStack(spacing: 5) { s; Text(t) } }
}

// MARK: - The Monday card on Ma

struct AHetedSpikeCard: View {
    let onOpen: () -> Void
    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 14) {
                VKGlossCardHead(symbol: "calendar", art: "ikon-journal", hue: VK.alvas, title: "A heted", trailing: SpikeWeek.range)
                Text(SpikeWeek.storyTitle).font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true)
                SpikeWeekShape(compact: true).frame(height: 44)
                HStack(spacing: 10) {
                    VKGlossIcon(symbol: "sparkles", hue: VK.alvas, size: 13, art: "ikon-memory").frame(width: 26, height: 26)
                    Text("3 új minta és 5 dolog rólad vár a döntésedre").font(.subheadline).foregroundStyle(VK.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("Megnézem a hetem").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ground)
                    .frame(maxWidth: .infinity, minHeight: 46).background(Capsule().fill(VK.fg))
            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .background { VKGlass() }
            .vkTint(VK.alvas, strength: 0.24)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Megnyitja a heted")
    }
}

// MARK: - The Napló row

struct AHetedSpikeNaploRow: View {
    let onOpen: () -> Void
    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("A heted").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    Text(SpikeWeek.range + " · " + SpikeWeek.storyTitle).font(.footnote).foregroundStyle(VK.ink2).lineLimit(2)
                }
                Spacer(minLength: 8)
                SpikeWeekShape(compact: true).frame(width: 96, height: 40)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
            }
            .padding(16).background { VKGlass() }.vkTint(VK.alvas, strength: 0.16)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - The page

struct AHetedSpikePage: View {
    let onClose: () -> Void
    @State private var storyOpen = false
    @State private var monthOpen = false
    @State private var patternVerdict: [Int: String] = [2: "Igaznak jelölted"]
    @State private var factVerdict: [Int: String] = [:]
    @State private var evidence: SpikePattern?
    @State private var refine: SpikeFact?
    @State private var weekBack = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: VK.gap) {
                    hero.id("top")
                    VStack(spacing: VK.gap) {
                        if weekBack == 0 { monthCard.id("month") }
                        storyCard.id("story")
                        lessons.id("lessons")
                        if weekBack == 0 {
                            head("Új minták", "Legfeljebb három egy héten").id("patterns")
                            ForEach(SpikeWeek.patterns) { patternCard($0) }
                            head("Ezt tanultam rólad", "Ha nem igaz, nem használom").id("facts")
                            ForEach(SpikeWeek.facts) { factCard($0) }
                        }
                    }
                    .padding(.horizontal, 16)
                    if weekBack == 0 {
                        head("Megtartott minták", "Ezekre építek a reggeli üzenetben").padding(.horizontal, 16).id("kept")
                        VKMezoCarousel(items: SpikeWeek.kept, height: 132, widthFraction: 0.62) { keptCard($0) }
                    }
                    VStack(spacing: VK.gap) {
                        hetiTanulas.id("heti")
                        if weekBack == 0 { done.id("done") }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 60)
            }
            .scrollIndicators(.hidden)
            .task {
                if let n = UserDefaults.standard.string(forKey: "hetedScroll") {
                    try? await Task.sleep(for: .milliseconds(900)); proxy.scrollTo(n, anchor: .top)
                }
                if UserDefaults.standard.string(forKey: "spikeAHeted") == "sheet" {
                    try? await Task.sleep(for: .milliseconds(900)); evidence = SpikeWeek.patterns[0]
                }
                if UserDefaults.standard.bool(forKey: "hetedPast") { weekBack = 1 }
            }
        }
        .background(VK.ground.ignoresSafeArea())
        .sheet(item: $evidence) { p in evidenceSheet(p).presentationDetents([.medium, .large]) }
        .sheet(item: $refine) { f in refineSheet(f).presentationDetents([.medium]) }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                KVBackButton(onClose: onClose)
                VStack(alignment: .leading, spacing: 0) {
                    Text(weekBack == 0 ? "Legutóbbi hét" : "Korábbi hét").font(.subheadline).foregroundStyle(VK.ink2)
                    Text("A heted").font(.title2.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 0)
            }
            HStack {
                pager("chevron.left", "Előző hét") { withAnimation { weekBack += 1 } }
                Spacer()
                Text(weekBack == 0 ? SpikeWeek.range : "nov. 24–30.").font(.headline).foregroundStyle(VK.ink)
                Spacer()
                pager("chevron.right", "Következő hét") { withAnimation { weekBack = max(0, weekBack - 1) } }
                    .opacity(weekBack == 0 ? 0.3 : 1).disabled(weekBack == 0)
            }
            SpikeWeekShape().frame(height: 110)
            SpikeLegend()
        }
        .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 24)
        .background { VKHeroPanel(tone: .alvas) }
    }

    private func pager(_ icon: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.body.weight(.semibold)).foregroundStyle(VK.ink)
                .frame(width: 44, height: 44).background(Circle().fill(VK.fg.opacity(0.1)))
        }
        .buttonStyle(.plain).accessibilityLabel(label)
    }

    private func head(_ title: String, _ sub: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.title3.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
            Text(sub).font(.footnote).foregroundStyle(VK.ink3)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 14)
    }

    private var monthCard: some View {
        VKTintCard(hue: VK.alvas, strength: 0.26, padding: 20) {
            VStack(alignment: .leading, spacing: 10) {
                VKGlossCardHead(symbol: "calendar", art: "ikon-journal", hue: VK.alvas, title: "A hónapod", trailing: SpikeWeek.monthTitle, arrow: false)
                prose(SpikeWeek.month, open: monthOpen)
                more($monthOpen)
            }
        }
    }

    private var storyCard: some View {
        VKCard(padding: 20) {
            VStack(alignment: .leading, spacing: 10) {
                Text("A hét története").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
                Text(weekBack == 0 ? SpikeWeek.storyTitle : "Egy csendesebb hét").font(.title3.weight(.semibold)).foregroundStyle(VK.ink)
                prose(SpikeWeek.story, open: storyOpen)
                more($storyOpen)
            }
        }
    }

    private func prose(_ text: String, open: Bool) -> some View {
        let paras = text.components(separatedBy: "\n\n")
        return VStack(alignment: .leading, spacing: 10) {
            ForEach(Array((open ? paras : Array(paras.prefix(1))).enumerated()), id: \.offset) { _, p in
                Text(p).font(.body).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func more(_ b: Binding<Bool>) -> some View {
        Button { withAnimation(reduceMotion ? nil : .smooth) { b.wrappedValue.toggle() } } label: {
            Text(b.wrappedValue ? "Kevesebb" : "Tovább olvasom").font(.subheadline.weight(.semibold)).foregroundStyle(VKHue.alvas.text)
                .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
    }

    private var lessons: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 12) { lesson("Ami jól ment", SpikeWeek.wentWell, VK.better); lesson("Erre figyelj", SpikeWeek.watchOut, VK.terheles) }
            VStack(spacing: 12) { lesson("Ami jól ment", SpikeWeek.wentWell, VK.better); lesson("Erre figyelj", SpikeWeek.watchOut, VK.terheles) }
        }
    }

    private func lesson(_ label: String, _ text: String, _ hue: Color) -> some View {
        VKTintCard(hue: hue, strength: 0.2, padding: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text(label).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                Text(text).font(.subheadline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private func patternCard(_ p: SpikePattern) -> some View {
        if let v = patternVerdict[p.id] {
            answered(p.title, v) { patternVerdict[p.id] = nil }
        } else {
            VKCard(padding: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top, spacing: 12) {
                        SpikeBelief(hits: p.hits, misses: p.misses).frame(width: 40, height: 40)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(p.title).font(.headline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                            Text(p.mechanism).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Button { evidence = p } label: {
                        HStack(spacing: 6) { Text("Mire alapozom"); Image(systemName: "chevron.right").font(.caption.weight(.bold)) }
                            .font(.subheadline.weight(.semibold)).foregroundStyle(VKHue.alvas.text).frame(minHeight: 36)
                    }
                    .buttonStyle(.plain)
                    choiceRow([("Igaz", true), ("Figyeljük", false), ("Nem rólam szól", false)]) { label in
                        withAnimation(reduceMotion ? nil : .smooth) {
                            patternVerdict[p.id] = label == "Igaz" ? "Igaznak jelölted" : (label == "Figyeljük" ? "Figyeljük tovább" : "Nem rólad szól — nem hozom elő")
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func factCard(_ f: SpikeFact) -> some View {
        if let v = factVerdict[f.id] {
            answered(f.text, v) { factVerdict[f.id] = nil }
        } else {
            VKCard(padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(f.from).font(.caption.weight(.medium)).foregroundStyle(VK.ink3)
                    Text(f.text).font(.body.weight(.medium)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    choiceRow([("Igen", true), ("Nem", false), ("Pontosítom", false)]) { label in
                        if label == "Pontosítom" { refine = f; return }
                        withAnimation(reduceMotion ? nil : .smooth) { factVerdict[f.id] = label == "Igen" ? "Megjegyeztem" : "Elfelejtettem" }
                    }
                }
            }
        }
    }

    private func choiceRow(_ items: [(String, Bool)], _ tap: @escaping (String) -> Void) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { ForEach(items, id: \.0) { choice($0.0, primary: $0.1, tap) } }
            VStack(spacing: 8) { ForEach(items, id: \.0) { choice($0.0, primary: $0.1, tap) } }
        }
    }

    private func choice(_ label: String, primary: Bool, _ tap: @escaping (String) -> Void) -> some View {
        Button { tap(label) } label: {
            Text(label).font(.subheadline.weight(.semibold)).lineLimit(1).fixedSize()
                .foregroundStyle(primary ? VK.ground : VK.ink)
                .padding(.horizontal, 14).frame(maxWidth: .infinity, minHeight: 44)
                .background(Capsule().fill(primary ? VK.fg : VK.fg.opacity(0.08)))
                .overlay(Capsule().strokeBorder(primary ? .clear : VK.fg.opacity(0.16)))
        }
        .buttonStyle(.plain)
    }

    private func answered(_ title: String, _ verdict: String, undo: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark").font(.footnote.weight(.bold)).foregroundStyle(VK.better)
                .frame(width: 28, height: 28).background(Circle().fill(VK.better.opacity(0.16)))
            VStack(alignment: .leading, spacing: 2) {
                Text(verdict).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Text(title).font(.footnote).foregroundStyle(VK.ink3).lineLimit(1)
            }
            Spacer(minLength: 8)
            Button("Visszavonom", action: { withAnimation { undo() } }).font(.footnote.weight(.semibold)).foregroundStyle(VKHue.alvas.text)
        }
        .padding(14).background { VKGlass() }
    }

    private func keptCard(_ k: SpikeKept) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            TDPill(text: k.confirmed ? "Igaz" : "Figyeljük", color: k.confirmed ? VK.better : VK.terheles2,
                   icon: k.confirmed ? "checkmark" : "eye")
            Text(k.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { VKGlass() }
    }

    private var hetiTanulas: some View {
        VKCard(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                VKGlossCardHead(symbol: "chart.line.uptrend.xyaxis", art: "ikon-trend", hue: VK.regen, title: "Heti tanulás")
                Text("Az alapod 2 450 → 2 500 kcal-ra nőtt").font(.headline).foregroundStyle(VK.ink)
                HStack(spacing: 4) { ForEach(0..<7, id: \.self) { i in Circle().fill(i < 6 ? VK.better : VK.track).frame(width: 9, height: 9) } }
            }
        }
    }

    private var done: some View {
        VStack(spacing: 10) {
            VKButton("Kész a hetem", icon: "checkmark") { onClose() }
            Text("Amire most nem válaszoltál, jövő héten visszajön.").font(.footnote).foregroundStyle(VK.ink3)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 18)
    }

    private func evidenceSheet(_ p: SpikePattern) -> some View {
        VKSheetFrame(tone: .alvas, eyebrow: "Mire alapozom", title: p.title) {
            VStack(alignment: .leading, spacing: VK.gap) {
                VKCard(padding: 18) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("\(p.hits + p.misses) alkalomból \(p.hits)-szer volt igaz").font(.headline).foregroundStyle(VK.ink)
                        HStack(spacing: 4) {
                            ForEach(0..<(p.hits + p.misses), id: \.self) { i in
                                RoundedRectangle(cornerRadius: 4).fill(i < p.hits ? VK.better : VK.track).frame(height: 22)
                            }
                        }
                        Text(p.mechanism).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                HStack(spacing: 8) { ForEach(p.chips, id: \.self) { TDPill(text: $0, color: VK.alvas) } }
                Text("Ha rólad szól, jelöld igaznak: beépítem a reggeli üzenetbe. Ha nem, nem hozom elő többet.")
                    .font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func refineSheet(_ f: SpikeFact) -> some View {
        VKSheetFrame(tone: .alvas, eyebrow: "Pontosítom", title: "Hogyan igaz?") {
            VStack(alignment: .leading, spacing: VK.gap) {
                Text(f.text).font(.body).foregroundStyle(VK.ink)
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 16).fill(VK.fg.opacity(0.06)))
                VKButton("Mentem") { factVerdict[f.id] = "Pontosítva megjegyeztem"; refine = nil }
            }
        }
    }
}

/// A small ring: how often the pattern held.
private struct SpikeBelief: View {
    let hits: Int, misses: Int
    var body: some View {
        let share = Double(hits) / Double(max(1, hits + misses))
        ZStack {
            Circle().stroke(VK.track, lineWidth: 5)
            Circle().trim(from: 0, to: share).stroke(VK.alvas2, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
            Text("\(hits)/\(hits + misses)").font(.caption2.weight(.bold)).foregroundStyle(VK.ink)
        }
        .accessibilityLabel("\(hits + misses) alkalomból \(hits)-szer igaz")
    }
}
#endif
