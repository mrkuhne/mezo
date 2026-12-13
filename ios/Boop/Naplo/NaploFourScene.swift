import SwiftUI
import BoopCore
import BoopDesign

/// „A nap négy bejelentkezése" — the Napló's hero pane (ATLAS Rosé): the four moments as four coins in a row (done: the
/// energy struck on a copper gauge coin with its time, tap → its answers under the pane; open: copper-rimmed; ahead:
/// quiet with when it opens; missed: dashed, *Pótlom* inside the 7-day window) and the open one's *Most kitöltöm* as
/// the page's one copper button. Past days read only. At accessibility sizes the coins wrap 2 × 2.
struct NaploFourScene: View {
    let moments: [DayFour.Moment]
    let calendar: Calendar
    let checkIns: [LedgerCheckIn]
    let detail: (LedgerCheckIn) -> AnyView
    let onNow: (String) -> Void
    let onCatchUp: (String) -> Void
    /// Today with the open moment already done: a fresh check-in overwrites it (nil on other days).
    var onNew: (() -> Void)? = nil
    @State private var selected: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    private static let symbols: [String: String] = [
        "06:30": "sunrise.fill", "10:00": "sun.max.fill", "14:00": "sun.haze.fill", "20:00": "moon.stars.fill",
    ]
    private static let coin: CGFloat = 56

    private var done: Int { moments.filter { if case .done = $0.state { true } else { false } }.count }
    private var open: DayFour.Moment? { moments.first { $0.state == .now } }
    private var selectedCheckIn: LedgerCheckIn? {
        guard let slot = selected else { return nil }
        return checkIns.filter { $0.slot == slot }.max(by: { $0.capturedAt < $1.capturedAt })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: RZ.Space.m) {
            hero
            if let c = selectedCheckIn { detail(c).transition(.opacity) }
        }
        .rzAnimation(RZMotion.component, value: selected)
    }

    private var hero: some View {
        let buttonTitle: String? = open.map { "Most kitöltöm · \($0.title)" } ?? (onNew != nil ? "Új bejelentkezés" : nil)
        return RZPhotoCard(photo: .naplo, eyebrow: "A NAP NÉGY BEJELENTKEZÉSE", title: "\(done) / 4 kész",
                    detail: open.map { "A \($0.title.lowercased())i bejelentkezés most nyitva" },
                    button: buttonTitle, buttonSymbol: open == nil ? "plus" : "arrow.right", height: 250,
                    action: { if let open { onNow(open.slot) } else { onNew?() } }) {
            VStack(spacing: 12) {
                let columns = typeSize.isAccessibilitySize
                    ? [GridItem(.flexible(), alignment: .top), GridItem(.flexible(), alignment: .top)]
                    : Array(repeating: GridItem(.flexible(), spacing: 4, alignment: .top), count: 4)
                LazyVGrid(columns: columns, alignment: .center, spacing: 14) {
                    ForEach(moments) { moment($0) }
                }
                if selectedCheckIn == nil, done > 0 {
                    Text("Koppints egy kész bejelentkezésre a válaszaidért.").font(.footnote).foregroundStyle(RZ.ink3)
                        .multilineTextAlignment(.center)
                }
            }
        }
    }

    @ViewBuilder private func moment(_ m: DayFour.Moment) -> some View {
        let isDone: Bool = { if case .done = m.state { true } else { false } }()
        VStack(spacing: 2) {
            if isDone {
                Button { selected = selected == m.slot ? nil : m.slot } label: { column(m) }
                    .buttonStyle(RZPress(scale: 0.96))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(a11y(m))
                    .accessibilityAddTraits(.isButton)
            } else {
                column(m)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(a11y(m))
            }
            if case .missed(let catchUp) = m.state, catchUp {
                Button { onCatchUp(m.slot) } label: {
                    Text("Pótlom").font(.caption.weight(.bold)).foregroundStyle(RZ.ink)
                        .padding(.horizontal, 12).padding(.vertical, 5)
                        .background(Capsule().fill(Color.vk(.white.opacity(0.16), light: .white))
                            .shadow(color: RZ.glassShadow.opacity(0.7), radius: 6, y: 3))
                        .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(RZPress())
                .accessibilityLabel("Pótlom, \(m.title)")
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func column(_ m: DayFour.Moment) -> some View {
        VStack(spacing: 6) {
            coin(m)
                .overlay {
                    if selected == m.slot { Circle().strokeBorder(RZ.copper, lineWidth: 2).padding(-3) }
                }
            Text(m.title).font(RZType.display(14, .semibold, relativeTo: .subheadline)).foregroundStyle(RZ.ink)
                .lineLimit(1).minimumScaleFactor(0.8)
            switch m.state {
            case .done(let time, let energy):
                VStack(spacing: 0) {
                    Text(naploTime(time, calendar: calendar)).font(.caption).monospacedDigit().foregroundStyle(RZ.ink2)
                    if energy != nil { Text("energia").font(.caption2).foregroundStyle(RZ.ink3) }
                }
            case .missed:
                Text("kimaradt").font(.caption).foregroundStyle(RZ.ink2)
            case .now:
                Text("most").font(.caption.weight(.semibold)).foregroundStyle(RZ.copperText)
            case .upcoming(let when):
                Text(when).font(.caption).foregroundStyle(RZ.ink2).multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    /// One family of coins: the same size, the same strike — done = cocoa with the energy struck in white serif,
    /// open = copper, missed = dashed pearl, ahead = quiet pearl.
    @ViewBuilder private func coin(_ m: DayFour.Moment) -> some View {
        let size = Self.coin
        let symbol = Self.symbols[m.slot] ?? "sun.max.fill"
        switch m.state {
        case .done(_, let energy):
            ZStack {
                Circle().fill(RZ.cocoa)
                Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0), .black.opacity(0.18)],
                                                     startPoint: .top, endPoint: .bottom), lineWidth: 1.5)
                Circle().strokeBorder(RZ.copperLight.opacity(0.5), lineWidth: 0.8).padding(5)
                Text(energy.map { "\($0)" } ?? "✓").font(RZType.number(26, relativeTo: .title2)).foregroundStyle(RZ.onMetal)
                    .minimumScaleFactor(0.7)
            }
            .frame(width: size, height: size)
            .shadow(color: RZ.glassShadow, radius: 8, y: 4)
        case .now:
            RZMedal(symbol, size: size - 10, style: .copper)
                .overlay(Circle().strokeBorder(RZ.copperLight, lineWidth: 2).padding(-5))
                .shadow(color: RZ.copper.opacity(0.55), radius: 10)
                .frame(width: size, height: size)
        case .missed:
            RZMedal(symbol, size: size - 10, style: .pearl).opacity(0.6)
                .overlay(Circle().strokeBorder(RZ.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])).padding(-4))
                .frame(width: size, height: size)
        case .upcoming:
            RZMedal(symbol, size: size - 10, style: .pearl).opacity(0.5)
                .frame(width: size, height: size)
        }
    }

    private func a11y(_ m: DayFour.Moment) -> String {
        switch m.state {
        case .done(let time, let energy):
            "\(m.title): kész \(naploTime(time, calendar: calendar))-kor" + (energy.map { ", energia \($0)" } ?? "")
        case .missed(let catchUp): "\(m.title): kimaradt" + (catchUp ? ", pótolható" : "")
        case .now: "\(m.title): most kitölthető"
        case .upcoming(let when): "\(m.title): \(when)"
        }
    }
}

