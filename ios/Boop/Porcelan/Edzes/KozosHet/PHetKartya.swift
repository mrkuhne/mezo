import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the shared week on the Edzés tab (spec §5.1): „A heti terv" with gym and sport in it, and the
// sport's card on the day deck.

/// What the Edzés tab needs of the shared week, and where its cards lead.
struct HetKozos {
    /// nil = the sport week has not arrived: the week card then stands with the gym alone, without a made-up zero.
    var days: [HetNap]?
    var openSession: (HetAlkalom) -> Void = { _ in }
    var log: (HetAlkalom) -> Void = { _ in }
    var openPlan: () -> Void = {}
    var openLoad: () -> Void = {}
    var openMuscles: () -> Void = {}
    var openHistory: () -> Void = {}
}

struct PHetKartya: View {
    let days: [HetNap]
    @Binding var open: Bool
    /// The day comes up on the deck, turned to the tapped session (nil = a rest day).
    let onPick: (String, HetAlkalom?) -> Void
    let onPlan: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        PCTile(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    withAnimation(reduceMotion ? PCMotion.fade : PCMotion.component) { open.toggle() }
                } label: {
                    VStack(alignment: .leading, spacing: 18) {
                        PCCardHead(fallback: "calendar", hue: PEdzes.gym, name: "A heti terv", end: .symbol(open ? "chevron.up" : "chevron.down"))
                        value
                        if !open {
                            VStack(alignment: .leading, spacing: 14) { marks; HetKulcs() }.transition(.opacity)
                        }
                    }
                    .padding(.horizontal, PCCalm.rowInset).padding(.top, PCCalm.padding).padding(.bottom, open ? 8 : 18)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("A heti terv, \(valueSpoken)")
                .accessibilityValue(open ? "" : days.map(\.spoken).joined(separator: ". "))
                .accessibilityHint(open ? "Összecsukja a hetet" : "Megnyitja a hetet, naponként")
                .accessibilityAddTraits([.isButton, .isHeader])
                if open {
                    VStack(alignment: .leading, spacing: 0) { ForEach(days) { day($0) } }
                        .padding(.bottom, 14)
                        .transition(.opacity)
                }
                PCQuietButton(title: "Heti rend beállítása", chevron: true, action: onPlan)
                    .accessibilityHint("Mikor sportolsz és mikor kondizol minden héten")
                    .padding(.horizontal, PCCalm.rowInset).padding(.bottom, PCCalm.padding)
            }
        }
    }

    private var valueSpoken: String {
        let c = hetCount(days)
        return c.planned == 0 ? "ezen a héten nincs semmi tervben" : "\(c.done) kész a \(c.planned) alkalomból"
    }

    @ViewBuilder private var value: some View {
        let c = hetCount(days)
        if c.planned == 0 {
            Text("Ezen a héten nincs semmi tervben.").font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
        } else {
            let line = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                                                    : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
            line {
                Text("\(c.done) / \(c.planned)").font(PCFont.number(34, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                Text("alkalom kész").font(PCFont.body).foregroundStyle(PC.ink2)
            }
        }
    }

    // MARK: Closed: the seven days, gym above sport

    private var marks: some View {
        HStack(spacing: 4) {
            ForEach(days) { d in
                VStack(spacing: 7) {
                    Text(hetDayLetters[d.index]).font(.system(.subheadline, design: .rounded).weight(d.isToday ? .bold : .medium))
                        .foregroundStyle(d.isToday ? PC.ink : PC.ink2).lineLimit(1).minimumScaleFactor(0.6)
                    HetMark(state: d.mark(gym: true), gym: true)
                    HetMark(state: d.mark(gym: false), gym: false)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 8)
                .background { if d.isToday { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white.opacity(0.10)) } }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    // MARK: Open: every day with its sessions in time order

    private func day(_ d: HetNap) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(d.isToday ? "\(d.name), ma" : d.name).font(PCCalm.state).foregroundStyle(d.isToday ? PC.ink : PC.ink2)
                .padding(.horizontal, PCCalm.rowInset).padding(.top, 14).padding(.bottom, 2)
                .accessibilityAddTraits(.isHeader)
            if d.items.isEmpty {
                Button { onPick(d.date, nil) } label: {
                    Text("Pihenőnap").font(PCFont.body).foregroundStyle(PC.ink3)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .padding(.horizontal, PCCalm.rowInset).contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityLabel("\(d.name), pihenőnap")
            }
            ForEach(d.items) { i in
                Button { onPick(d.date, i) } label: { row(i) }
                    .buttonStyle(PCPress())
                    .accessibilityElement(children: .ignore).accessibilityLabel("\(d.name), \(i.spoken)")
                    .accessibilityHint("Megmutatja a napot").accessibilityAddTraits(.isButton)
            }
        }
    }

    private func row(_ i: HetAlkalom) -> some View {
        HStack(spacing: 12) {
            PCLeadIcon(fallback: i.symbol, hue: i.hue, size: 22)
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 2) { name(i); clock(i) }
                Spacer(minLength: 8)
            } else {
                name(i)
                Spacer(minLength: 8)
                clock(i)
            }
            HetMark(state: i.state, gym: i.gym)
        }
        .padding(.horizontal, PCCalm.rowInset).padding(.vertical, 6).frame(minHeight: 46)
        .contentShape(Rectangle())
    }
    private func name(_ i: HetAlkalom) -> some View {
        Text(i.name).font(PCFont.bodyStrong).foregroundStyle(i.state == .skipped || i.state == .missed ? PC.ink2 : PC.ink)
            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
    }
    @ViewBuilder private func clock(_ i: HetAlkalom) -> some View {
        if i.state == .skipped { Text("Kihagyva").font(PCFont.body).foregroundStyle(PC.ink2) }
        else if let t = i.time { Text(hetClock(t)).font(PCFont.body).monospacedDigit().foregroundStyle(PC.ink2) }
    }
}

/// One session's mark: done is filled with a check, planned an open ring, missed a cross, skipped a dash; the gym rose,
/// the sport blue. Nothing that day = a small dot, so the seven columns keep their rows.
struct HetMark: View {
    let state: HetAlkalom.State?
    let gym: Bool
    var size: CGFloat = 24
    var body: some View {
        let c = (gym ? PEdzes.gym : PEdzes.sport)
        ZStack {
            switch state {
            case .done, .recorded:
                Circle().fill(c.strong)
                Image(systemName: "checkmark").font(.system(size: size * 0.46, weight: .heavy)).foregroundStyle(.white)
            case .planned:
                Circle().strokeBorder(c.strong, lineWidth: 2)
            case .missed:
                Circle().strokeBorder(PC.ink3.opacity(0.6), lineWidth: 1.5)
                Image(systemName: "xmark").font(.system(size: size * 0.38, weight: .bold)).foregroundStyle(PC.ink3)
            case .skipped:
                Circle().strokeBorder(PC.ink3.opacity(0.6), lineWidth: 1.5)
                Image(systemName: "minus").font(.system(size: size * 0.42, weight: .bold)).foregroundStyle(PC.ink3)
            case nil:
                Circle().fill(PC.ink3.opacity(0.35)).frame(width: 5, height: 5)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
