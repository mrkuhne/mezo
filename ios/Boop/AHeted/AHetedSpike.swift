#if DEBUG
import SwiftUI
import BoopCore
import BoopDesign

// THROWAWAY SPIKE round 2 (`mezo-r36n9.320`, branch spike/boop-a-heted): „A heted" in the page rhythm (#219–#221) —
// full-width scenes, carousels with dots, 3D icons, a progress ring that fills with every answer, stamps, a weekly
// streak and a reward screen at the end. Invented data, no server.
// Launch: `-spikeAHeted card|page|naplo|reward`, `-hetedScroll <id>`, `-hetedAnswered N`.

@MainActor @Observable final class AHetedSpikeNav {
    static let shared = AHetedSpikeNav()
    var open = false
    var mode: String? { UserDefaults.standard.string(forKey: "spikeAHeted") }
}

// MARK: - Invented week

enum SpikeVerdict: String { case yes, watch, no, refined }

struct SpikeItem: Identifiable, Equatable {
    enum Kind { case pattern, fact, lifeEvent }
    let id: Int
    let kind: Kind
    let eyebrow: String
    let title: String
    let detail: String
    let icon: String
    let hue: Color
    var hits = 0
    var misses = 0
}

struct SpikeStat: Identifiable { let id: Int; let icon: String; let value: String; let label: String; let days: [Int]; let hue: Color }
struct SpikeKept: Identifiable { let id: Int; let title: String; let confirmed: Bool; let icon: String }

enum SpikeWeek {
    static let range = "dec. 1–7."
    static let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
    static let storyTitle = "A hét, ami szerdán fordult"
    static let story = "A hét lassan indult: kedden rövid éjszaka után kihagytad a sétát, és este fáradtnak írtad magad. Szerdán viszont minden összeállt — reggel edzés, ebédre rendes fehérje, és a check-inben is felfelé mozdult a hangulatod.\n\nCsütörtökön visszajött a fáradtság, de pénteken újra edzettél, és a hétvége kipihent volt: szombaton több mint nyolc órát aludtál.\n\nA hét mintája ismerős: ahol megvan az alvás, ott megvan az edzés is."
    static let month = "Novemberben a hét közepi edzések lettek a gerinc: négy hétből háromban megvolt a szerdai alkalom, és ezeken a heteken a csütörtöki energiád is jobb volt.\n\nA hónap második felében rövidebbek lettek az éjszakák, főleg hétköznap. A vasárnapi előkészítés két hétvégén is megmentette a hétfőt."
    static let wentWell = "Három edzés a héten, és mindhárom után jobb volt a másnapod."
    static let watchOut = "A csütörtöki rövid éjszaka után kétszer is elmaradt az ebéd."
    static let streak = 3

    static let stats: [SpikeStat] = [
        .init(id: 1, icon: "kaja-ikon-load", value: "3", label: "edzés a héten", days: [0, 2, 4], hue: VK.terheles),
        .init(id: 2, icon: "kaja-ikon-sleep", value: "7 ó 2 p", label: "átlagos alvás", days: [], hue: VK.alvas),
        .init(id: 3, icon: "kaja-ikon-react-good", value: "Szombat", label: "a legjobb napod", days: [5], hue: VK.better),
        .init(id: 4, icon: "kaja-ikon-react-bad", value: "Csütörtök", label: "a legnehezebb nap", days: [3], hue: VK.worse),
        .init(id: 5, icon: "kaja-ikon-checkin", value: "5 / 7", label: "napon jelentkeztél be", days: [0, 1, 2, 4, 5], hue: VK.regen),
    ]

    static let patterns: [SpikeItem] = [
        .init(id: 1, kind: .pattern, eyebrow: "ALVÁS · EDZÉS", title: "Edzésnapok után jobban alszol",
              detail: "Az edzéses napok éjszakáján átlagosan fél órával többet alszol, mint a pihenőnapokon.",
              icon: "kaja-ikon-sleep-time", hue: VK.alvas, hits: 6, misses: 2),
        .init(id: 2, kind: .pattern, eyebrow: "ÉTEL · ENERGIA", title: "A késői vacsora rontja a reggeli energiát",
              detail: "Ha 21 óra után eszel, másnap reggel alacsonyabbra jelölöd az energiád.",
              icon: "kaja-ikon-evening", hue: VK.terheles, hits: 4, misses: 1),
        .init(id: 3, kind: .pattern, eyebrow: "ÉTEL · HÉTFŐ", title: "Hétfőn ritkábban jut idő ebédre",
              detail: "Az utolsó hat hétfőből négyen hiányzik az ebéd a naplóból.",
              icon: "kaja-ikon-morning", hue: VK.regen, hits: 4, misses: 2),
    ]

    static let facts: [SpikeItem] = [
        .init(id: 11, kind: .fact, eyebrow: "A HETI VISSZATEKINTÉSBŐL", title: "Szerdán reggel edzel a legszívesebben.",
              detail: "", icon: "kaja-ikon-load", hue: VK.terheles),
        .init(id: 12, kind: .lifeEvent, eyebrow: "ÉLETESEMÉNY · NOVEMBER", title: "Novemberben új munkahelyen kezdtél.",
              detail: "Ha igaz, Boop ehhez méri a hétköznapjaid változását.", icon: "kaja-ikon-journal", hue: VK.alvas),
        .init(id: 13, kind: .fact, eyebrow: "EGY BESZÉLGETÉSBŐL", title: "A kávét délután 2 után kerülöd, mert rontja az alvásod.",
              detail: "", icon: "kaja-ikon-caffeine", hue: VK.terheles2),
        .init(id: 14, kind: .fact, eyebrow: "A HETI VISSZATEKINTÉSBŐL", title: "Hétvégén később kelsz, de ugyanannyit alszol.",
              detail: "", icon: "kaja-ikon-bed", hue: VK.alvas),
        .init(id: 15, kind: .fact, eyebrow: "EGY BESZÉLGETÉSBŐL", title: "A futás helyett most a kerékpárt szereted.",
              detail: "", icon: "kaja-ikon-cycling", hue: VK.regen),
    ]

