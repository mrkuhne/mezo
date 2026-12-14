import SwiftUI
import BoopDesign

/// **Edzés's instruments in the Atrium** (mezo-r36n9.428): what do I train today? The day's session stands on one glass
/// slab in front of the window — its label, name, focus, the structured facts, the progress while it runs and the one
/// primary action (Indítás · Folytatom · Megnézem a mai eredményt), with the same quieter ways under it („Másik nap",
/// „Aznapi mozgás", „Mégis a mai napot csinálom"). A small glass button on the arch's shoulder opens „Mi van a
/// termemben". Model and actions are `EdzesFulView`'s; the block, free workouts, the week and the muscles follow on
/// the floor.
struct AtriumEdzesHero: View {
    let model: EdzesFulModel
    let actions: EdzesFulActions
    let width: CGFloat
    let archWidth: CGFloat

    private var today: EdzesFulToday { model.today }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                slab
                    .padding(.horizontal, AT.margin)
                    .padding(.bottom, 6)
            }
            Button(action: actions.openSettings) {
                Image(systemName: "slider.horizontal.3").font(.system(size: 17, weight: .regular)).foregroundStyle(AT.ink)
                    .frame(width: 50, height: 50)
                    .atSlab(Circle(), interactive: true)
                    .frame(width: 56, height: 56)
                    .contentShape(Circle())
            }
            .buttonStyle(ATPressStyle())
            .accessibilityLabel("Mi van a termemben")
            .padding(.top, 30)
            .padding(.trailing, max(AT.margin, (width - archWidth) / 2 - 34))
        }
    }

    @ViewBuilder private var slab: some View {
        VStack(alignment: .leading, spacing: 12) {
            if today.kind == .loading {
                ATBone(width: 90, height: 10); ATBone(width: 220, height: 26); ATBone(width: 140)
                ATBone(height: 46, radius: 23).padding(.top, 4)
            } else {
                HStack(alignment: .firstTextBaseline) {
                    Text(today.label).atLabel(hue)
                    Spacer(minLength: 8)
                    if let badge = today.badge { Text(badge).font(.caption).foregroundStyle(AT.ink3) }
                }
                Text(today.title).font(.atVoice(.title2)).foregroundStyle(AT.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let focus = today.focus {
                    Text(focus).font(.subheadline).foregroundStyle(AT.ink2)
                } else if let line = today.line {
                    Text(line).font(.subheadline).foregroundStyle(AT.ink2).fixedSize(horizontal: false, vertical: true)
                }
                if !today.facts.isEmpty {
                    HStack(spacing: 0) {
                        ForEach(today.facts) { f in
                            ATFigure(label: f.label, value: f.value, size: 20).frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                if let p = today.progress {
                    VStack(alignment: .leading, spacing: 4) {
                        ATLevel(fraction: p, hue: .terheles, height: 5)
                        Text("\(Int((p * 100).rounded()))% megvan").font(.footnote).foregroundStyle(AT.ink3)
                    }
                }
                primary
                quietWays
            }
        }
        .padding(18)
        .atSlab(radius: AT.slabRadius)
        .ageNote(model.ageText)
    }

    private var hue: Color {
        switch today.kind {
        case .sport: ATHue.jade.text
        case .rest: ATHue.dusk.text
        default: ATHue.terheles.text
        }
    }

    @ViewBuilder private var primary: some View {
        switch today.primary {
        // round 3 text diet: the action is its icon — play to start or go on, a medal for the result; words for VoiceOver
        case .start: HStack { Spacer(); ATIconButton("play.fill", label: "Indítás", on: true, size: 60, action: actions.start) }
        case .resume: HStack { Spacer(); ATIconButton("play.fill", label: "Folytatom", on: true, size: 60, action: actions.start) }
        case .result: HStack { Spacer(); ATIconButton("medal.fill", label: "Megnézem a mai eredményt", size: 60, action: actions.result) }
        case .none: EmptyView()
        }
    }

    @ViewBuilder private var quietWays: some View {
        let ways: [(String, () -> Void)] = [
            today.canPickOtherDay ? (today.primary == .none ? "Másik napot csinálok ma" : "Másik nap", actions.otherDay) : nil,
            today.movement ? ("Aznapi mozgás", actions.movement) : nil,
            today.canTakeToday ? ("Mégis a mai napot csinálom", actions.takeToday) : nil,
        ].compactMap { $0 }
        if !ways.isEmpty {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { ForEach(ways.indices, id: \.self) { i in quiet(ways[i]) } }
                VStack(alignment: .leading, spacing: 4) { ForEach(ways.indices, id: \.self) { i in quiet(ways[i]) } }
            }
        }
    }

    private func quiet(_ way: (String, () -> Void)) -> some View {
        ATButton(way.0, kind: .quiet, compact: true, action: way.1)
    }
}

private extension View {
    /// „Nincs net" age line under the slab when the day is read from the cache.
    @ViewBuilder func ageNote(_ text: String?) -> some View {
        if let text {
            VStack(alignment: .leading, spacing: 6) {
                self
                Text(text).font(.caption).foregroundStyle(AT.ink3).padding(.leading, 6)
            }
        } else { self }
    }
}

extension EdzesFulModel {
    /// The week strip's marks on Edzés: a done session filled, a planned one as a ring.
    var atriumMarks: [String: ATDayMark] {
        var marks: [String: ATDayMark] = [:]
        for d in week {
            if d.gym == .done || d.sport == .done { marks[d.date] = .done }
            else if d.gym == .planned || d.sport == .planned { marks[d.date] = .planned }
        }
        return marks
    }
}
