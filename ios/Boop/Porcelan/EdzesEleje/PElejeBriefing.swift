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
                if let pSentence {
                    PCAtlasNote(text: pSentence)
                }
            }
            .padding(.horizontal, PC.margin)
            .padding(.top, 6)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .pcWidePage()
        .background { PCGround().ignoresSafeArea() }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PKozbenButton(title: startLabel, symbol: running ? "arrow.uturn.backward" : "play.fill", action: onStart)
                .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                .frameProbe("brief.start")
                .padding(.horizontal, PC.margin).padding(.top, 14).padding(.bottom, 8)
                .background { PElejeFootFade() }
        }
        .environment(\.pcSkin, .edzes)
        .vkScheme()
        .sheet(item: $why) { mission in pWhySheet(mission).pcNarrow() }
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
        .pcCard(padding: 16) { PCPressed(radius: PC.wellRadius) }
        .accessibilityElement(children: .combine)
    }

    // MARK: Missions

    private var pMissions: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Mit vállalsz ma?").font(PCFont.group).foregroundStyle(PC.ink)
                .accessibilityAddTraits(.isHeader)
            PCCarousel(items: missions, pageWidthFraction: 0.78) { m in
                PElejeMissionCard(mission: m, target: targetText(m),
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
            .pcCard(padding: 16) { PCPressed(radius: PC.tileRadius) }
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
                PCSymbol(PEleje.symbol(mission.kind), size: PEleje.markSize(mission.kind, 26))
                    .frame(width: 36)
                    .accessibilityLabel(mission.kind.hungarian)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: Why

    /// Atlas's line under the line-up: the first taken mission's reason, else the first exercise that has one and was not let go, in the
    /// same plain Hungarian as „Miért ez?", with the exercise named.
    private var pSentence: String? {
        if let m = taken.first { return "\(m.exerciseName): \(PElejeWhy(m).text)" }
        for e in workout.exercises where !released.contains(e.id) {
            if let why = PElejeWhy(e) { return "\(e.name): \(why.text)" }
        }
        return nil
    }

    private func pWhySheet(_ mission: TrainMission) -> some View {
        PElejeWhySheet(mission: mission) { why = nil }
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

    /// The stack's picture is wide where the other two are tall: drawn smaller, so the three marks weigh the same.
    static func markSize(_ kind: TrainMissionKind, _ size: CGFloat) -> CGFloat { kind == .reps ? size * 0.72 : size }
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
                .layoutPriority(1)   // the caption wraps before the number shortens (smallest iPhone)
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
        .pcCard(padding: 16) { PCPressed(radius: PC.wellRadius) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Várható idő \(low)–\(high) perc, \(caption)")
    }
}

/// One card of „Mit vállalsz ma?": the exercise's photo, its name with the mission's kind beside it, and the two taps
/// (owner, 2026-12-22: no numbers here, they are in „Miért ez?"). Taken: the check in the photo's corner and the rose
/// rim; let go: faded, no check.
struct PElejeMissionCard: View {
    let mission: TrainMission
    let target: String
    let taken: Bool
    let locked: Bool
    let hue: Hue
    let onWhy: () -> Void
    let onToggle: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var record: Bool { mission.kind == .record }
    private var accent: Color { record ? PEleje.gold : PEleje.hue.strong }

    var body: some View {
        let big = typeSize.isAccessibilitySize
        VStack(alignment: .leading, spacing: 0) {
            NKRemoteBanner(BoopConfig.mediaURL(mission.photo), hue: hue, height: 136)
                .opacity(taken ? 1 : 0.45)
                .overlay(alignment: .topTrailing) {
                    if taken { check.padding(12).transition(.scale(scale: 0.6).combined(with: .opacity)) }
                }
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: PC.tileRadius, topTrailingRadius: PC.tileRadius,
                                                  style: .continuous))
            let line = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                           : AnyLayout(HStackLayout(alignment: .center, spacing: 10))
            line {
                Text(mission.exerciseName).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    .lineLimit(big ? 6 : 3)
                    .frame(maxWidth: .infinity, minHeight: big ? nil : 44, alignment: .leading)
                HStack(spacing: 6) {
                    PCSymbol(PEleje.symbol(mission.kind), size: PEleje.markSize(mission.kind, 22)).frame(width: 28)
                    Text(mission.kind.hungarian).font(PCFont.label)
                        .foregroundStyle(record ? PEleje.goldText : PEleje.hue.text)
                        .fixedSize(horizontal: !big, vertical: true)
                }
            }
            .padding(.horizontal, 16).padding(.top, 14)
            .opacity(taken ? 1 : 0.6)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(mission.exerciseName), \(mission.kind.hungarian), \(taken ? "vállalva" : "elengedve")")
            Spacer(minLength: 14)
            let row = big ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
            row {
                PElejeCapsule(title: "Miért ez?", filled: false, action: onWhy)
                    .accessibilityLabel("Miért ez? \(mission.exerciseName)")
                PElejeCapsule(title: taken ? "Elengedem" : "Vállalom", filled: !taken, action: onToggle)
                    .disabled(locked).opacity(locked ? 0.5 : 1)
                    .accessibilityLabel(taken ? "Elengedem: \(target)" : "Vállalom: \(target)")
            }
            .padding(.horizontal, 12).padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background { PCRaised(radius: PC.tileRadius) }
        .overlay {
            RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous)
                .strokeBorder(taken ? accent.opacity(0.85) : .clear, lineWidth: 1.5)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(mission.exerciseName), \(target)")
    }

    /// „Vállalva": a filled round check that stays readable on any photo.
    private var check: some View {
        Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
            .frame(width: 34, height: 34)
            .background { Circle().fill(record ? PEleje.gold : PEleje.hue.strong) }
            .overlay { Circle().strokeBorder(.white.opacity(0.9), lineWidth: 2) }
            .shadow(color: .black.opacity(0.3), radius: 5, y: 2)
            .accessibilityHidden(true)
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

/// „Miért ez?": what moved the exercise, last time and today side by side, and the reason in sentences.
struct PElejeWhySheet: View {
    let mission: TrainMission
    let onClose: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At the accessibility sizes „Rekordkísérlet" would break inside the word as a title: there it stands with the name.
        let big = typeSize.isAccessibilitySize
        let why = PElejeWhy(mission)
        let tint = mission.kind == .record ? PEleje.goldText : PEleje.hue.text
        return PCSheetPage(big ? "Miért ez?" : mission.kind.hungarian, scene: "rekord", onClose: onClose) {
            Text(big ? "\(mission.kind.hungarian) · \(mission.exerciseName)" : mission.exerciseName).font(PCFont.bodyStrong).foregroundStyle(tint)
            PElejeStep(why: why, color: tint)
            Text(why.text).font(PCFont.body).foregroundStyle(PC.ink).lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background { PCRaised(radius: PC.wellRadius) }
            PCSheetNote("A számok a korábbi edzéseidből jönnek.")
        }
        .environment(\.pcSkin, .edzes)
        .pcSheetStyle([.medium, .large])
    }
}
