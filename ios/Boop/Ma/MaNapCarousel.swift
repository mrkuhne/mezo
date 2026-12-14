import SwiftUI
import BoopCore
import BoopDesign

/// „A mai napod” — Étel, Mozgás, Egészség. Rosé (mezo-r36n9.429): no carousel, nothing hidden behind a swipe — Étel
/// is a wide pane, Mozgás and Egészség are two tiles under it (stacked at the accessibility text sizes).
struct MaNapCarousel: View {
    enum Slide: String, Identifiable, CaseIterable { case kaja, sport, health; var id: String { rawValue } }

    let brief: Brief
    let kajaPoints: Int?
    let today: Bool
    let vitals: VitalsStore?
    let onKaja: () -> Void
    let onSport: () -> Void
    let onHealth: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: RZ.Space.m) {
            RZSectionHead(today ? "A mai napod" : "A nap")
            MaKajaSlide(brief: brief, points: kajaPoints, onOpen: onKaja).vkZoomSource(ShellPage.room(RoomEntry(.fuel)))
            let pair = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: RZ.Space.m)) : AnyLayout(HStackLayout(alignment: .top, spacing: RZ.Space.m))
            pair {
                MaSportSlide(brief: brief, today: today, onOpen: onSport)
                if today { MaHealthSlide(vitals: vitals, onOpen: onHealth) }
            }
        }
    }
}

// MARK: - The three tiles

/// A tile's head: the cocoa medal (the measured hue only as a thin ring), the small-caps name, and a tag beside it.
private struct MaTileHead: View {
    let symbol: String
    let hue: Color
    let label: String
    var tag: String?
    var body: some View {
        HStack(spacing: 8) {
            RZMedal(symbol, size: 34, style: .cocoa)
                .overlay(Circle().strokeBorder(hue, lineWidth: 1.6).padding(-2))
                .padding(2)
            if !label.isEmpty { Text(label).rzLabel(RZ.copperText, tracking: 1.6).lineLimit(1).minimumScaleFactor(0.7).layoutPriority(1) }
            Spacer(minLength: 2)
            if let tag { RZTag(tag, color: RZ.copperText).fixedSize() }
        }
    }
}

/// Étel: the day's kcal against the target and the three macros as meters. Opens the Étel place.
private struct MaKajaSlide: View {
    let brief: Brief
    let points: Int?
    let onOpen: () -> Void

