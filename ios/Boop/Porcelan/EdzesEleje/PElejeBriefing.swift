import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the briefing before the first set (Átépítés 19 · Edzés eleje és vége, `mezo-r36n9.421.42`).
//
// **The briefing's own face in the new look.** An extension of `WorkoutBriefing`: the same workout, missions, the room's
// `released` binding, `running`, the same `onClose` / `onStart`, the same counted lede, scene, warning and sentence.
// `WorkoutBriefing.body` picks this face when `PorcelanLook.on`.
//
// A re-skin, not a redesign (owner on the player, 2026-12-21: „itt nagyon jó már a megévő design és UX, csak az kell
// hogy stílúsában hozzuk a mostanival egy szintre"): the head with the day's name and its scene, the time it takes,
// the one warning, „Mit vállalsz ma?" with the mission cards, „A mai sor", Atlas's one sentence, and the start — in
// today's order. Sorted as `elso-valtozat.md` §2 asks: the three-number row and the two counts that repeat the lede
// („passzolni ér", „16 sorozat") are left out; the start is pinned at the bottom (`docs/IZLES.md`: actions at the
// bottom). Gold is a record's alone: a mission that is not a record wears the Edzés rose.

extension WorkoutBriefing {
    var porcelainFace: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PC.groupGap) {
                pHead
                PCSceneCard(hue: PEleje.hue, scene: scene, object: "pc-obj-edzes", fallback: "dumbbell.fill", height: 196) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(workout.title ?? "A mai edzés")
                            .font(PCFont.display(32, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        Text(lede).font(PCFont.body).foregroundStyle(PC.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                VStack(alignment: .leading, spacing: PC.gap) {
                    if let minutes = workout.durationEst { PElejeTimeRange(minutes: minutes) }
                    if let warning { pWarning(warning) }
                }
                if !missions.isEmpty { pMissions }
                pLineUp
                if let sentence {
                    PCAtlasNote(text: sentence)
                }
            }
            .padding(.horizontal, PC.margin)
            .padding(.top, 6)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .background { PCGround().ignoresSafeArea() }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PKozbenButton(title: startLabel, symbol: running ? "arrow.uturn.backward" : "play.fill", action: onStart)
                .frameProbe("brief.start")
                .padding(.horizontal, PC.margin).padding(.top, 14).padding(.bottom, 8)
                .background { PElejeFootFade() }
        }
        .environment(\.pcSkin, .edzes)
        .sheet(item: $why) { mission in pWhySheet(mission) }
    }

    // MARK: Head

    private var pHead: some View {
        HStack(spacing: 12) {
            PCRoundButton("chevron.down", label: "Vissza", action: onClose)
                .frameProbe("brief.close")
            VStack(spacing: 1) {
                Text("Eligazítás").font(PCFont.display(17, .semibold, relativeTo: .headline)).foregroundStyle(PC.ink)
                if let dayLine {
                    Text(dayLine).font(PCFont.number(13, .medium, relativeTo: .caption)).foregroundStyle(PC.ink2)
                        .multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.8)
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Color.clear.frame(width: 44, height: 44).accessibilityHidden(true)
        }
        .padding(.top, 4)
    }

    // MARK: Watch out

    private func pWarning(_ w: (title: String, line: String)) -> some View {
        HStack(alignment: .top, spacing: 12) {
            PCGlyphSeat(workout.comeback != nil ? "heart.fill" : "bolt.fill", hue: PEleje.hue, size: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(w.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Text(w.line).font(PCFont.footnote).foregroundStyle(PC.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background { PCPressed(radius: PC.wellRadius) }
        .accessibilityElement(children: .combine)
    }

    // MARK: Missions

    private var pMissions: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Mit vállalsz ma?").font(PCFont.group).foregroundStyle(PC.ink)
                .accessibilityAddTraits(.isHeader)
            PCCarousel(items: missions, pageWidthFraction: 0.78) { m in
                PElejeMissionCard(mission: m, target: targetText(m), from: fromText(m),
                                  taken: !released.contains(m.exerciseId), locked: running, hue: hue,
                                  onWhy: { why = m },
                                  onToggle: {
                                      guard !running else { return }
                                      if released.contains(m.exerciseId) { released.remove(m.exerciseId) }
                                      else { released.insert(m.exerciseId) }
                                  })
            }
            .frameProbe("brief.carousel")
            Text(running ? "Az edzés már fut, ezek a döntések megvannak — a súlyokat a lejátszóban írod át."
                         : "Amit elengedsz, a legutóbbi számaival megy — a gyakorlat marad.")
                .font(PCFont.footnote).foregroundStyle(PC.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: The line-up

    private var pLineUp: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("A mai sor").font(PCFont.group).foregroundStyle(PC.ink)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(workout.exercises.enumerated()), id: \.element.id) { i, e in
                    if i > 0 { PCRule(inset: 96) }
                    pLineUpRow(i + 1, e)
                }
            }
            .padding(.vertical, 4)
            .background { PCPressed(radius: PC.tileRadius) }
        }
    }

    private func pLineUpRow(_ number: Int, _ e: PlannedExercise) -> some View {
        let mission = missions.first { $0.exerciseId == e.id && !released.contains($0.exerciseId) }
        return HStack(spacing: 12) {
            Text(String(format: "%02d", number))
                .font(PCFont.number(14, .semibold, relativeTo: .footnote)).monospacedDigit().foregroundStyle(PC.ink3)
                .accessibilityHidden(true)
            NKRemoteThumb(BoopConfig.mediaURL(e.imageStartURL), size: 46)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(vkSentence(SubMuscles.name(e.muscle)))
                    .font(PCFont.label).foregroundStyle(PEleje.hue.text)
                Text(e.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink).lineLimit(2)
            }
            Spacer(minLength: 0)
            if let mission {
                PCSymbol(PEleje.symbol(mission.kind), size: 26)
                    .accessibilityLabel(mission.kind.hungarian)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: Why

    private func pWhySheet(_ mission: TrainMission) -> some View {
        PCSheetPage(mission.kind.hungarian, scene: "rekord", onClose: { why = nil }) {
            Text(mission.exerciseName).font(PCFont.bodyStrong).foregroundStyle(PEleje.hue.text)
            Text(mission.why).font(PCFont.body).foregroundStyle(PC.ink).lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background { PCPressed(radius: PC.wellRadius) }
            PCSheetNote("Ezt a mondatot az edzésmotor írta, nem Atlas fogalmazta újra.")
        }
        .environment(\.pcSkin, .edzes)
        .pcSheetStyle([.medium, .large])
    }
}

// MARK: - Parts

/// The briefing's and the closing's colours: the Edzés rose; gold stays a record's alone.
enum PEleje {
    static let hue = PCHue.load
    static let gold = PC.carbs
    static let goldText = PCHue.food.text

    /// A mission's clay mark: more weight the rising chart, more reps the stack, a record attempt the medal.
    static func symbol(_ kind: TrainMissionKind) -> String {
        switch kind {
        case .overload: "chart.line.uptrend.xyaxis"
        case .reps: "square.stack.fill"
        case .record: "medal.fill"
        }
    }
}

/// The ground under a pinned bottom action: the page fades out under it, never a hard band.
struct PElejeFootFade: View {
    @Environment(\.pcSkin) private var skin
    var body: some View {
        LinearGradient(stops: [.init(color: skin.ground.opacity(0), location: 0),
                               .init(color: skin.ground.opacity(0.94), location: 0.35),
                               .init(color: skin.ground, location: 0.6)],
                       startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }
}

/// „61–75 perc" against a 0–90 minute groove: the server's estimate, read-only, so pressed in.
struct PElejeTimeRange: View {
    let minutes: Int
    let caption = "a saját tempód alapján"
    private let axis = 90.0
    @Environment(\.dynamicTypeSize) private var typeSize
    private var low: Int { max(1, Int((Double(minutes) * 0.9).rounded())) }
    private var high: Int { Int((Double(minutes) * 1.1).rounded()) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            let big = typeSize.isAccessibilitySize
            let head = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
            head {
                HStack(alignment: .center, spacing: 12) {
                    PCSymbol("clock", size: 30)
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("\(low)–\(high)").font(PCFont.number(30, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                            .lineLimit(1).minimumScaleFactor(0.6)
                        Text("perc").font(PCFont.bodyStrong).foregroundStyle(PC.ink2).fixedSize()
                    }
                }
                if !big { Spacer(minLength: 8) }
                Text(caption).font(PCFont.footnote).foregroundStyle(PC.ink2)
                    .multilineTextAlignment(big ? .leading : .trailing)
                    .frame(maxWidth: big ? .infinity : 120, alignment: big ? .leading : .trailing)
            }
            GeometryReader { geo in
                let w = geo.size.width
                let a = min(1, Double(low) / axis), b = min(1, Double(high) / axis)
                ZStack(alignment: .leading) {
                    Capsule().fill(PC.shade(0.10))
                    Capsule().fill(LinearGradient(colors: [PEleje.hue.strong.opacity(0.75), PEleje.hue.strong],
                                                  startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(8, w * (b - a))).offset(x: w * a)
                }
            }
            .frame(height: 8)
            HStack {
                ForEach([0, 30, 60], id: \.self) { m in
                    Text("\(m)").font(.caption2).foregroundStyle(PC.ink3)
                    Spacer(minLength: 0)
                }
                Text("90 perc").font(.caption2).foregroundStyle(PC.ink3)
            }
        }
        .padding(16)
        .background { PCPressed(radius: PC.wellRadius) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Várható idő \(low)–\(high) perc, \(caption)")
    }
}

/// One card of „Mit vállalsz ma?": the exercise's photo, what the engine asks, and the two taps. Taken: full, with the
/// rose rim; let go: faded. The small pill says where it stands, the button what the tap does.
struct PElejeMissionCard: View {
    let mission: TrainMission
    let target: String
    let from: String?
    let taken: Bool
    let locked: Bool
    let hue: Hue
    let onWhy: () -> Void
    let onToggle: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var record: Bool { mission.kind == .record }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                NKRemoteBanner(BoopConfig.mediaURL(mission.photo), hue: hue, height: 118)
                    .opacity(taken ? 1 : 0.45)
                HStack(spacing: 6) {
                    PCSymbol(PEleje.symbol(mission.kind), size: 18)
                    Text(vkSentence(mission.kind.hungarian)).font(PCFont.label)
                        .foregroundStyle(record ? PEleje.goldText : PC.ink)
                }
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background { Capsule().fill(PC.tile.opacity(0.92)) }
                .padding(10)
                .accessibilityHidden(true)
            }
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: PC.tileRadius, topTrailingRadius: PC.tileRadius,
                                              style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(mission.exerciseName).font(PCFont.footnote).foregroundStyle(PC.ink2).lineLimit(1)
                    Spacer(minLength: 6)
                    if !taken {
                        Text("Elengedve").font(PCFont.label).foregroundStyle(PC.ink3).accessibilityHidden(true)
                    }
                }
                Text(target).font(PCFont.number(26, .semibold, relativeTo: .title2)).monospacedDigit()
                    .foregroundStyle(taken ? (record ? PEleje.goldText : PEleje.hue.text) : PC.ink3)
                    .lineLimit(1).minimumScaleFactor(0.7)
                if let from { Text(from).font(PCFont.footnote).foregroundStyle(PC.ink3).lineLimit(1) }
            }
            .padding(.horizontal, 16).padding(.top, 12)
            .opacity(taken ? 1 : 0.7)
            Spacer(minLength: 12)
            let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
            row {
                PElejeCapsule(title: "Miért ez?", filled: false, action: onWhy)
                    .accessibilityLabel("Miért ez? \(mission.exerciseName)")
                PElejeCapsule(title: taken ? "Elengedem" : "Vállalom", filled: !taken, action: onToggle)
                    .disabled(locked).opacity(locked ? 0.5 : 1)
                    .accessibilityLabel(taken ? "Elengedem: \(target)" : "Vállalom: \(target)")
            }
            .padding(.horizontal, 12).padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity, minHeight: typeSize.isAccessibilitySize ? nil : 290, alignment: .topLeading)
        .background { PCRaised(radius: PC.tileRadius) }
        .overlay {
            RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous)
                .strokeBorder(taken ? (record ? PEleje.gold : PEleje.hue.strong).opacity(0.85) : .clear, lineWidth: 1.5)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(mission.kind.hungarian), \(mission.exerciseName), \(target)"
                            + (from.map { ", \($0)" } ?? "") + " — \(taken ? "vállalva" : "elengedve")")
    }
}

/// A capsule button inside a card: raised white, or filled in the action colour for the one that takes back.
struct PElejeCapsule: View {
    let title: String
    let filled: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(PCFont.bodyStrong)
                .foregroundStyle(filled ? PC.onAction : PC.ink)
                .lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background {
                    if filled { Capsule().fill(PC.action) } else { PCRaised(radius: 22) }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(PCPress())
    }
}
