import SwiftUI
import BoopCore
import BoopDesign

// MARK: - The first days on the Ma page (delivery 2 of `mezo-r36n9.421.18`)
//
// A person who has just finished the first run lands on an almost empty Ma page. Two things lead them on: the three
// first steps (each opens the place where it is done, and ticks itself off), and the learning indicator (how many
// nights Atlas has seen of the 14 it needs for the first connection).

/// The first steps and which of them are done.
struct ElsoLepesek: Equatable {
    enum Step: String, CaseIterable, Sendable {
        case merleg, etkezes, checkin, zaras
        var title: String {
            switch self {
            case .merleg: "Első mérlegelés"
            case .etkezes: "Első étkezés"
            case .checkin: "Első check-in"
            case .zaras: "Esti zárás"
            }
        }
        var line: String {
            switch self {
            case .merleg: "Ebből számolom ki a napi kereted."
            case .etkezes: "Fotóval, hanggal vagy kézzel."
            case .checkin: "Négy koppintás: hogy vagy most."
            case .zaras: "Egy perc a nap végén."
            }
        }
        var symbol: String {
            switch self {
            case .merleg: "scalemass.fill"
            case .etkezes: "fork.knife"
            case .checkin: "heart.fill"
            case .zaras: "moon.fill"
            }
        }
    }
    /// The steps this person has (the weigh-in only for someone who skipped it in the first run).
    var steps: [Step]
    var done: Set<Step>

    var count: Int { steps.filter(done.contains).count }
    var finished: Bool { count == steps.count }

    #if DEBUG
    static let sample = ElsoLepesek(steps: [.etkezes, .checkin, .zaras], done: [.etkezes])
    #endif
}

/// The card: a short head with the count drawn, then one row a step.
struct PMaElsoLepesek: View {
    let state: ElsoLepesek
    let onOpen: (ElsoLepesek.Step) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                Text("Az első lépéseid").font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                HStack(spacing: 5) {
                    ForEach(Array(state.steps.enumerated()), id: \.offset) { _, s in
                        Capsule().fill(state.done.contains(s) ? PC.action : PC.well).frame(width: 18, height: 6)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel("\(state.count) kész a \(state.steps.count)-ből")
            }
            .padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 8)
            ForEach(Array(state.steps.enumerated()), id: \.offset) { i, step in
                if i > 0 { PCRule(inset: 70) }
                row(step)
            }
        }
        .padding(.bottom, 6)
        .background { PCRaised(radius: PC.tileRadius) }
    }

    private func row(_ step: ElsoLepesek.Step) -> some View {
        let done = state.done.contains(step)
        return Button { onOpen(step) } label: {
            HStack(spacing: 12) {
                PCGlyphSeat(step.symbol, hue: done ? .action : .neutral, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(step.title).font(PCFont.bodyStrong).foregroundStyle(done ? PC.ink2 : PC.ink)
                    if !done { Text(step.line).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true) }
                }
                Spacer(minLength: 8)
                if done {
                    Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(PC.onAction)
                        .frame(width: 24, height: 24).background(Circle().fill(PC.action)).accessibilityHidden(true)
                } else {
                    Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 8).frame(minHeight: 58).contentShape(Rectangle())
        }
        .buttonStyle(PCPress(tick: false))
        .disabled(done)
        .accessibilityLabel(done ? "\(step.title), kész" : step.title)
    }
}

/// The learning indicator of the empty Ma card: the nights seen, drawn against the 14 the first connection needs.
struct PMaTanulas: View {
    let nights: Int
    var needed = 14
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(min(nights, needed))").font(PCFont.number(30, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                Text("/ \(needed) éjszaka").font(PCFont.body).foregroundStyle(PC.ink2)
            }
            HStack(spacing: 4) {
                ForEach(0..<needed, id: \.self) { i in
                    Capsule().fill(i < nights ? PC.action : PC.ink3.opacity(0.18)).frame(height: 8)
                }
            }
            Text("A 14. éjszaka után mutatom az első összefüggést az alvásod és a napjaid között.")
                .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(nights) éjszakát láttam a 14-ből. A 14. éjszaka után mutatom az első összefüggést.")
    }
}