    static let kept: [SpikeKept] = [
        .init(id: 1, title: "Rövid éjszaka után nehezebb az edzés", confirmed: true, icon: "kaja-ikon-recovery"),
        .init(id: 2, title: "A reggeli séta javítja a délutáni energiát", confirmed: true, icon: "kaja-ikon-steps"),
        .init(id: 3, title: "Stresszes napokon többet nassolsz", confirmed: false, icon: "kaja-ikon-react-neutral"),
        .init(id: 4, title: "Az esti képernyő későbbre tolja az elalvást", confirmed: true, icon: "kaja-ikon-sleep"),
    ]
    static var total: Int { patterns.count + facts.count }
}

// MARK: - Shared bits

private func icon3D(_ name: String, _ size: CGFloat) -> some View {
    Image(name).resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true)
}

/// The week's progress ring: answered / total, with the count in the middle.
struct SpikeProgressRing: View {
    let done: Int
    let total: Int
    var size: CGFloat = 92
    var body: some View {
        let share = Double(done) / Double(max(1, total))
        ZStack {
            Circle().stroke(VK.fg.opacity(0.12), lineWidth: size * 0.1)
            Circle().trim(from: 0, to: share)
                .stroke(AngularGradient(colors: [VK.alvas2, VK.regen2, VK.terheles2, VK.alvas2], center: .center),
                        style: StrokeStyle(lineWidth: size * 0.1, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: VK.regen2.opacity(0.5), radius: 8)
            VStack(spacing: 0) {
                Text("\(done)").font(.system(size: size * 0.34, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(VK.ink)
                    .contentTransition(.numericText())
                Text("/ \(total)").font(.system(size: size * 0.14, weight: .semibold)).foregroundStyle(VK.ink2)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(total) kérdésből \(done) megválaszolva")
    }
}

private struct SpikeStreakChip: View {
    let weeks: Int
    var body: some View {
        HStack(spacing: 6) {
            icon3D("kaja-ikon-target", 22)
            Text("\(weeks). hét sorban").font(.footnote.weight(.bold)).foregroundStyle(VK.ink)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Capsule().fill(.black.opacity(0.25)))
        .overlay(Capsule().strokeBorder(VK.terheles2.opacity(0.5)))
    }
}

/// A carousel whose position the page can drive (to step to the next card after an answer), dots under it.
private struct SpikeDeck<Item: Identifiable, Page: View>: View {
    let items: [Item]
    @Binding var current: Item.ID?
    var widthFraction: CGFloat = 0.88
    var height: CGFloat? = nil
    @ViewBuilder let page: (Item) -> Page
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        VStack(spacing: 12) {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(items) { item in
                        page(item).frame(height: height)
                            .containerRelativeFrame(.horizontal) { w, _ in (w - 32) * widthFraction }
                            .id(item.id)
                    }
                }
                .scrollTargetLayout().padding(.horizontal, 16)
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $current, anchor: .leading)
            .scrollIndicators(.hidden)
            .padding(.horizontal, -16)
            HStack(spacing: 6) {
                ForEach(items) { it in
                    Capsule().fill(it.id == current ? VK.ink : VK.ink3.opacity(0.6)).frame(width: it.id == current ? 18 : 6, height: 6)
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: current)
            .accessibilityHidden(true)
        }
        .onAppear { if current == nil { current = items.first?.id } }
    }
}

/// A scene's head: eyebrow, title, optional trailing.
private struct SpikeSceneHead: View {
    let eyebrow: String
    let title: String
    let color: Color
    var trailing: String? = nil
    var body: some View {
        HStack(alignment: .lastTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                VKEyebrow(eyebrow, color)
                Text(title).font(.title2.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 8)
            if let trailing { Text(trailing).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2) }
        }
    }
}

// MARK: - The Monday scene on Ma

struct AHetedSpikeCard: View {
    let onOpen: () -> Void
    @State private var glow = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    VKEyebrow("A heted", VK.alvas2)
                    Text(SpikeWeek.range).font(.caption.weight(.bold)).foregroundStyle(VK.ink)
                        .padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(.black.opacity(0.25)))
                    Spacer()
                }
                Text(SpikeWeek.storyTitle).font(.system(size: 30, weight: .bold)).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true).padding(.trailing, 70)
                HStack(spacing: 16) {
                    VKDialRing(value: 0, max: Double(SpikeWeek.total), word: nil, hue: .alvas, size: 72, endLabels: false, valueText: "0/\(SpikeWeek.total)", accessibilityName: "A heted")
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(SpikeWeek.total) gyors kérdés vár").font(.headline).foregroundStyle(VK.ink)
                        Text("3 minta · 5 dolog rólad · kb. 2 perc").font(.subheadline).foregroundStyle(VK.ink2)
                        SpikeStreakChip(weeks: SpikeWeek.streak)
                    }
                }
                HStack(spacing: 8) {
                    Text("Kezdjük").font(.headline)
                    Image(systemName: "arrow.right").font(.subheadline.weight(.bold))
                }
                .foregroundStyle(VK.ground).frame(maxWidth: .infinity, minHeight: 50).background(Capsule().fill(VK.fg))
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack(alignment: .topTrailing) {
                    LinearGradient(colors: [VK.alvas.opacity(0.6), VK.terheles.opacity(0.22), VK.ground.opacity(0.9)],
                                   startPoint: .topTrailing, endPoint: .bottomLeading)
                    icon3D("kaja-ikon-journal", 128).rotationEffect(.degrees(glow ? -4 : -10))
                        .shadow(color: VK.alvas.opacity(0.6), radius: 30).offset(x: 26, y: 18)
                }
                .background(VK.ground)
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Megnyitja a heted")
        .onAppear { if !reduceMotion { withAnimation(.easeInOut(duration: 2.4).repeatForever()) { glow = true } } }
    }
}

