import SwiftUI
import BoopDesign

// SPIKE (throwaway, spike/boop-naplo-hero): the Napló's full-width „Mai négy" scene and the day's average carousel.
// Demo data only — the real build lands in mezo-r36n9.340's Task 11.

struct NaploSpikeMoment: Identifiable {
    enum State { case done(time: String, energy: Int), missed, now, upcoming(from: String) }
    let id: String
    let title: String
    let art: String
    let state: State
}

struct NaploSpikeAverage: Identifiable {
    let id: String
    let title: String
    let art: String
    let hue: Color
    let hue2: Color
    let dial: VKHue
    let values: [Int?]          // Reggel, Délben, Délután, Este
    let week: Double
    let higherIsWorse: Bool
}

enum NaploSpikeData {
    static let moments: [NaploSpikeMoment] = [
        .init(id: "reggel", title: "Reggel", art: "kaja-ikon-morning", state: .done(time: "7:40", energy: 6)),
        .init(id: "delben", title: "Délben", art: "kaja-ikon-checkin", state: .done(time: "12:35", energy: 7)),
        .init(id: "delutan", title: "Délután", art: "kaja-ikon-recovery", state: .now),
        .init(id: "este", title: "Este", art: "kaja-ikon-evening", state: .upcoming(from: "20:00")),
    ]
    static let averages: [NaploSpikeAverage] = [
        .init(id: "energy", title: "Energia", art: "kaja-ikon-load", hue: VK.terheles, hue2: VK.terheles2, dial: .terheles,
              values: [6, 7, nil, nil], week: 5.8, higherIsWorse: false),
        .init(id: "mood", title: "Hangulat", art: "kaja-ikon-react-good", hue: VK.regen, hue2: VK.regen2, dial: .regeneracio,
              values: [7, 8, nil, nil], week: 7.1, higherIsWorse: false),
        .init(id: "stress", title: "Feszültség", art: "kaja-ikon-hrv", hue: VK.worse, hue2: VK.terheles2, dial: .terheles,
              values: [4, 6, nil, nil], week: 4.2, higherIsWorse: true),
        .init(id: "body", title: "Test", art: "kaja-ikon-yoga", hue: VK.alvas, hue2: VK.alvas2, dial: .alvas,
              values: [6, 6, nil, nil], week: 6.4, higherIsWorse: false),
    ]
}