/// „A napod átlaga": one tile per answer, all four visible (2 × 2; one column at accessibility sizes) — the day's
/// average against the week in words, and the four moments as a tiny four-step mark.
struct NaploAverageCarousel: View {
    let items: [NaploDayAverage]
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Each moment's name, in the order of `NaploDayAverage.moments`.
    static let moments = ["Reggel", "Délben", "Délután", "Este"]

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                RZSectionHead("A napod átlaga")
                let columns = typeSize.isAccessibilitySize
                    ? [GridItem(.flexible())]
                    : [GridItem(.flexible(), spacing: 12, alignment: .top), GridItem(.flexible(), spacing: 12, alignment: .top)]
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(items) { tile($0) }
                }
            }
        }
    }

    private func tile(_ a: NaploDayAverage) -> some View {
        VStack(spacing: 8) {
            Text(a.title).rzLabel(RZTone.naplo.accent)
            RZGaugeMedal(value: a.day.map { $0 / 10 }, text: a.day.map(naploOneDecimal) ?? "–",
                         hue: RZ.copper, hue2: RZ.copperLight, size: 84)
            Text("napi átlag · a 10-ből").font(.caption).foregroundStyle(RZ.ink2)
            if let v = a.versusWeek {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Image(systemName: Self.arrow(a)).font(.caption.weight(.bold)).accessibilityHidden(true)
                    Text(v.text).font(.footnote.weight(.semibold)).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(v.good ? RZ.good : RZ.alert)
            }
            Spacer(minLength: 0)
            steps(a)
        }
        .frame(maxWidth: .infinity, minHeight: 230, alignment: .top)
        .rzPane(padding: 14, radius: RZ.Radius.pane, lift: .raised)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y(a))
    }

    /// The comparison's direction as a glyph, so the meaning is never colour alone.
    private static func arrow(_ a: NaploDayAverage) -> String {
        guard let day = a.day, let week = a.week else { return "equal" }
        let diff = day - week
        if abs(diff) < 0.3 { return "equal" }
        return diff > 0 ? "arrow.up" : "arrow.down"
    }

    /// Reggel · Délben · Délután · Este: four small bars on a 0…10 scale, the number above, a dash when not given.
    private func steps(_ a: NaploDayAverage) -> some View {
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(Array(a.moments.enumerated()), id: \.offset) { _, v in
                VStack(spacing: 3) {
                    Text(v.map(String.init) ?? "–").font(.caption2.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(v == nil ? RZ.ink3 : RZ.ink2)
                    ZStack(alignment: .bottom) {
                        Capsule().fill(RZ.well).frame(height: 26)
                        if let v { Capsule().fill(RZ.copper).frame(height: max(4, 26 * CGFloat(v) / 10)) }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .frame(maxWidth: 120)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func a11y(_ a: NaploDayAverage) -> String {
        var parts = ["\(a.title): napi átlag \(a.day.map(naploOneDecimal) ?? "nincs")"]
        if let v = a.versusWeek { parts.append(v.text) }
        for (m, v) in zip(Self.moments, a.moments) { parts.append("\(m) \(v.map(String.init) ?? "nincs")") }
        return parts.joined(separator: ", ")
    }
}