// MARK: - The Napló row

struct AHetedSpikeNaploRow: View {
    let onOpen: () -> Void
    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 14) {
                icon3D("kaja-ikon-journal", 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text("A heted · " + SpikeWeek.range).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    Text(SpikeWeek.storyTitle).font(.footnote).foregroundStyle(VK.ink2).lineLimit(1)
                }
                Spacer(minLength: 8)
                VKDialRing(value: 6, max: 9, word: nil, hue: .alvas, size: 44, endLabels: false, valueText: "6/9", accessibilityName: "A heted")
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
            }
            .padding(14).background { VKGlass() }.vkTint(VK.alvas, strength: 0.2)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - The page

struct AHetedSpikePage: View {
    let onClose: () -> Void
    @State private var verdicts: [Int: SpikeVerdict] = [:]
    @State private var patternPos: Int?
    @State private var factPos: Int?
    @State private var storyOpen = false
    @State private var monthOpen = false
    @State private var evidence: SpikeItem?
    @State private var reward = false
    @State private var tick = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var hetiDone = false
    @State private var jump: String?
    private var done: Int { verdicts.count + (hetiDone ? 1 : 0) }
    private var steps: Int { SpikeWeek.total + 1 }

    var body: some View {
        ZStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 30) {
                        hero.id("top")
                        VStack(spacing: 30) {
                            numbers.id("numbers")
                            monthScene.id("month")
                            storyScene.id("story")
                            lessons.id("lessons")
                            patterns.id("patterns")
                            facts.id("facts")
                            kept.id("kept")
                            hetiTanulas.id("heti")
                            finish.id("done")
                        }
                        .padding(.horizontal, 16)
                    }
                    .padding(.bottom, 130)
                }
                .scrollIndicators(.hidden)
                .onChange(of: jump) { _, j in
                    guard let j else { return }
                    withAnimation(reduceMotion ? nil : .smooth(duration: 0.6)) { proxy.scrollTo(j, anchor: .center) }
                    jump = nil
                }
                .task {
                    let d = UserDefaults.standard
                    if d.bool(forKey: "hetedHetiDone") { hetiDone = true }
                    if let n = d.string(forKey: "hetedAnswered").flatMap(Int.init) {
                        for (i, it) in (SpikeWeek.patterns + SpikeWeek.facts).prefix(n).enumerated() {
                            verdicts[it.id] = [.yes, .watch, .yes, .yes, .no, .yes, .refined, .yes][i % 8]
                        }
                    }
                    if let to = d.string(forKey: "hetedScroll") { try? await Task.sleep(for: .milliseconds(900)); proxy.scrollTo(to, anchor: .top) }
                    if d.string(forKey: "spikeAHeted") == "reward" { reward = true }
                    if d.string(forKey: "spikeAHeted") == "sheet" { try? await Task.sleep(for: .milliseconds(900)); evidence = SpikeWeek.patterns[0] }
                }
            }
            .background(VK.ground.ignoresSafeArea())
            if !reward {
                SpikeDock(done: done, total: steps, locked: !hetiDone, onLocked: { jump = "heti" }) {
                    withAnimation(reduceMotion ? .easeInOut : .spring(duration: 0.6, bounce: 0.3)) { reward = true }
                }
                .frame(maxHeight: .infinity, alignment: .bottom)
                .zIndex(1)
            }
            if reward {
                SpikeRewardScreen(verdicts: verdicts, onClose: onClose)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 1.05)))
                    .zIndex(2)
            }
        }
        .sensoryFeedback(.success, trigger: tick)
        .sheet(item: $evidence) { p in evidenceSheet(p).presentationDetents([.medium, .large]) }
    }

    // MARK: hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                KVBackButton(onClose: onClose)
                Spacer()
                pager("chevron.left", "Előző hét")
                Text(SpikeWeek.range).font(.headline).foregroundStyle(VK.ink)
                pager("chevron.right", "Következő hét").opacity(0.3)
            }
            VKEyebrow("A heted", VK.alvas2)
            Text(SpikeWeek.storyTitle).font(.system(size: 34, weight: .bold)).foregroundStyle(VK.ink)
                .fixedSize(horizontal: false, vertical: true).padding(.trailing, 96)
            VStack(alignment: .leading, spacing: 8) {
                Text("\(SpikeWeek.total) gyors kérdés vár · kb. 2 perc").font(.headline).foregroundStyle(VK.ink)
                Text("Minden válaszoddal pontosabb leszek.").font(.subheadline).foregroundStyle(VK.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                SpikeStreakChip(weeks: SpikeWeek.streak)
            }
        }
        .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 28)
        .background {
            ZStack(alignment: .topTrailing) {
                VKHeroPanel(tone: .alvas)
                icon3D("kaja-ikon-journal", 150).rotationEffect(.degrees(-10)).opacity(0.9)
                    .shadow(color: VK.alvas.opacity(0.6), radius: 30).offset(x: 40, y: 64)
            }
        }
    }

    private func pager(_ icon: String, _ label: String) -> some View {
        Image(systemName: icon).font(.body.weight(.semibold)).foregroundStyle(VK.ink)
            .frame(width: 44, height: 44).background(Circle().fill(.black.opacity(0.22))).accessibilityLabel(label)
    }

    // MARK: numbers (replaces the old shape graph)

    private var numbers: some View {
        VStack(alignment: .leading, spacing: 14) {
            SpikeSceneHead(eyebrow: "Számokban", title: "A heted röviden", color: VK.regen2)
            VKSceneCarousel(items: SpikeWeek.stats, widthFraction: 0.5, height: 190) { s in
                VStack(alignment: .leading, spacing: 10) {
                    icon3D(s.icon, 52)
                    Text(s.value).font(.system(size: 26, weight: .bold, design: .rounded)).foregroundStyle(VK.ink)
                        .minimumScaleFactor(0.7).lineLimit(1)
                    Text(s.label).font(.subheadline).foregroundStyle(VK.ink2).lineLimit(2)
                    Spacer(minLength: 0)
                    if !s.days.isEmpty {
                        HStack(spacing: 3) {
                            ForEach(0..<7, id: \.self) { i in
                                Text(SpikeWeek.letters[i]).font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(s.days.contains(i) ? VK.ground : VK.ink3)
                                    .frame(maxWidth: .infinity, minHeight: 18)
                                    .background(RoundedRectangle(cornerRadius: 5).fill(s.days.contains(i) ? s.hue : VK.fg.opacity(0.06)))
                            }
                        }
                    }
                }
                .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(LinearGradient(colors: [s.hue.opacity(0.32), VK.ground.opacity(0.6)], startPoint: .topLeading, endPoint: .bottomTrailing))
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: prose scenes

    private var monthScene: some View {
        proseScene(eyebrow: "A hónapod · november", title: "Egy hónap egy pillantásra", text: SpikeWeek.month,
                   icon: "kaja-ikon-trend", hue: VK.alvas, open: $monthOpen)
    }

    private var storyScene: some View {
        proseScene(eyebrow: "A hét története", title: SpikeWeek.storyTitle, text: SpikeWeek.story,
                   icon: "kaja-ikon-journal", hue: VK.terheles, open: $storyOpen)
    }

    private func proseScene(eyebrow: String, title: String, text: String, icon: String, hue: Color, open: Binding<Bool>) -> some View {
        let paras = text.components(separatedBy: "\n\n")
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    VKEyebrow(eyebrow, hue)
                    Text(title).font(.title2.weight(.bold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                icon3D(icon, 54)
            }
            ForEach(Array((open.wrappedValue ? paras : [paras[0]]).enumerated()), id: \.offset) { _, p in
                Text(p).font(.body).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
            if paras.count > 1 {
                Button { withAnimation(reduceMotion ? nil : .smooth) { open.wrappedValue.toggle() } } label: {
                    HStack(spacing: 6) {
                        Text(open.wrappedValue ? "Kevesebb" : "Tovább olvasom")
                        Image(systemName: open.wrappedValue ? "chevron.up" : "chevron.down").font(.caption.weight(.bold))
                    }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    .padding(.horizontal, 14).frame(minHeight: 40).background(Capsule().fill(VK.fg.opacity(0.08)))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 22).padding(.horizontal, 20)
        .background { VKSceneBand(hue, VK.alvas).padding(.horizontal, -16) }
    }

    private var lessons: some View {
        VStack(alignment: .leading, spacing: 14) {
            SpikeSceneHead(eyebrow: "Tanulságok", title: "Mi ment jól, mire figyelj", color: VK.better)
            VKSceneCarousel(items: [SpikeStat(id: 1, icon: "kaja-ikon-react-good", value: "Ami jól ment", label: SpikeWeek.wentWell, days: [], hue: VK.better),
                                    SpikeStat(id: 2, icon: "kaja-ikon-question", value: "Erre figyelj", label: SpikeWeek.watchOut, days: [], hue: VK.terheles)],
                            widthFraction: 0.82, height: 170) { s in
                HStack(alignment: .top, spacing: 14) {
                    icon3D(s.icon, 56)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(s.value).font(.headline).foregroundStyle(VK.ink)
                        Text(s.label).font(.body).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(18).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(LinearGradient(colors: [s.hue.opacity(0.3), VK.ground.opacity(0.6)], startPoint: .topLeading, endPoint: .bottomTrailing))
                }
            }
        }
    }

    // MARK: decks

    private var patterns: some View {
        VStack(alignment: .leading, spacing: 14) {
            SpikeSceneHead(eyebrow: "Új minták", title: "Igaz ez rád?", color: VK.alvas2,
                           trailing: "\(SpikeWeek.patterns.filter { verdicts[$0.id] != nil }.count) / \(SpikeWeek.patterns.count)")
            SpikeDeck(items: SpikeWeek.patterns, current: $patternPos, height: 330) { p in
                itemCard(p, choices: [("Igaz", .yes), ("Figyeljük", .watch), ("Nem rólam szól", .no)]) { next(after: p, in: SpikeWeek.patterns, pos: $patternPos) }
            }
        }
    }

    private var facts: some View {
        VStack(alignment: .leading, spacing: 14) {
            SpikeSceneHead(eyebrow: "Ezt tanultam rólad", title: "Jól tudom?", color: VK.regen2,
                           trailing: "\(SpikeWeek.facts.filter { verdicts[$0.id] != nil }.count) / \(SpikeWeek.facts.count)")
            SpikeDeck(items: SpikeWeek.facts, current: $factPos, height: 224) { f in
                itemCard(f, choices: [("Igen", .yes), ("Nem", .no), ("Pontosítom", .refined)]) { next(after: f, in: SpikeWeek.facts, pos: $factPos) }
            }
        }
    }

    private func next(after item: SpikeItem, in list: [SpikeItem], pos: Binding<Int?>) {
        guard let i = list.firstIndex(of: item) else { return }
        let rest = list[(i + 1)...].first { verdicts[$0.id] == nil } ?? list.first { verdicts[$0.id] == nil }
        guard let n = rest else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(650))
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.45)) { pos.wrappedValue = n.id }
        }
    }

    private func itemCard(_ it: SpikeItem, choices: [(String, SpikeVerdict)], advance: @escaping () -> Void) -> some View {
        let v = verdicts[it.id]
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VKEyebrow(it.eyebrow, it.hue)
                Spacer(minLength: 8)
                if it.kind == .pattern { SpikeBelief(hits: it.hits, misses: it.misses, hue: it.hue).frame(width: 46, height: 46) }
            }
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(it.title).font(.title3.weight(.bold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    if !it.detail.isEmpty {
                        Text(it.detail).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                icon3D(it.icon, 58)
            }
            if it.kind == .pattern {
                Button { evidence = it } label: {
                    HStack(spacing: 6) { Text("Mire alapozom"); Image(systemName: "chevron.right").font(.caption.weight(.bold)) }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2).frame(minHeight: 36)
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
            if let v {
                SpikeStamp(verdict: v, kind: it.kind) { withAnimation(.smooth) { _ = verdicts.removeValue(forKey: it.id) } }
                    .transition(reduceMotion ? .opacity : .scale(scale: 1.6).combined(with: .opacity))
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { ForEach(choices, id: \.0) { c in choice(c.0, primary: c.1 == .yes) { answer(it, c.1, advance) } } }
                    VStack(spacing: 8) { ForEach(choices, id: \.0) { c in choice(c.0, primary: c.1 == .yes) { answer(it, c.1, advance) } } }
                }
            }
        }
        .padding(18).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(LinearGradient(colors: [it.hue.opacity(v == nil ? 0.32 : 0.14), VK.ground.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(it.hue.opacity(v == nil ? 0.25 : 0.08)))
        }
        .overlay { if v == .yes || v == .refined { SpikeSparkle(hue: it.hue).allowsHitTesting(false) } }
        .opacity(v == nil ? 1 : 0.92)
    }

    private func answer(_ it: SpikeItem, _ v: SpikeVerdict, _ advance: () -> Void) {
        withAnimation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.4)) { verdicts[it.id] = v }
        tick += 1
        advance()
    }

    private func choice(_ label: String, primary: Bool, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(label).font(.subheadline.weight(.semibold)).lineLimit(1).fixedSize()
                .foregroundStyle(primary ? VK.ground : VK.ink)
                .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 46)
                .background(Capsule().fill(primary ? VK.fg : .black.opacity(0.25)))
                .overlay(Capsule().strokeBorder(primary ? .clear : VK.fg.opacity(0.18)))
        }
        .buttonStyle(.plain)
    }

    // MARK: kept shelf + heti tanulás + finish

    private var kept: some View {
        VStack(alignment: .leading, spacing: 14) {
            SpikeSceneHead(eyebrow: "Megtartott minták", title: "Ezekre építek", color: VK.terheles2, trailing: "\(SpikeWeek.kept.count)")
            VKSceneCarousel(items: SpikeWeek.kept, widthFraction: 0.56, height: 168) { k in
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        icon3D(k.icon, 44)
                        Spacer()
                        TDPill(text: k.confirmed ? "Igaz" : "Figyeljük", color: k.confirmed ? VK.better : VK.terheles2,
                               icon: k.confirmed ? "checkmark" : "eye")
                    }
                    Text(k.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background { VKGlass() }
            }
        }
    }

    private var hetiTanulas: some View {
        let marks: [Int?] = [1, 1, 0, 1, 1, nil, nil]   // 1 teljes, 0 hiányos, nil még nincs jelölve
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    VKEyebrow("Heti tanulás", VK.regen2)
                    Text(hetiDone ? "Átnézted" : "A zárás előtt nézd át").font(.caption.weight(.bold))
                        .foregroundStyle(hetiDone ? VK.ground : VK.ink)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Capsule().fill(hetiDone ? VK.better : VK.terheles.opacity(0.35)))
                }
                Spacer(minLength: 8)
                icon3D("kaja-ikon-target", 76).rotationEffect(.degrees(-8))
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("+50").font(.system(size: 52, weight: .bold, design: .rounded)).foregroundStyle(VK.ink)
                Text("kcal a napi alapodhoz").font(.title3.weight(.medium)).foregroundStyle(VK.ink2)
            }
            HStack(spacing: 10) {
                Text("2 450").strikethrough().foregroundStyle(VK.ink3)
                Image(systemName: "arrow.right").foregroundStyle(VK.regen2)
                Text("2 500 kcal").foregroundStyle(VK.ink)
            }
            .font(.headline.monospacedDigit())
            Text("A teljesnek jelölt napok evéséből és a súlytrendedből számolom, mennyit égetsz valójában. Minél pontosabbak a jelöléseid, annál jobb a becslés.")
                .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { i in
                    let m = hetiDone ? (marks[i] ?? 1) : marks[i]
                    VStack(spacing: 5) {
                        Image(systemName: m == 1 ? "checkmark" : (m == 0 ? "minus" : "questionmark"))
                            .font(.caption.weight(.heavy)).foregroundStyle(m == nil ? VK.ink : VK.ground)
                            .frame(maxWidth: .infinity, minHeight: 34)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(m == 1 ? VK.better : (m == 0 ? VK.terheles2 : VK.fg.opacity(0.1))))
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(m == nil ? VK.terheles2.opacity(0.7) : .clear, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                        Text(SpikeWeek.letters[i]).font(.caption2.weight(.semibold)).foregroundStyle(VK.ink3)
                    }
                }
            }
            HStack(spacing: 14) {
                legend(VK.better, "teljes"); legend(VK.terheles2, "hiányos"); legend(VK.fg.opacity(0.25), "még nincs jelölve")
            }
            .font(.caption).foregroundStyle(VK.ink2)
            Button { withAnimation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.35)) { hetiDone = true }; tick += 1 } label: {
                HStack(spacing: 8) {
                    Text(hetiDone ? "Újra megnyitom" : "2 napot még jelölj meg").font(.headline)
                    Image(systemName: "arrow.right").font(.subheadline.weight(.bold))
                }
                .foregroundStyle(hetiDone ? VK.ink : VK.ground).frame(maxWidth: .infinity, minHeight: 50)
                .background(Capsule().fill(hetiDone ? AnyShapeStyle(VK.fg.opacity(0.1)) : AnyShapeStyle(VK.fg)))
            }
            .buttonStyle(.plain)
        }
        .padding(20)
        .background {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(LinearGradient(colors: [VK.regen.opacity(0.4), VK.alvas.opacity(0.18), VK.ground.opacity(0.8)], startPoint: .topTrailing, endPoint: .bottomLeading))
                .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(hetiDone ? VK.better.opacity(0.6) : VK.terheles2.opacity(0.5), lineWidth: 1.5))
        }
        .overlay { if hetiDone { SpikeSparkle(hue: VK.regen2).allowsHitTesting(false) } }
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) { RoundedRectangle(cornerRadius: 3).fill(c).frame(width: 10, height: 10); Text(t) }
    }

    private var finish: some View {
        Text("Amire most nem válaszoltál, jövő héten visszajön.").font(.footnote).foregroundStyle(VK.ink3)
            .frame(maxWidth: .infinity).padding(.top, 10)
    }

    private func evidenceSheet(_ p: SpikeItem) -> some View {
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
                        Text(p.detail).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Text("Ha rólad szól, jelöld igaznak: beépítem a reggeli üzenetbe. Ha nem, nem hozom elő többet.")
                    .font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// The verdict as a stamp on the card, with an undo.
private struct SpikeStamp: View {
    let verdict: SpikeVerdict
    let kind: SpikeItem.Kind
    let undo: () -> Void
    var body: some View {
        let (text, color, icon): (String, Color, String) = switch verdict {
        case .yes: (kind == .pattern ? "Igaz — beépítem" : "Megjegyeztem", VK.better, "checkmark")
        case .watch: ("Figyeljük tovább", VK.terheles2, "eye")
        case .no: (kind == .pattern ? "Nem rólad szól" : "Elfelejtettem", VK.worse, "xmark")
        case .refined: ("Pontosítva megjegyeztem", VK.better, "pencil")
        }
        HStack(spacing: 10) {
            Image(systemName: icon).font(.subheadline.weight(.heavy)).foregroundStyle(VK.ground)
                .frame(width: 30, height: 30).background(Circle().fill(color))
            Text(text).font(.headline).foregroundStyle(VK.ink)
            Spacer(minLength: 8)
            Button("Visszavonom", action: undo).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2).frame(minHeight: 44)
        }
        .padding(.horizontal, 12).frame(minHeight: 50)
        .background(Capsule().fill(color.opacity(0.18)))
        .overlay(Capsule().strokeBorder(color.opacity(0.6), lineWidth: 1.5))
    }
}

