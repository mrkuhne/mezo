import SwiftUI
import BoopCore
import BoopDesign

// **Napló in the mist** — how I am and what happened. The blocks `NaploPage` composes in the Pára shell.

/// The one porcelain tile of Napló: the day's four check-ins — how many are done, each moment's state, the answers
/// of a done one in place, and the open one's button. Same rules and wording as `NaploFourScene`.
struct ParaNaploFour: View {
    let moments: [DayFour.Moment]
    let calendar: Calendar
    let checkIns: [LedgerCheckIn]
    let detail: (LedgerCheckIn) -> AnyView
    let onNow: (String) -> Void
    let onCatchUp: (String) -> Void
    var onNew: (() -> Void)? = nil
    @State private var selected: String?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduce

    private static let symbol: [String: String] = ["06:30": "sunrise", "10:00": "sun.max", "14:00": "sun.haze", "20:00": "moon.stars"]

    private var done: Int { moments.filter { if case .done = $0.state { true } else { false } }.count }
    private var open: DayFour.Moment? { moments.first { $0.state == .now } }

    var body: some View {
        PRTile(.porcelain) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .firstTextBaseline) {
                    PRValue("\(done)", unit: "/ 4", font: .prNumber)
                    Spacer(minLength: 8)
                    PRMiniDial(value: Double(done) / 4, hue: PR.teal, lineWidth: 4).frame(width: 64, height: 40)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("A nap négy bejelentkezéséből \(done) kész")
                .accessibilityAddTraits(.isHeader)
                let columns = typeSize.isAccessibilitySize
                    ? [GridItem(.flexible(), alignment: .top), GridItem(.flexible(), alignment: .top)]
                    : Array(repeating: GridItem(.flexible(), spacing: 4, alignment: .top), count: 4)
                LazyVGrid(columns: columns, alignment: .center, spacing: 14) { ForEach(moments) { moment($0) } }
                if let slot = selected, let c = checkIns.filter({ $0.slot == slot }).max(by: { $0.capturedAt < $1.capturedAt }) {
                    detail(c).environment(\.colorScheme, .dark)
                        .padding(12).background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(PR.onPorcelain))
                        .transition(.opacity)
                }
                if let open {
                    PRPill("Kitöltöm", icon: "arrow.right", wide: true) { onNow(open.slot) }
                        .accessibilityLabel("Most kitöltöm: \(open.title)")
                        .accessibilityHint("Elindítja a \(open.title.lowercased())i bejelentkezést, ami most nyitva van")
                } else if let onNew {
                    PRRoundButton("plus", label: "Új bejelentkezés", action: onNew)
                }
            }
        }
        .animation(reduce ? PRMotion.still : PRMotion.component, value: selected)
    }

    @ViewBuilder private func moment(_ m: DayFour.Moment) -> some View {
        let isNow = m.state == .now
        let isDone: Bool = { if case .done = m.state { true } else { false } }()
        VStack(spacing: 6) {
            ZStack {
                if isDone { Circle().fill(PR.onPorcelain) }
                else if isNow { Circle().strokeBorder(PR.teal, lineWidth: 2.5) }
                else if case .missed = m.state { Circle().strokeBorder(PR.onPorcelain3, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])) }
                else { Circle().fill(PR.onPorcelain.opacity(0.06)) }
                if selected == m.slot { Circle().strokeBorder(PR.teal, lineWidth: 2).padding(-5) }
                Image(systemName: isDone ? "checkmark" : (Self.symbol[m.slot] ?? "circle")).font(.system(size: isDone ? 16 : 19, weight: isDone ? .semibold : .regular))
                    .foregroundStyle(isDone ? Color.white : (isNow ? PR.teal : PR.onPorcelain3)).accessibilityHidden(true)
            }
            .frame(width: 54, height: 54)
            Text(m.title).font(.prLabel).prInk(1).lineLimit(1).minimumScaleFactor(0.8)
            switch m.state {
            case .done(let time, let energy):
                Text(naploTime(time, calendar: calendar)).font(.prCaption).prInk(3).multilineTextAlignment(.center)
                if let energy {
                    HStack(spacing: 2) {
                        Image(systemName: "bolt").font(.system(size: 10, weight: .medium))
                        Text("\(energy)").font(.prCaption).monospacedDigit()
                    }
                    .prInk(3)
                }
            case .missed(let catchUp):
                // the dashed ring says „kimaradt"; VoiceOver reads it in the moment's label
                if catchUp {
                    PRRoundButton("plus", label: "Pótlom: \(m.title)", size: 34) { onCatchUp(m.slot) }
                }
            case .now:
                EmptyView()   // the teal ring is „most"
            case .upcoming(let when):
                Text(when).font(.prCaption).prInk(3).multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { if isDone { selected = selected == m.slot ? nil : m.slot } }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(spoken(m))
        .accessibilityAddTraits(isDone ? .isButton : [])
        .accessibilityHint(isDone ? "Megmutatja a válaszaidat" : "")
        .accessibilityActions {
            if case .missed(catchUp: true) = m.state { Button("Pótlom") { onCatchUp(m.slot) } }
        }
    }

    private func spoken(_ m: DayFour.Moment) -> String {
        switch m.state {
        case .done(let time, let energy):
            "\(m.title): kész \(naploTime(time, calendar: calendar))-kor" + (energy.map { ", energia \($0)" } ?? "")
        case .missed(let catchUp): "\(m.title): kimaradt" + (catchUp ? ", pótolható" : "")
        case .now: "\(m.title): most kitölthető"
        case .upcoming(let when): "\(m.title): \(when)"
        }
    }
}

