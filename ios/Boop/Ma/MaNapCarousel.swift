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

    private var slides: [Slide] {
        var all: [Slide] = today ? Slide.allCases : [.kaja, .sport]
        #if DEBUG
        // Simulator review: `-maFirstSlide sport|health` shows that slide first, so a screenshot needs no swipe.
        if let raw = UserDefaults.standard.string(forKey: "maFirstSlide"), let first = Slide(rawValue: raw), let i = all.firstIndex(of: first) {
            all.remove(at: i); all.insert(first, at: 0)
        }
        #endif
        return all
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VKSectionTitle("A mai napod")
            VKSceneCarousel(items: slides, height: 300, inset: VKLook.current.grafit ? GR.margin : 16) { card($0) }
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
    /// Living Atlas (mezo-r36n9.415): the slide's surface — quiet porcelain, at most a wash of its domain's colour.
    var calm: ATSurfaceKind = .calm
    /// Graphite: the tile's wash.
    var tone: GRTone = .forest
    @Environment(\.dynamicTypeSize) private var typeSize
    @ViewBuilder let art: () -> Art
    @ViewBuilder let content: () -> Content

    var body: some View {
        if VKLook.current.grafit {
            // a soft tinted tile, the drawing part of it, no border and no shadow
            ZStack(alignment: .bottomLeading) {
                Color.clear
                art()
                content()
                    .padding(20)
                    .padding(.top, typeSize.isAccessibilitySize ? 64 : 0)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .grTile(tone, contours: false)
            .clipShape(GRTileShape())
            .padding(.bottom, 6)
        } else if VKLook.current.atlas {
            ZStack(alignment: .bottomLeading) {
                Color.clear
                art()
                content()
                    .padding(20)
                    // at the largest text sizes the slide is as tall as its words: keep them under the label chips
                    .padding(.top, typeSize.isAccessibilitySize ? 64 : 0)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .atCard(calm)
            .padding(.bottom, 14)   // room for the card's own shadow inside the carousel
        } else { painted }
    }

    private var painted: some View {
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
            MaSlideShell(hue: VKHue.kaja.strong, hue2: VK.protein, calm: VKLook.current.rich ? MaTone.kaja : .tinted(VKHue.kaja.strong), tone: .forest) {
                MaSlideArt(art: "kaja-meal-main", size: 180, turn: 10, glow: VKHue.kaja.strong, icon: .bowl, ink: "food-bowl", plate: MaPlate.kaja, gr: "bowl")
                    .maCarouselDrift()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .offset(x: VKLook.current.rich ? 0 : VKLook.current.atlas ? 10 : 34, y: VKLook.current.rich ? 0 : VKLook.current.atlas ? -4 : -26)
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
                        Text(maThousands(d.kcalSoFar)).font(.vkFigure(46))
                            .monospacedDigit().foregroundStyle(VK.ink)
                        Text("/ \(maThousands(d.kcalTarget)) kcal").font(.title3.weight(.medium)).foregroundStyle(VK.ink2)
                    }
                    HStack(spacing: 12) {
                        bar(.protein, d.proteinG, Double(d.proteinG) / max(Double(d.proteinTarget), 1))
                        bar(.carbs, d.carbsG, Double(d.carbsG) / max(Double(d.kcalTarget) * 0.5 / 4, 1))
                        bar(.fat, d.fatG, Double(d.fatG) / max(Double(d.kcalTarget) * 0.3 / 9, 1))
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
    @Environment(\.dynamicTypeSize) private var typeSize

    private struct Item { let title: String; let detail: String; let time: String?; let done: Bool; let gym: Bool; var kind: SportKind? = nil }

    private var item: Item? {
        let d = brief.day
        if let s = d.session {
            let minutes = s.done ? s.doneMinutes ?? s.minutes : s.minutes
            let detail = [s.exercises.isEmpty ? nil : "\(s.exercises.count) gyakorlat", minutes.map { "kb. \($0) perc" }]
                .compactMap { $0 }.joined(separator: " · ")
            return Item(title: s.title, detail: detail, time: s.time ?? s.plannedTime, done: s.done, gym: true)
        }
        if let sp = d.sport.first {
            let minutes = sp.done ? sp.doneMinutes ?? sp.minutes : sp.minutes
            return Item(title: SportKind(wire: sp.sport).name, detail: minutes.map { "\($0) perc" } ?? "", time: sp.time,
                        done: sp.done, gym: false, kind: SportKind(wire: sp.sport))
        }
        return nil
    }

    var body: some View {
        let d = brief.day
        let it = item
        Button(action: onOpen) {
            MaSlideShell(hue: VK.terheles, hue2: VK.terheles2, calm: VKLook.current.rich ? MaTone.sport(gym: it?.gym, kind: it?.kind) : .tinted(AT.blue), tone: .ocean) {
                MaSlideArt(art: it?.gym == true ? "kaja-edzes-dumbbell" : "kaja-ikon-steps", size: 190, turn: -14, glow: VK.terheles,
                           icon: it?.gym == true ? .dumbbell : .route, ink: it?.gym == true ? "force-arc-2" : "sport-route",
                           plate: MaPlate.sport(gym: it?.gym, kind: it?.kind),
                           gr: it.map { $0.gym ? "dumbbell" : ($0.kind?.grArt ?? "shoe") } ?? "feather")
                    .maCarouselDrift()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .offset(x: VKLook.current.rich ? 0 : VKLook.current.atlas ? 10 : 40, y: VKLook.current.rich ? 0 : VKLook.current.atlas ? -4 : -30)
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
                    Text(it?.title ?? "Ma pihenőnap").font(.vkDisplay(.title, size: 28))
                        .foregroundStyle(VK.ink).lineLimit(2).minimumScaleFactor(0.8)
                    if let it, !it.detail.isEmpty {
                        Text(it.detail).font(.subheadline).foregroundStyle(VK.ink2)
                    }
                    // Living Atlas at the largest text sizes: the button and the step count under each other, so neither is cut
                    let row = VKLook.current.atlas && typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
                    row {
                        if let it, it.done {
                            Label("Kész", systemImage: "checkmark").font(.subheadline.weight(.semibold)).foregroundStyle(VK.better)
                        } else if it != nil, today {
                            if VKLook.current.atlas {
                                ATCapsuleLabel("Indítás", arrow: true)
                            } else {
                            Text("Indítás").font(.headline).foregroundStyle(VK.onHue)
                                .padding(.horizontal, 20).frame(minHeight: 44).background(.white, in: .capsule)
                            }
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
            MaSlideShell(hue: VK.regen, hue2: VK.alvas, calm: VKLook.current.rich ? MaTone.health : .tinted(AT.green), tone: .petrol) {
                ZStack(alignment: .topTrailing) {
                    if VKLook.current.grafit {
                        GRArt("heart", alignment: .topTrailing).frame(width: 150, height: 150).padding(.top, 14).padding(.trailing, 14)
                            .maCarouselDrift()
                    } else if VKLook.current.rich {
                        MaPlate.health.maCarouselDrift()
                    } else if VKLook.current.atlas {
                        ATInkArt("contour-core", color: VK.regen.opacity(0.5), fill: false)
                            .frame(width: 250, height: 250).offset(x: 46, y: -30).maCarouselDrift()
                    } else {
                    Circle().fill(VK.regen.opacity(0.35)).frame(width: 220).blur(radius: 50)
                        .offset(x: 40, y: 10).accessibilityHidden(true)
                    }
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
                        Text(headline).font(.vkHeading(.title2)).foregroundStyle(VK.ink)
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

@ViewBuilder func slideLabel(_ t: String) -> some View {
    if VKLook.current.atlas { ATChip(maAtlasCase(t)) } else {
    Text(t).font(.caption.weight(.bold)).tracking(1.6).foregroundStyle(VK.ink)
        .padding(.horizontal, 10).padding(.vertical, 6).background(.black.opacity(0.28), in: .capsule)
    }
}

@ViewBuilder func slidePill(_ t: String) -> some View {
    if VKLook.current.atlas { ATChip(t, strong: false) } else {
    Text(t).font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink)
        .padding(.horizontal, 10).padding(.vertical, 6).background(.ultraThinMaterial, in: .capsule)
    }
}
