import SwiftUI
import BoopCore
import BoopDesign

/// „A mai napod” — Kaja, Mozgás, Egészség as three swipeable cards with dots under them, on the ground (#221).
struct MaNapCarousel: View {
    enum Slide: String, Identifiable, CaseIterable { case kaja, sport, health; var id: String { rawValue } }

    let brief: Brief
    let kajaPoints: Int?
    let today: Bool
    let vitals: VitalsStore?
    let onKaja: () -> Void
    let onSport: () -> Void
    let onHealth: () -> Void

    private var slides: [Slide] { today ? Slide.allCases : [.kaja, .sport] }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VKSectionTitle("A mai napod")
            VKSceneCarousel(items: slides, height: 300) { card($0) }
        }
    }

    @ViewBuilder private func card(_ s: Slide) -> some View {
        Group {
            switch s {
            case .kaja: MaKajaSlide(brief: brief, points: kajaPoints, onOpen: onKaja).vkZoomSource(ShellPage.room(RoomEntry(.fuel)))
            case .sport: MaSportSlide(brief: brief, today: today, onOpen: onSport)
            case .health: MaHealthSlide(vitals: vitals, onOpen: onHealth)
            }
        }
    }
}

// MARK: - The three slides: each its own colour and its own shape, so the row is not three of the same box

/// The common frame: a rounded tile filled with its colour world, content at the bottom, art free to bleed off the edge.
private struct MaSlideShell<Art: View, Content: View>: View {
    let hue: Color
    let hue2: Color
    @ViewBuilder let art: () -> Art
    @ViewBuilder let content: () -> Content

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [hue.opacity(0.55), hue2.opacity(0.22), VK.ground.opacity(0.9)],
                           startPoint: .topTrailing, endPoint: .bottomLeading)
            art()
            content()
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(VK.ground)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(VK.fg.opacity(0.10)))
    }
}

/// Kaja: a photo of food on top (a photo of the thing, the B3/b rule), the day's kcal big under it, the macro bars.
private struct MaKajaSlide: View {
    let brief: Brief
    let points: Int?
    let onOpen: () -> Void