/// The full-width scene: where the day's four check-ins stand, the open one at hand.
struct NaploFourScene: View {
    let moments: [NaploSpikeMoment]
    let onFill: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var done: Int { moments.filter { if case .done = $0.state { true } else { false } }.count }
    private var open: NaploSpikeMoment? { moments.first { if case .now = $0.state { true } else { false } } }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VKEyebrow("Mai négy bejelentkezés", VK.terheles2)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(done)").font(.system(size: 72, weight: .semibold, design: .rounded)).foregroundStyle(VK.ink)
                    Text("/ 4 kész").font(.title2.weight(.medium)).foregroundStyle(VK.ink2)
                }
                if let open {
                    Text("A \(open.title.lowercased())i bejelentkezés most nyitva")
                        .font(.system(.title3, design: .serif).weight(.semibold)).foregroundStyle(VK.ink)
                        .padding(.trailing, 120)
                }
            }

            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
            layout {
                ForEach(moments) { m in momentView(m) }
            }

            if let open {
                Button(action: onFill) {
                    Label("Most kitöltöm · \(open.title)", systemImage: "arrow.right")
                        .font(.headline).foregroundStyle(VK.onHue)
                        .frame(maxWidth: .infinity, minHeight: 54).background(.white, in: .capsule)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Elindítja a \(open.title.lowercased())i bejelentkezést")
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
    }

    @ViewBuilder private func momentView(_ m: NaploSpikeMoment) -> some View {
        let isNow: Bool = { if case .now = m.state { true } else { false } }()
        let isDone: Bool = { if case .done = m.state { true } else { false } }()
        VStack(spacing: 8) {
            ZStack {
                Circle().fill(isDone ? VK.terheles.opacity(0.30) : .black.opacity(0.22))
                if isNow {
                    Circle().strokeBorder(VK.terheles2, lineWidth: 3)
                        .shadow(color: VK.terheles2.opacity(0.8), radius: 10)
                } else if case .missed = m.state {
                    Circle().strokeBorder(VK.ink3, style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
                }
                Image(m.art).resizable().scaledToFit().padding(12)
                    .opacity(isDone || isNow ? 1 : 0.45)
                if isDone {
                    Image(systemName: "checkmark").font(.caption.weight(.heavy)).foregroundStyle(VK.onHue)
                        .frame(width: 24, height: 24).background(VK.better, in: .circle)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                }
            }
            .frame(width: 70, height: 70)
            Text(m.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
            Group {
                switch m.state {
                case .done(let t, let e): Text("\(t)\nenergia \(e)")
                case .missed: Text("kimaradt · Pótlom").foregroundStyle(VK.terheles2)
                case .now: Text("most").foregroundStyle(VK.terheles2)
                case .upcoming(let f): Text("\(f)-tól")
                }
            }
            .font(.caption).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// „A napod átlaga": one big page per answer — the day's average, the four moments as bars, against the week.
struct NaploAverageCarousel: View {
    let items: [NaploSpikeAverage]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VKSectionTitle("A napod átlaga").padding(.horizontal, 16)
            VKSceneCarousel(items: items, height: 320) { slide($0) }
                .padding(.horizontal, 16)
        }
    }

    private func slide(_ a: NaploSpikeAverage) -> some View {
        let got = a.values.compactMap { $0 }
        let avg = got.isEmpty ? nil : Double(got.reduce(0, +)) / Double(got.count)
        let diff = avg.map { $0 - a.week }
        let good = diff.map { a.higherIsWorse ? $0 <= 0 : $0 >= 0 } ?? true
        return VStack(alignment: .leading, spacing: 10) {
            Text(a.title.uppercased()).font(.caption.weight(.bold)).tracking(1.6).foregroundStyle(VK.ink)
                .padding(.horizontal, 10).padding(.vertical, 6).background(.black.opacity(0.28), in: .capsule)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(avg.map { fmt($0) } ?? "–").font(.system(size: 56, weight: .semibold, design: .rounded))
                    .foregroundStyle(VK.ink).monospacedDigit()
                Text("/ 10 · napi átlag").font(.title3).foregroundStyle(VK.ink2)
            }
            if let diff {
                Text(abs(diff) < 0.3 ? "mint a heti \(fmt(a.week))\u{2011}es átlagod"
                     : "\(diff > 0 ? "magasabb" : "alacsonyabb") a heti \(fmt(a.week))\u{2011}es átlagodnál")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(good ? VK.better : VK.worse)
                    .padding(.trailing, 110)
            }
            Spacer(minLength: 0)
            // the four check-ins as the app's small dials, each in its moment's own colour (owner round 3)
            HStack(spacing: 4) {
                ForEach(Array(zip(Self.moments, a.values).enumerated()), id: \.offset) { _, p in
                    VStack(spacing: 2) {
                        VKDialRing(value: p.1.map(Double.init), max: 10, word: nil, hue: p.0.hue, size: 72, endLabels: false,
                                   valueText: p.1.map(String.init) ?? "–", accessibilityName: p.0.title)
                        Text(p.0.title).font(.caption.weight(.semibold)).foregroundStyle(p.1 == nil ? VK.ink3 : VK.ink2)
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
                LinearGradient(colors: [a.hue.opacity(0.55), a.hue2.opacity(0.20), VK.ground.opacity(0.9)],
                               startPoint: .topTrailing, endPoint: .bottomLeading)
                Image(a.art).resizable().scaledToFit().frame(width: 150, height: 150)
                    .rotationEffect(.degrees(10)).shadow(color: a.hue.opacity(0.5), radius: 30)
                    .offset(x: 30, y: -10).accessibilityHidden(true)
            }
            .background(VK.ground)
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(VK.fg.opacity(0.10)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(a.title): napi átlag \(avg.map { fmt($0) } ?? "nincs")")
    }

    /// Each moment's own dial colour: sunrise, noon, late afternoon, evening.
    static let moments: [(title: String, hue: VKHue)] = [
        ("Reggel", VKHue(strong: Color(red: 0.98, green: 0.60, blue: 0.20), light: Color(red: 1.00, green: 0.82, blue: 0.45))),
        ("Délben", VKHue(strong: Color(red: 0.95, green: 0.78, blue: 0.15), light: Color(red: 1.00, green: 0.93, blue: 0.55))),
        ("Délután", VKHue(strong: Color(red: 0.95, green: 0.42, blue: 0.38), light: Color(red: 1.00, green: 0.70, blue: 0.62))),
        ("Este", .alvas),
    ]

    private func fmt(_ v: Double) -> String {
        let f = NumberFormatter(); f.locale = Locale(identifier: "hu_HU"); f.maximumFractionDigits = 1; f.minimumFractionDigits = 1
        return f.string(from: NSNumber(value: v)) ?? "\(v)"
    }
}