/// „A napod átlaga": the four answers side by side — the day's average against the week, and the four moments as
/// thin bars. They used to sit behind one another in a carousel; here all four are on screen at once.
struct ParaNaploAverages: View {
    let items: [NaploDayAverage]
    @Environment(\.dynamicTypeSize) private var typeSize

    private static let moments = ["Reggel", "Délben", "Délután", "Este"]

    var body: some View {
        if !items.isEmpty {
            PRSectionTitle("A napod átlaga")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: PR.gap, alignment: .top), count: typeSize.isAccessibilitySize ? 1 : 2),
                      spacing: PR.gap) {
                ForEach(items) { tile($0) }
            }
        }
    }

    private func tile(_ a: NaploDayAverage) -> some View {
        PRTile(.glass, padding: 16, stretch: true) {
            VStack(alignment: .leading, spacing: 8) {
                Text(a.title).font(.prLabel).foregroundStyle(PR.ink3)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    PRValue(a.day.map(naploOneDecimal) ?? "–", font: .prNumberSmall)
                    if let v = a.versusWeek, let d = a.day, let w = a.week {
                        let diff = d - w
                        HStack(spacing: 2) {
                            Image(systemName: abs(diff) < 0.3 ? "equal" : (diff > 0 ? "arrow.up.right" : "arrow.down.right"))
                                .font(.system(size: 11, weight: .bold))
                            if abs(diff) >= 0.3 { Text(naploOneDecimal(abs(diff))).font(.prCaption).monospacedDigit() }
                        }
                        .foregroundStyle(v.good ? PR.better : PR.worse)
                    }
                }
                Spacer(minLength: 2)
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(Array(zip(Self.moments, a.moments).enumerated()), id: \.offset) { _, p in
                        VStack(spacing: 4) {
                            ZStack(alignment: .bottom) {
                                Capsule().fill(.white.opacity(0.14)).frame(width: 5, height: 34)
                                if let v = p.1 { Capsule().fill(.white).frame(width: 5, height: max(34 * CGFloat(v) / 10, 4)) }
                            }
                            Text(p.1.map(String.init) ?? "–").font(.pr(11.5, .medium, relativeTo: .caption2)).monospacedDigit()
                                .foregroundStyle(p.1 == nil ? PR.ink3 : PR.ink)
                            Text(p.0.prefix(3)).font(.pr(10, .regular, relativeTo: .caption2)).foregroundStyle(PR.ink3).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(a))
    }

    private func spoken(_ a: NaploDayAverage) -> String {
        var parts = ["\(a.title): napi átlag \(a.day.map(naploOneDecimal) ?? "nincs") a tízből"]
        if let v = a.versusWeek { parts.append(v.text) }
        for (m, v) in zip(Self.moments, a.moments) { parts.append("\(m) \(v.map(String.init) ?? "nincs")") }
        return parts.joined(separator: ", ")
    }
}