/// A short burst of sparks when a card is answered „yes".
private struct SpikeSparkle: View {
    let hue: Color
    @State private var go = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        if !reduceMotion {
            ZStack {
                ForEach(0..<14, id: \.self) { i in
                    let a = Double(i) / 14 * 2 * .pi
                    Circle().fill(i.isMultiple(of: 3) ? VK.terheles2 : (i.isMultiple(of: 2) ? hue : VK.regen2))
                        .frame(width: i.isMultiple(of: 2) ? 7 : 5)
                        .offset(x: go ? cos(a) * 120 : 0, y: go ? sin(a) * 90 : 0)
                        .opacity(go ? 0 : 1)
                }
            }
            .onAppear { withAnimation(.easeOut(duration: 0.9)) { go = true } }
        }
    }
}

/// A small ring: how often the pattern held.
private struct SpikeBelief: View {
    let hits: Int, misses: Int
    let hue: Color
    var body: some View {
        let share = Double(hits) / Double(max(1, hits + misses))
        ZStack {
            Circle().stroke(VK.fg.opacity(0.12), lineWidth: 5)
            Circle().trim(from: 0, to: share).stroke(hue, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
            Text("\(hits)/\(hits + misses)").font(.caption2.weight(.bold)).foregroundStyle(VK.ink)
        }
        .accessibilityLabel("\(hits + misses) alkalomból \(hits)-szer igaz")
    }
}

// MARK: - The floating dock

/// Pinned at the bottom of the page the whole way down: a segmented strip that fills one step per answer (like a
/// step counter), the count with a „+1" that floats up, and „Kész" — lit up once everything is answered.
private struct SpikeDock: View {
    let done: Int
    let total: Int
    var locked = false
    var onLocked: () -> Void = {}
    let onDone: () -> Void
    @State private var bump = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var all: Bool { done == total }

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text("A heted").font(.subheadline).foregroundStyle(VK.ink2)
                    Spacer(minLength: 6)
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text("\(done)").font(.headline.weight(.bold)).monospacedDigit().foregroundStyle(VK.ink)
                            .contentTransition(.numericText(value: Double(done)))
                        Text("/ \(total)").font(.headline).foregroundStyle(VK.ink3)
                    }
                    .overlay(alignment: .topLeading) { SpikePlusOne(trigger: bump).offset(x: -4, y: -8) }
                }
                SpikeGlowTicks(fraction: Double(done) / Double(max(1, total)), count: 30).frame(height: 26)
            }
            Button(action: locked ? onLocked : onDone) {
                HStack(spacing: 6) {
                    Image(systemName: locked ? "lock.fill" : "checkmark").font(.subheadline.weight(.bold))
                    Text(locked ? "Heti tanulás" : (all ? "Kész a hetem" : "Kész")).font(.subheadline.weight(.bold))
                }
                .foregroundStyle(all ? VK.ground : VK.ink)
                .padding(.horizontal, 16).frame(minHeight: 48)
                .background(Capsule().fill(all ? AnyShapeStyle(LinearGradient(colors: [VK.regen2, VK.alvas2], startPoint: .leading, endPoint: .trailing))
                                               : AnyShapeStyle(VK.fg.opacity(0.1))))
                .shadow(color: all ? VK.regen2.opacity(0.5) : .clear, radius: 12)
                .fixedSize()
            }
            .buttonStyle(.plain)
            .accessibilityHint(locked ? "A hét zárása előtt nézd át a heti tanulást. Odagörget." : "Lezárja a hetet. Amire nem válaszoltál, jövő héten visszajön.")
        }
        .padding(.leading, 18).padding(.trailing, 10).padding(.vertical, 12)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous).fill(.ultraThinMaterial)
                .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(VK.fg.opacity(0.12)))
        }
        .shadow(color: .black.opacity(0.3), radius: 20, y: 8)
        .padding(.horizontal, 16).padding(.bottom, 8)
        .animation(reduceMotion ? nil : .smooth, value: all)
        .onChange(of: done) { old, new in if new > old { bump += 1 } }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(total) kérdésből \(done) megválaszolva")
    }
}

