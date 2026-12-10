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
            case .kaja: MaKajaSlide(brief: brief, points: kajaPoints, onOpen: onKaja)
            case .sport: MaSportSlide(brief: brief, onOpen: onSport)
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
                        bar(.protein, d.proteinG, Double(d.proteinG) / max(Double(d.proteinTarget), 1))
                        bar(.carbs, d.carbsG, Double(d.carbsG) / max(Double(d.kcalTarget) * 0.5 / 4, 1))
                        bar(.fat, d.fatG, Double(d.fatG) / max(Double(d.kcalTarget) * 0.3 / 9, 1))
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kaja: \(d.kcalSoFar) a \(d.kcalTarget) kilokalóriából")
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

/// Sport: no photo — a big drawn dumbbell bleeding off the top corner, the workout's name big, „Indítás” at hand.
private struct MaSportSlide: View {
    let brief: Brief
    let onOpen: () -> Void

    var body: some View {
        let d = brief.day
        let s = d.session
        Button(action: onOpen) {
            MaSlideShell(hue: VK.terheles, hue2: VK.terheles2) {
                Image(s == nil ? "kaja-ikon-steps" : "kaja-edzes-dumbbell").resizable().scaledToFit()
                    .frame(width: 190, height: 190)
                    .rotationEffect(.degrees(-14))
                    .shadow(color: VK.terheles.opacity(0.5), radius: 30)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .offset(x: 40, y: -30)
                    .accessibilityHidden(true)
                    .overlay(alignment: .topLeading) {
                        HStack(spacing: 8) {
                            slideLabel("SPORT")
                            if let t = s?.time ?? s?.plannedTime { slidePill(t) }
                        }
                        .padding(16)
                    }
            } content: {
                VStack(alignment: .leading, spacing: 10) {
                    Text(s?.title ?? "Pihenőnap").font(.system(.title, design: .serif).weight(.semibold))
                        .foregroundStyle(VK.ink).lineLimit(2).minimumScaleFactor(0.8)
                    if let s {
                        Text(["\(s.exercises.count) gyakorlat", s.minutes.map { "kb. \($0) perc" }].compactMap { $0 }
                            .joined(separator: " · ")).font(.subheadline).foregroundStyle(VK.ink2)
                    }
                    HStack(spacing: 12) {
                        if s != nil, s?.done == false {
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
        .accessibilityLabel("Sport: \(s?.title ?? "pihenőnap")")
        .accessibilityAddTraits(.isButton)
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
        let headline = summary.map { bodySummaryText($0).headline } ?? "Betöltöm…"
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
                    Text(headline).font(.title2.weight(.semibold)).foregroundStyle(VK.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(summary.map(maHealthSub) ?? "").font(.subheadline).foregroundStyle(VK.ink2).lineLimit(2)
                }
                .padding(.trailing, 40)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Egészségfigyelő: \(headline)")
        .accessibilityAddTraits(.isButton)
    }
}

func slideLabel(_ t: String) -> some View {
    Text(t).font(.caption.weight(.bold)).tracking(1.6).foregroundStyle(VK.ink)
        .padding(.horizontal, 10).padding(.vertical, 6).background(.black.opacity(0.28), in: .capsule)
}

func slidePill(_ t: String) -> some View {
    Text(t).font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink)
        .padding(.horizontal, 10).padding(.vertical, 6).background(.ultraThinMaterial, in: .capsule)
}
