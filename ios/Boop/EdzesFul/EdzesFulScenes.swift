import SwiftUI
import BoopCore
import BoopDesign

/// Today's workout as a poster: the name big, the drawn dumbbell bleeding off the edge, the facts as big figures, the
/// main button at hand. For a day that has a workout to start / resume / see — and for a rest day, in the recovery
/// green with the drawn rest art (owner 2026-12-10, `mezo-r36n9.368`).
struct EdzesPosterScene: View {
    let today: EdzesFulToday
    var ageText: String? = nil
    let actions: EdzesFulActions

    private var isRest: Bool { today.kind == .rest }
    private var hue: VKHue { isRest ? .regeneracio : EdzesFulHue.gym }
    private var art: String { isRest ? "kaja-ikon-sleep" : "kaja-edzes-dumbbell" }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 8) {
                VKEyebrow(today.label, hue.light)
                if let b = today.badge { Text(b).font(.caption.weight(.semibold)).foregroundStyle(VK.ink2) }
            }
            .accessibilityElement(children: .combine)
            VStack(alignment: .leading, spacing: 6) {
                Text(today.title).font(.system(size: 42, weight: .semibold, design: .serif)).foregroundStyle(VK.ink)
                    .fixedSize(horizontal: false, vertical: true).padding(.trailing, 110)
                if let f = today.focus ?? today.line { Text(f).font(.title3).foregroundStyle(VK.ink2) }
            }
            if !today.facts.isEmpty {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(today.facts) { f in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(f.value).font(.system(.title, design: .rounded).weight(.semibold)).monospacedDigit()
                                .foregroundStyle(VK.ink).lineLimit(1).minimumScaleFactor(0.7)
                            Text(f.label).font(.caption).foregroundStyle(VK.ink2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            if let p = today.progress {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: p).tint(hue.light)
                    Text("\(Int((p * 100).rounded())) % megvan").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
                }
                .accessibilityElement(children: .combine)
            }
            if today.primary != .none {
                Button(action: today.primary == .result ? actions.result : actions.start) {
                    HStack(spacing: 10) {
                        Image(systemName: today.primary == .result ? "arrow.right" : "play.fill")
                        Text(today.primary == .start ? "Indítás" : today.primary == .resume ? "Folytatom" : "Megnézem a mai eredményt")
                    }
                    .font(.headline).foregroundStyle(VK.onHue)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(hue.light, in: .capsule)
                    .shadow(color: hue.strong.opacity(0.5), radius: 16, y: 6)
                }
                .buttonStyle(.plain)
            }
            // the card's secondary acts stay (parity): another day, the day's movement, back to today
            if today.canPickOtherDay {
                VKButton("Másik nap", primary: false, icon: "arrow.left.arrow.right", height: 46, action: actions.otherDay)
            }
            if today.movement { posterLink("Aznapi mozgás", action: actions.movement) }
            if today.canTakeToday { posterLink(today.takeTodayLabel ?? "Mégis a mai napot csinálom", action: actions.takeToday) }
            if let ageText { Text(ageText).font(.footnote).foregroundStyle(VK.ink3) }
        }
        .padding(.horizontal, 24).padding(.vertical, 30)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            VKSceneBand(hue.strong, hue.light)
                .overlay(alignment: .topTrailing) {
                    Image(art).resizable().scaledToFit().frame(width: 200, height: 200)
                        .rotationEffect(.degrees(isRest ? 8 : -16)).shadow(color: hue.strong.opacity(0.5), radius: 30)
                        .offset(x: 50, y: 10).accessibilityHidden(true)
                }
                .padding(.vertical, -30)
                .vkSceneFade()
        }
    }

    private func posterLink(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(VK.ink3)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// „A heted”: cardio load, muscle load and the week's sport as three slides, each its own colour and shape.
struct EdzesWeekCarousel: View {
    let loads: [EdzesFulLoad]
    let sport: EdzesFulSport
    let actions: EdzesFulActions

    private enum Slide: Identifiable {
        case load(EdzesFulLoad), sport
        var id: String { if case .load(let l) = self { return l.id }; return "sport" }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VKSectionTitle("A heted")
            VKSceneCarousel(items: loads.map(Slide.load) + [.sport], height: 330) { s in
                switch s {
                case .load(let l): loadSlide(l)
                case .sport: sportSlide
                }
            }
        }
    }

    private func tile<C: View>(_ a: Color, _ b: Color, @ViewBuilder _ c: () -> C) -> some View {
        c().padding(20).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background {
                LinearGradient(colors: [a.opacity(0.5), b.opacity(0.18), VK.ground.opacity(0.9)], startPoint: .topTrailing,
                               endPoint: .bottomLeading).background(VK.ground)
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(VK.fg.opacity(0.10)))
    }

    private func status(_ l: EdzesFulLoad) -> (String, Color) {
        switch l.status {
        case .calibrating: ("Tanulom", VK.ink3)
        case .low: ("Alacsony", VK.ink2)
        case .optimal: ("Optimális", EdzesFulHue.gym.light)
        case .high: ("Magas", VK.worse)
        }
    }

    private func loadSlide(_ l: EdzesFulLoad) -> some View {
        let (text, color) = status(l)
        let cardio = l.title.lowercased().contains("kard")
        return tile(cardio ? VK.worse : EdzesFulHue.gym.strong, cardio ? EdzesFulHue.gym.light : VK.alvas) {
            VStack(alignment: .leading, spacing: 4) {
                VKEyebrow(l.title + " terhelés", VK.ink)
                Text(text).font(.system(.title, design: .serif).weight(.semibold)).foregroundStyle(color)
                HStack {
                    Spacer()
                    VKDialRing(value: Double(l.value), max: Double(max(1, l.top)), word: nil, hue: .terheles,
                               band: l.status == .calibrating ? nil : Double(l.low)...Double(l.high),
                               size: 170, valueText: "\(l.value)", accessibilityName: l.title)
                    Spacer()
                }
                .padding(.top, 8)
                Spacer(minLength: 0)
                Text(l.status == .calibrating ? "Még tanulom, kell néhány hét adat" : "Optimális sáv: \(l.low)–\(l.high)")
                    .font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2).frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(l.accessibility)
    }

    private var sportSlide: some View {
            tile(EdzesFulHue.sport.strong, VK.regen) {
                ZStack(alignment: .topTrailing) {
                    Image("kaja-ikon-steps").resizable().scaledToFit().frame(width: 130, height: 130)
                        .rotationEffect(.degrees(12)).offset(x: 40, y: -30).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 10) {
                        VKEyebrow("Sport a héten", VK.ink)
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("\(sport.done)").font(.system(size: 56, weight: .bold, design: .rounded)).foregroundStyle(VK.ink)
                            Text(sport.planned > 0 ? "/ \(sport.planned) alkalom" : "alkalom").font(.title3).foregroundStyle(VK.ink2)
                        }
                        Spacer(minLength: 0)
                        ForEach(sport.rows.prefix(3)) { r in
                            HStack(spacing: 10) {
                                Image(systemName: r.done ? "checkmark.circle.fill" : "circle").foregroundStyle(r.done ? VK.better : VK.ink3)
                                Text(r.name).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                                Spacer()
                                Text(r.when).font(.footnote).foregroundStyle(VK.ink2)
                            }
                        }
                        if sport.rows.isEmpty { Text("Ezen a héten nincs tervezett sport.").font(.subheadline).foregroundStyle(VK.ink2) }
                        TestActionRow(primary: "Részletek", onPrimary: actions.openSport,
                                      secondary: "Rögzítés", onSecondary: actions.logSport)
                    }
                }
            }
    }
}

extension EdzesFulToday {
    /// Today gets the full-width poster when there is a workout to start, resume or see, or when it is a rest day;
    /// an empty day or a loading/unreachable state keeps the plain card.
    var showsPoster: Bool { kind == .rest || (primary != .none && (kind == .workout || kind == .potlas)) }
}