    var body: some View {
        let d = brief.day
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 10) {
                    MaTileHead(symbol: "fork.knife", hue: RZTone.etel.accent, label: "", tag: nil)   // the fork-and-knife medal and the page's own „A mai napod” say it
                    if let points {
                        RZGaugeMedal(value: Double(points) / 100, text: "\(points)", unit: "pont", hue: RZTone.etel.accent, size: 64)
                    }
                    Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(RZ.copperText)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Color.vk(.white.opacity(0.05), light: .white.opacity(0.35))))
                        .overlay(Circle().strokeBorder(RZ.copper.opacity(0.35), lineWidth: 1))
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(maThousands(d.kcalSoFar)).font(RZType.number(56)).foregroundStyle(RZ.ink)
                        .contentTransition(.numericText()).minimumScaleFactor(0.6).lineLimit(1)
                    Text("/ \(maThousands(d.kcalTarget)) kcal").rzLabel(RZ.copperText)
                    Spacer(minLength: 0)
                }
                HStack(alignment: .top, spacing: 14) {
                    bar("Fehérje", VK.protein, d.proteinG, Double(d.proteinG) / max(Double(d.proteinTarget), 1))
                    bar("Szénhidrát", VK.carbs, d.carbsG, Double(d.carbsG) / max(Double(d.kcalTarget) * 0.5 / 4, 1))
                    bar("Zsír", VK.fat, d.fatG, Double(d.fatG) / max(Double(d.kcalTarget) * 0.3 / 9, 1))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .rzPane(padding: 20, radius: RZ.Radius.hero)
            .contentShape(Rectangle())
        }
        .buttonStyle(RZPress(scale: 0.985))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Étel: \(d.kcalSoFar) a \(d.kcalTarget) kilokalóriából. Fehérje \(d.proteinG) gramm, szénhidrát \(d.carbsG) gramm, zsír \(d.fatG) gramm\(points.map { ". \($0) pont" } ?? "")")
        .accessibilityHint("Megnyitja az Étel oldalt")
        .accessibilityAddTraits(.isButton)
    }

    private func bar(_ name: String, _ hue: Color, _ g: Int, _ f: Double) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            // the macro's name is its colour dot (the same hue as its meter); VoiceOver has the whole sentence above
            HStack(spacing: 6) {
                Circle().fill(hue).frame(width: 8, height: 8)
                Text("\(g) g").font(RZType.number(19, relativeTo: .body)).foregroundStyle(RZ.ink)
            }
            .accessibilityLabel("\(name) \(g) gramm")
            RZMeter(value: f, hue: hue)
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

    private struct Item { let title: String; let detail: String; let count: Int?; let minutes: Int?; let time: String?; let done: Bool; let gym: Bool }

    private var item: Item? {
        let d = brief.day
        if let s = d.session {
            let minutes = s.done ? s.doneMinutes ?? s.minutes : s.minutes
            let detail = [s.exercises.isEmpty ? nil : "\(s.exercises.count) gyakorlat", minutes.map { "kb. \($0) perc" }]
                .compactMap { $0 }.joined(separator: " · ")
            return Item(title: s.title, detail: detail, count: s.exercises.isEmpty ? nil : s.exercises.count, minutes: minutes,
                        time: s.time ?? s.plannedTime, done: s.done, gym: true)
        }
        if let sp = d.sport.first {
            let minutes = sp.done ? sp.doneMinutes ?? sp.minutes : sp.minutes
            return Item(title: SportKind(wire: sp.sport).name, detail: minutes.map { "\($0) perc" } ?? "", count: nil, minutes: minutes,
                        time: sp.time, done: sp.done, gym: false)
        }
        return nil
    }

    var body: some View {
        let d = brief.day
        let it = item
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 10) {
                MaTileHead(symbol: it?.gym == false ? "figure.run" : "dumbbell", hue: RZTone.edzes.accent, label: "MOZGÁS", tag: it?.time)
                Text(it?.title ?? "Ma pihenőnap").font(RZType.title).foregroundStyle(RZ.ink)
                    .lineLimit(2).minimumScaleFactor(0.85).multilineTextAlignment(.leading)
                if let it, it.count != nil || it.minutes != nil {
                    // a list glyph with the exercise count, a timer glyph with the minutes (the words are VoiceOver's)
                    HStack(spacing: 10) {
                        if let n = it.count { Label("\(n)", systemImage: "list.bullet") }
                        if let m = it.minutes { Label("\(m)", systemImage: "timer") }
                    }
                    .font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(RZ.ink2)
                    .labelStyle(.titleAndIcon)
                }
                if let it, it.done {
                    Image(systemName: "checkmark.circle.fill").font(.title3).foregroundStyle(RZ.good)
                        .accessibilityLabel("Kész")
                } else if it != nil, today {
                    // the whole tile is the button: the play glyph is its copper coin
                    RZIconAction("play.fill", label: "Indítás", style: .copper, size: 44, action: onOpen)
                }
                Spacer(minLength: 0)
                if let steps = d.steps {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("\(maThousands(steps)) lépés").font(.caption.weight(.semibold)).foregroundStyle(RZ.ink)
                        RZMeter(value: Double(steps) / Double(max(d.stepsGoal, 1)), hue: VK.terheles)
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 190, alignment: .topLeading)
            .rzPane(padding: 16, radius: RZ.Radius.hero)
            .contentShape(Rectangle())
        }
        .buttonStyle(RZPress(scale: 0.98))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility)
        .accessibilityHint("Megnyitja az Edzés fület")
        .accessibilityAddTraits(.isButton)
    }

    private var accessibility: String {
        let d = brief.day
        var parts = ["Mozgás"]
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
            VStack(alignment: .leading, spacing: 10) {
                MaTileHead(symbol: "heart", hue: RZTone.test.accent, label: "EGÉSZSÉG")
                if let summary {
                    RZGaugeMedal(value: Double(summary.normal) / Double(max(summary.checked, 1)), text: "\(summary.normal)/\(summary.checked)",
                                 unit: "normál", hue: VK.regen, hue2: VK.regen2, size: 76)
                        .frame(maxWidth: .infinity)
                }
                if waiting {
                    VKSkeleton(sub) {
                        VStack(alignment: .leading, spacing: 10) { VKBone(120, height: 18); VKBone(140, height: 11) }.vkShimmer()
                    }
                } else {
                    // with a summary the gauge („9/9 normál”) is the whole message: both sentences stay for VoiceOver only
                    if summary == nil {
                        Text(headline).font(RZType.title).foregroundStyle(RZ.ink)
                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        Text(sub).font(.footnote).foregroundStyle(RZ.ink2).multilineTextAlignment(.leading).lineLimit(4)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 190, alignment: .topLeading)
            .rzPane(padding: 16, radius: RZ.Radius.hero)
            .contentShape(Rectangle())
        }
        .buttonStyle(RZPress(scale: 0.98))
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

    /// Why there is no summary: still loading, no Health data, no measurement from last night yet, or still learning.
    private enum Gap { case loading, unavailable, noMeasurement, learning(have: Int) }

    private var gap: Gap {
        guard let vitals, vitals.loaded else { return .loading }
        if vitals.unavailable { return .unavailable }
        let watched = VitalKind.watched.compactMap { vitals.readings[$0] }
        if watched.contains(where: { $0.normal != nil }) { return .noMeasurement }
        if let have = watched.compactMap(\.calibrating?.have).max() { return .learning(have: have) }
        return .unavailable
    }

    private var gapHeadline: String {
        switch gap {
        case .loading: "Betöltöm…"
        case .unavailable: "Nem látom az Egészség adataidat"
        case .noMeasurement: "Az éjszakáról még nincs mérés"
        case .learning: "Még tanulom a szokásodat"
        }
    }

    private var gapSub: String {
        switch gap {
        case .loading: "Az Egészség adataidat olvasom."
        case .unavailable: "Ha az óra és az Egészség app adatot ad, itt látod."
        case .noMeasurement: "Ha az óra szinkronizált, itt látod, a szokásos tartományban vagy-e."
        case .learning(let have): "\(have)/\(vitalsDaysNeeded) nap — egy hét után látom, mi a szokásos."
        }
    }
}

@MainActor func slideLabel(_ t: String) -> some View {
    Text(t).rzLabel(RZ.copperText, tracking: 2)
}

@MainActor func slidePill(_ t: String) -> some View {
    Text(t).font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(RZ.ink)
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(Capsule().fill(Color.vk(.white.opacity(0.12), light: .white.opacity(0.8))))
}