/// The Ma page's step bar (`VKTickBar`) for the week: lit ticks in the page hue, and the glow grows towards the end —
/// faint at the start, full and breathing once everything is done.
private struct SpikeGlowTicks: View {
    let fraction: Double
    let count: Int
    @State private var breathe = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        let on = vkTicksOn(count: count, fraction: fraction)
        let full = fraction >= 1
        HStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { i in
                let lit = i < on
                let t = Double(i) / Double(max(1, count - 1))
                Capsule().fill(lit ? Color(hue: 0.72 - t * 0.28, saturation: 0.55, brightness: 1) : VK.track)
                    .frame(width: 2.6)
                    .frame(maxWidth: .infinity)
                    .shadow(color: lit ? Color(hue: 0.72 - t * 0.28, saturation: 0.6, brightness: 1).opacity(0.35 + fraction * 0.65) : .clear,
                            radius: lit ? 1.5 + fraction * (full && breathe ? 9 : 6) : 0)
            }
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.3), value: on)
        .onAppear { if !reduceMotion { withAnimation(.easeInOut(duration: 1.4).repeatForever()) { breathe = true } } }
        .accessibilityHidden(true)
    }
}

/// „+1" floating up and fading after each answer.
private struct SpikePlusOne: View {
    let trigger: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        Text("+1").font(.caption.weight(.heavy)).foregroundStyle(VK.regen2)
            .offset(y: shown ? -22 : 0).opacity(shown ? 0 : (trigger == 0 ? 0 : 1))
            .onChange(of: trigger) {
                guard !reduceMotion else { return }
                shown = false
                withAnimation(.easeOut(duration: 0.8)) { shown = true }
            }
            .accessibilityHidden(true)
    }
}

