import SwiftUI
import BoopCore
import BoopDesign

/// „Mai négy bejelentkezés" (owner spike rounds 1–3, decision #222, `mezo-r36n9.353`): the Napló's full-width scene —
/// how many of the day's four check-ins are done, the four moments with their drawings (done: time + energy, tap → its
/// answers; open: a glowing ring; ahead: when it opens; missed: dashed + *Pótlom* inside the 7-day window) and the open
/// one's big *Most kitöltöm*. Past days read only. At accessibility sizes the moments stack 2 × 2.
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

    private static let art: [String: String] = [
        "06:30": "kaja-ikon-morning", "10:00": "kaja-ikon-checkin", "14:00": "kaja-ikon-recovery", "20:00": "kaja-ikon-evening",
    ]

    private var done: Int { moments.filter { if case .done = $0.state { true } else { false } }.count }
    private var open: DayFour.Moment? { moments.first { $0.state == .now } }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VKEyebrow("A nap négy bejelentkezése", VK.terheles2)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(done)").font(.system(size: 72, weight: .semibold, design: .rounded)).foregroundStyle(VK.ink)
                    Text("/ 4 kész").font(.title2.weight(.medium)).foregroundStyle(VK.ink2)
                }
                .accessibilityElement(children: .combine)
                if let open {
                    Text("A \(open.title.lowercased())i bejelentkezés most nyitva")
                        .font(.system(.title3, design: .serif).weight(.semibold)).foregroundStyle(VK.ink)
                        .padding(.trailing, 120).fixedSize(horizontal: false, vertical: true)
                }
            }
            // The drawing sits top-right; keep the moments clear of it when there is no open-moment line.
            .frame(minHeight: 170, alignment: .topLeading)

            let columns = typeSize.isAccessibilitySize
                ? [GridItem(.flexible(), alignment: .top), GridItem(.flexible(), alignment: .top)]
                : Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .top), count: 4)
            LazyVGrid(columns: columns, alignment: .center, spacing: 14) {
                ForEach(moments) { moment($0) }
            }

            if let slot = selected, let c = checkIns.filter({ $0.slot == slot }).max(by: { $0.capturedAt < $1.capturedAt }) {
                detail(c).transition(.opacity)
            } else if done > 0 {
                Text("Koppints egy kész bejelentkezésre a válaszaidért.").font(.footnote).foregroundStyle(VK.ink3)
            }

            if let open {
                Button { onNow(open.slot) } label: {
                    Label("Most kitöltöm · \(open.title)", systemImage: "arrow.right")
                        .font(.headline).foregroundStyle(VK.onHue).multilineTextAlignment(.center)
                        .padding(.horizontal, 20).padding(.vertical, 12)
                        .frame(maxWidth: .infinity, minHeight: 54).background(.white, in: .capsule)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Elindítja a \(open.title.lowercased())i bejelentkezést")
            } else if let onNew {
                VKButton("Új bejelentkezés", primary: false, icon: "plus", action: onNew).fixedSize(horizontal: true, vertical: false)
            }
        }
        .padding(.horizontal, 22).padding(.top, 34).padding(.bottom, 40)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack(alignment: .topTrailing) {
                LinearGradient(colors: [VK.terheles.opacity(0.42), VK.alvas.opacity(0.22), VK.terheles.opacity(0.08)],
                               startPoint: .topTrailing, endPoint: .bottomLeading)
                Circle().fill(VK.terheles.opacity(0.28)).frame(width: 320).blur(radius: 80).offset(x: 90, y: 30)
                Image("kaja-ikon-checkin").resizable().scaledToFit().frame(width: 150, height: 150)
                    .rotationEffect(.degrees(-10)).offset(x: 14, y: 40).accessibilityHidden(true)
            }
            .vkSceneFade()
        }
        .animation(.easeInOut(duration: 0.25), value: selected)
    }

    @ViewBuilder private func moment(_ m: DayFour.Moment) -> some View {
        let isNow = m.state == .now
        let isDone: Bool = { if case .done = m.state { true } else { false } }()
        VStack(spacing: 8) {
            ZStack {
                Circle().fill(isDone ? VK.terheles.opacity(0.30) : .black.opacity(0.22))
                if isNow {
                    Circle().strokeBorder(VK.terheles2, lineWidth: 3).shadow(color: VK.terheles2.opacity(0.8), radius: 10)
                } else if case .missed = m.state {
                    Circle().strokeBorder(VK.ink3, style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
                }
                if selected == m.slot { Circle().strokeBorder(VK.fg.opacity(0.8), lineWidth: 1.5).padding(-4) }
                Image(Self.art[m.slot] ?? "kaja-ikon-checkin").resizable().scaledToFit().padding(12)
                    .opacity(isDone || isNow ? 1 : 0.45).accessibilityHidden(true)
                if isDone {
                    Image(systemName: "checkmark").font(.caption.weight(.heavy)).foregroundStyle(VK.onHue)
                        .frame(width: 24, height: 24).background(VK.better, in: .circle)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: 70, height: 70)
            Text(m.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
            switch m.state {
            case .done(let time, let energy):
                Text(naploTime(time, calendar: calendar) + (energy.map { "\nenergia \($0)" } ?? ""))
                    .font(.caption).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
            case .missed(let catchUp):
                Text("kimaradt").font(.caption).foregroundStyle(VK.ink2)
                if catchUp { pill("Pótlom") { onCatchUp(m.slot) } }
            case .now:
                Text("most").font(.caption.weight(.semibold)).foregroundStyle(VK.terheles2)
            case .upcoming(let when):
                Text(when).font(.caption).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { if isDone { selected = selected == m.slot ? nil : m.slot } }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(a11y(m))
        .accessibilityAddTraits(isDone ? .isButton : [])
    }

    private func pill(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.caption.weight(.bold)).foregroundStyle(VK.onHue)
                .padding(.horizontal, 12).frame(minHeight: 32).background(Capsule().fill(Color.white))
        }
        .buttonStyle(.plain)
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

/// „A napod átlaga": one page per answer — a drawing and the day's big average against the week on top, the four
/// moments as small dials in their own colours at the bottom (owner round 3). A bare carousel, never inside a card.
struct NaploAverageCarousel: View {
    let items: [NaploDayAverage]

    private static let look: [String: (art: String, hue: Color, hue2: Color)] = [
        "energy": ("kaja-ikon-load", VK.terheles, VK.terheles2), "mood": ("kaja-ikon-react-good", VK.regen, VK.regen2),
        "stress": ("kaja-ikon-hrv", VK.worse, VK.terheles2), "body": ("kaja-ikon-yoga", VK.alvas, VK.alvas2),
    ]
    /// Each moment's own dial colour: sunrise, noon, late afternoon, evening.
    static let moments: [(title: String, hue: VKHue)] = [
        ("Reggel", VKHue(strong: Color(red: 0.98, green: 0.60, blue: 0.20), light: Color(red: 1.00, green: 0.82, blue: 0.45))),
        ("Délben", VKHue(strong: Color(red: 0.95, green: 0.78, blue: 0.15), light: Color(red: 1.00, green: 0.93, blue: 0.55))),
        ("Délután", VKHue(strong: Color(red: 0.95, green: 0.42, blue: 0.38), light: Color(red: 1.00, green: 0.70, blue: 0.62))),
        ("Este", .alvas),
    ]

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                VKSectionTitle("A napod átlaga").padding(.horizontal, 16)
                VKSceneCarousel(items: items, height: 320) { slide($0) }
                    .padding(.horizontal, 16)
            }
        }
    }

    private func slide(_ a: NaploDayAverage) -> some View {
        let look = Self.look[a.id] ?? ("kaja-ikon-checkin", VK.regen, VK.regen2)
        return VStack(alignment: .leading, spacing: 10) {
            Text(a.title.uppercased()).font(.caption.weight(.bold)).tracking(1.6).foregroundStyle(VK.ink)
                .padding(.horizontal, 10).padding(.vertical, 6).background(.black.opacity(0.28), in: .capsule)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(a.day.map(naploOneDecimal) ?? "–").font(.system(size: 56, weight: .semibold, design: .rounded))
                    .foregroundStyle(VK.ink).monospacedDigit().minimumScaleFactor(0.7)
                Text("/ 10 · napi átlag").font(.title3).foregroundStyle(VK.ink2)
            }
            if let v = a.versusWeek {
                Text(v.text).font(.subheadline.weight(.semibold)).foregroundStyle(v.good ? VK.better : VK.worse)
                    .padding(.trailing, 110).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            HStack(spacing: 4) {
                ForEach(Array(zip(Self.moments, a.moments).enumerated()), id: \.offset) { _, p in
                    VStack(spacing: 2) {
                        VKDialRing(value: p.1.map(Double.init), max: 10, word: nil, hue: p.0.hue, size: 72, endLabels: false,
                                   valueText: p.1.map(String.init) ?? "–", accessibilityName: p.0.title)
                        Text(p.0.title).font(.caption.weight(.semibold)).foregroundStyle(p.1 == nil ? VK.ink3 : VK.ink2)
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .opacity(p.1 == nil ? 0.55 : 1)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            ZStack(alignment: .topTrailing) {
                LinearGradient(colors: [look.hue.opacity(0.55), look.hue2.opacity(0.20), VK.ground.opacity(0.9)],
                               startPoint: .topTrailing, endPoint: .bottomLeading)
                Image(look.art).resizable().scaledToFit().frame(width: 150, height: 150)
                    .rotationEffect(.degrees(10)).shadow(color: look.hue.opacity(0.5), radius: 30)
                    .offset(x: 30, y: -10).accessibilityHidden(true)
            }
            .background(VK.ground)
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(VK.fg.opacity(0.10)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y(a))
    }

    private func a11y(_ a: NaploDayAverage) -> String {
        var parts = ["\(a.title): napi átlag \(a.day.map(naploOneDecimal) ?? "nincs")"]
        if let v = a.versusWeek { parts.append(v.text) }
        for (m, v) in zip(Self.moments, a.moments) { parts.append("\(m.title) \(v.map(String.init) ?? "nincs")") }
        return parts.joined(separator: ", ")
    }
}