    var body: some View {
        let d = brief.day
        Button(action: onOpen) {
            MaSlideShell(hue: VKHue.kaja.strong, hue2: VK.protein) {
                Image("kaja-meal-main").resizable().scaledToFit()
                    .frame(width: 180, height: 180)
                    .rotationEffect(.degrees(10))
                    .shadow(color: VKHue.kaja.strong.opacity(0.5), radius: 30)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .offset(x: 34, y: -26)
                    .accessibilityHidden(true)
                    .overlay(alignment: .topLeading) {
                        HStack(spacing: 8) {
                            slideLabel("KAJA")
                            if let points { slidePill("\(points) pont") }
                        }
                        .padding(16)
                    }
            } content: {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(maThousands(d.kcalSoFar)).font(.system(size: 46, weight: .semibold, design: .rounded))
                            .monospacedDigit().foregroundStyle(VK.ink)
                        Text("/ \(maThousands(d.kcalTarget)) kcal").font(.title3.weight(.medium)).foregroundStyle(VK.ink2)
                    }
                    HStack(spacing: 12) {
                        let f = maMacroFractions(d)
                        bar(.protein, d.proteinG, f.protein)
                        bar(.carbs, d.carbsG, f.carbs)
                        bar(.fat, d.fatG, f.fat)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kaja: \(d.kcalSoFar) a \(d.kcalTarget) kilokalóriából. Fehérje \(d.proteinG) gramm, szénhidrát \(d.carbsG) gramm, zsír \(d.fatG) gramm\(points.map { ". \($0) pont" } ?? "")")
        .accessibilityHint("Megnyitja a Kaja oldalt")
        .accessibilityAddTraits(.isButton)
    }

    private func bar(_ m: VKMacro, _ g: Int, _ f: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            VKMacroChip(macro: m, amount: Double(g), iconSize: 18, font: .subheadline.weight(.semibold).monospacedDigit(), capsule: false)
            MaMacroBar(fraction: f, hue: m.hue)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Sport: a big drawn dumbbell (or the running figure for a sport) bleeding off the top corner, today's workout — or,
/// with no gym session, the first sport — big, „Indítás" at hand on today's view, „Kész" when done.
private struct MaSportSlide: View {
    let brief: Brief
    let today: Bool
    let onOpen: () -> Void

    private var item: MaSportItem? { MaSportItem(brief.day) }

    var body: some View {
        let d = brief.day
        let it = item
        Button(action: onOpen) {
            MaSlideShell(hue: VK.terheles, hue2: VK.terheles2) {
                Image(it?.gym == true ? "kaja-edzes-dumbbell" : "kaja-ikon-steps").resizable().scaledToFit()
                    .frame(width: 190, height: 190)
                    .rotationEffect(.degrees(-14))
                    .shadow(color: VK.terheles.opacity(0.5), radius: 30)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .offset(x: 40, y: -30)
                    .accessibilityHidden(true)
                    .overlay(alignment: .topLeading) {
                        HStack(spacing: 8) {
                            slideLabel("SPORT")
                            if let t = it?.time { slidePill(t) }
                        }
                        .padding(16)
                    }
            } content: {
                VStack(alignment: .leading, spacing: 10) {
                    Text(it?.title ?? "Ma pihenőnap").font(.system(.title, design: .serif).weight(.semibold))
                        .foregroundStyle(VK.ink).lineLimit(2).minimumScaleFactor(0.8)
                    if let it, !it.detail.isEmpty {
                        Text(it.detail).font(.subheadline).foregroundStyle(VK.ink2)
                    }
                    HStack(spacing: 12) {
                        if let it, it.done {
                            Label("Kész", systemImage: "checkmark").font(.subheadline.weight(.semibold)).foregroundStyle(VK.better)
                        } else if it != nil, today {
                            Text("Indítás").font(.headline).foregroundStyle(VK.onHue)
                                .padding(.horizontal, 20).frame(minHeight: 44).background(.white, in: .capsule)
                        }
                        if let steps = d.steps {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(maThousands(steps)) lépés").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink)
                                VKTickBar(fraction: Double(steps) / Double(max(d.stepsGoal, 1)), hue: VK.terheles, count: 22)
                                    .frame(height: 18)
                            }
                        }
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility)
        .accessibilityHint("Megnyitja az Edzés fület")
        .accessibilityAddTraits(.isButton)
    }

    private var accessibility: String {
        let d = brief.day
        var parts = ["Sport"]
        if let it = item { parts.append("\(it.title)\(it.time.map { ", \($0)" } ?? "")\(it.detail.isEmpty ? "" : ", \(it.detail)")\(it.done ? ", kész" : "")") }
        else { parts.append("ma pihenőnap") }
        if let steps = d.steps { parts.append("\(steps) lépés a \(d.stepsGoal)-ből") }
        return parts.joined(separator: ". ")
    }
}

/// Egészség: the dial is the picture — big and centred-right, the drawn ECG as a quiet watermark behind it.
private struct MaHealthSlide: View {
    let vitals: VitalsStore?
    let onOpen: () -> Void
    @Environment(SulyStore.self) private var suly: SulyStore?
    @Environment(MorningStore.self) private var morning: MorningStore?

    var body: some View {
        let today = vitals?.today.isEmpty == false ? vitals!.today : testDay(Date())
        let summary = maHealthSummary(bodyInputs(vitals: vitals, suly: suly?.snapshot, brief: morning?.brief, today: today),
                                      load: testLoad(vitals))
        let headline = summary.map { bodySummaryText($0).headline } ?? gapHeadline
        let sub = summary.map(maHealthSub) ?? gapSub
        let waiting = if summary == nil, case .loading = gap { true } else { false }
        Button(action: onOpen) {
            MaSlideShell(hue: VK.regen, hue2: VK.alvas) {
                ZStack(alignment: .topTrailing) {
                    Circle().fill(VK.regen.opacity(0.35)).frame(width: 220).blur(radius: 50)
                        .offset(x: 40, y: 10).accessibilityHidden(true)
                    if let summary {
                        VKDialRing(value: Double(summary.normal), max: Double(max(summary.checked, 1)), word: "normál",
                                   hue: .regeneracio, size: 130, endLabels: false,
                                   valueText: "\(summary.normal)/\(summary.checked)", accessibilityName: "Egészségfigyelő")
                            .padding(.top, 44).padding(.trailing, 18)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .overlay(alignment: .topLeading) { slideLabel("EGÉSZSÉG").padding(16) }
            } content: {
                VStack(alignment: .leading, spacing: 6) {
                    if waiting {
                        VKSkeleton(sub) {
                            VStack(alignment: .leading, spacing: 10) { VKBone(200, height: 20); VKBone(240, height: 12) }.vkShimmer()
                        }
                    } else {
                        Text(headline).font(.title2.weight(.semibold)).foregroundStyle(VK.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(sub).font(.subheadline).foregroundStyle(VK.ink2).lineLimit(3)
                    }
                }
                .padding(.trailing, 40)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Egészségfigyelő: \(headline). \(sub)")
        .accessibilityHint("Megnyitja a Test fület")
        .accessibilityAddTraits(.isButton)
        // the scale's values count too: read the Súly snapshot once, after the page has settled (never at launch itself)
        .task(id: suly != nil) {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            await suly?.load()
        }
    }

    private var gap: MaHealthGap { MaHealthGap(vitals) }
    private var gapHeadline: String { gap.headline }
    private var gapSub: String { gap.sub }
}

func slideLabel(_ t: String) -> some View {
    Text(t).font(.caption.weight(.bold)).tracking(1.6).foregroundStyle(VK.ink)
        .padding(.horizontal, 10).padding(.vertical, 6).background(.black.opacity(0.28), in: .capsule)
}

func slidePill(_ t: String) -> some View {
    Text(t).font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink)
        .padding(.horizontal, 10).padding(.vertical, 6).background(.ultraThinMaterial, in: .capsule)
}

// MARK: - Shared by both looks (the Tengerszem face of Ma reads the same values, mezo-r36n9.432)

/// The Kaja slide's macro shares: protein against its target, carbs against half the kcal target (4 kcal/g), fat
/// against 30 % of it (9 kcal/g).
func maMacroFractions(_ d: Brief.Day) -> (protein: Double, carbs: Double, fat: Double) {
    (Double(d.proteinG) / max(Double(d.proteinTarget), 1),
     Double(d.carbsG) / max(Double(d.kcalTarget) * 0.5 / 4, 1),
     Double(d.fatG) / max(Double(d.kcalTarget) * 0.3 / 9, 1))
}

/// The Sport slide's item, shared by both looks: the gym session first,
/// else the day's first sport (the others are in the Idővonal).
struct MaSportItem {
    let title: String
    let detail: String
    let time: String?
    let done: Bool
    let gym: Bool

    init?(_ d: Brief.Day) {
        if let s = d.session {
            let minutes = s.done ? s.doneMinutes ?? s.minutes : s.minutes
            title = s.title
            detail = [s.exercises.isEmpty ? nil : "\(s.exercises.count) gyakorlat", minutes.map { "kb. \($0) perc" }]
                .compactMap { $0 }.joined(separator: " · ")
            time = s.time ?? s.plannedTime
            done = s.done
            gym = true
        } else if let sp = d.sport.first {
            let minutes = sp.done ? sp.doneMinutes ?? sp.minutes : sp.minutes
            title = SportKind(wire: sp.sport).name
            detail = minutes.map { "\($0) perc" } ?? ""
            time = sp.time
            done = sp.done
            gym = false
        } else {
            return nil
        }
    }
}

/// Why there is no health summary yet (still loading, no Health data, no measurement from last night, still learning).
enum MaHealthGap: Equatable {
    case loading, unavailable, noMeasurement, learning(have: Int)

    @MainActor init(_ vitals: VitalsStore?) {
        guard let vitals, vitals.loaded else { self = .loading; return }
        if vitals.unavailable { self = .unavailable; return }
        let watched = VitalKind.watched.compactMap { vitals.readings[$0] }
        if watched.contains(where: { $0.normal != nil }) { self = .noMeasurement; return }
        if let have = watched.compactMap(\.calibrating?.have).max() { self = .learning(have: have); return }
        self = .unavailable
    }

    var headline: String {
        switch self {
        case .loading: "Betöltöm…"
        case .unavailable: "Nem látom az Egészség adataidat"
        case .noMeasurement: "Az éjszakáról még nincs mérés"
        case .learning: "Még tanulom a szokásodat"
        }
    }

    var sub: String {
        switch self {
        case .loading: "Az Egészség adataidat olvasom."
        case .unavailable: "Ha az óra és az Egészség app adatot ad, itt látod."
        case .noMeasurement: "Ha az óra szinkronizált, itt látod, a szokásos tartományban vagy-e."
        case .learning(let have): "\(have)/\(vitalsDaysNeeded) nap — egy hét után látom, mi a szokásos."
        }
    }
}