// MARK: - The reward screen

struct SpikeRewardScreen: View {
    let verdicts: [Int: SpikeVerdict]
    let onClose: () -> Void
    @State private var show = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var all: [SpikeItem] { SpikeWeek.patterns + SpikeWeek.facts }
    private func count(_ kind: SpikeItem.Kind?, _ v: SpikeVerdict...) -> Int {
        all.filter { (kind == nil || $0.kind == kind) && verdicts[$0.id].map(v.contains) == true }.count
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [VK.alvas.opacity(0.75), VK.ground, VK.ground], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
                .background(VK.ground.ignoresSafeArea())
            SpikeConfetti().ignoresSafeArea().allowsHitTesting(false)
            ScrollView {
                VStack(spacing: 22) {
                    VStack(spacing: 8) {
                        Text("Megvan a heted!").font(.system(size: 34, weight: .bold)).foregroundStyle(VK.ink)
                        Text("Köszönöm, ezzel sokat tanultam rólad.").font(.body).foregroundStyle(VK.ink2)
                        SpikeStreakChip(weeks: SpikeWeek.streak + 1).padding(.top, 4)
                    }
                    .padding(.top, 56)
                    .opacity(show ? 1 : 0).offset(y: show ? 0 : 16)

                    // the Ma page's three dials, one per part of the week (#coherent with Terhelés · Regeneráció · Alvás)
                    HStack(alignment: .top, spacing: 8) {
                        dial(count(.pattern, .yes, .watch, .no), SpikeWeek.patterns.count, .alvas, "Minták",
                             "\(count(.pattern, .yes)) igaz · \(count(.pattern, .watch)) figyeljük", 0)
                        dial(count(nil, .yes, .no, .refined) - count(.pattern, .yes, .no), SpikeWeek.facts.count, .regeneracio, "Rólad",
                             "\(count(nil, .yes, .refined) - count(.pattern, .yes)) megjegyezve", 1)
                        dial(1, 1, .terheles, "Heti tanulás", "átnézve", 2)
                    }
                    .padding(.top, 6)

                    let kept = all.filter { verdicts[$0.id] == .yes || verdicts[$0.id] == .refined }
                    if !kept.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            VKEyebrow("Mostantól erre építek", VK.regen2)
                            ForEach(kept) { it in
                                HStack(spacing: 10) {
                                    icon3D(it.icon, 30)
                                    Text(it.title).font(.subheadline.weight(.medium)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                }
                            }
                        }
                        .padding(18).frame(maxWidth: .infinity, alignment: .leading).background { VKGlass() }
                        .opacity(show ? 1 : 0)
                    }
                    let open = SpikeWeek.total - verdicts.count
                    if open > 0 {
                        Text("\(open) kérdés jövő héten visszajön.").font(.footnote).foregroundStyle(VK.ink3)
                    }
                    VKButton("Bezárom", action: onClose).padding(.top, 6)
                }
                .padding(.horizontal, 20).padding(.bottom, 40)
            }
        }
        .sensoryFeedback(.success, trigger: show)
        .onAppear { withAnimation(reduceMotion ? .easeIn(duration: 0.2) : .spring(duration: 0.7).delay(0.15)) { show = true } }
    }

    private func dial(_ n: Int, _ of: Int, _ hue: VKHue, _ label: String, _ sub: String, _ i: Int) -> some View {
        VStack(spacing: 8) {
            VKDialRing(value: show ? Double(n) : 0, max: Double(max(of, 1)), word: nil, hue: hue, size: 100,
                       endLabels: false, valueText: "\(n)/\(of)", accessibilityName: label)
                .animation(reduceMotion ? nil : .spring(duration: 1.0, bounce: 0.25).delay(0.3 + Double(i) * 0.15), value: show)
            Text(label).font(.headline).foregroundStyle(VK.ink)
            Text(sub).font(.caption).foregroundStyle(VK.ink2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func tile(_ icon: String, _ n: String, _ label: String, _ hue: Color, _ i: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            icon3D(icon, 40)
            Text(n).font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(VK.ink)
            Text(label).font(.footnote).foregroundStyle(VK.ink2)
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(LinearGradient(colors: [hue.opacity(0.3), VK.ground.opacity(0.5)], startPoint: .topLeading, endPoint: .bottomTrailing)))
        .scaleEffect(show ? 1 : 0.8).opacity(show ? 1 : 0)
        .animation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.4).delay(0.4 + Double(i) * 0.08), value: show)
        .accessibilityElement(children: .combine)
    }
}

/// Falling confetti for the reward screen (static dots under Reduce Motion).
private struct SpikeConfetti: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let colors: [Color] = [VK.alvas2, VK.regen2, VK.terheles2, VK.protein, VK.fat]
    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { tl in
            Canvas { ctx, size in
                let t = reduceMotion ? 0 : tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1000)
                for i in 0..<60 {
                    let seed = Double(i) * 12.9898
                    let x = (sin(seed) * 0.5 + 0.5) * size.width + sin(t * 1.3 + seed) * 18
                    let speed = 40 + (cos(seed) * 0.5 + 0.5) * 70
                    let y = (t * speed + (sin(seed * 3) * 0.5 + 0.5) * size.height).truncatingRemainder(dividingBy: size.height + 40) - 20
                    let w = 6 + (sin(seed * 7) * 0.5 + 0.5) * 6
                    var r = Path(roundedRect: CGRect(x: -w / 2, y: -3, width: w, height: 6), cornerRadius: 2)
                    r = r.applying(CGAffineTransform(rotationAngle: t * 2 + seed)).applying(CGAffineTransform(translationX: x, y: y))
                    ctx.fill(r, with: .color(colors[i % colors.count].opacity(0.85)))
                }
            }
        }
    }
}
#endif
