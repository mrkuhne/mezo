#if DEBUG
import SwiftUI
import BoopCore
import BoopDesign

/// THROWAWAY simulator spike (mezo-r36n9.326): the day's movement page — a shared summary with cross effects, then
/// one block per workout (gym from Huawei: no heart data; a run from an Apple Watch: full heart data). Invented
/// numbers only. Launch with `-previewNapiMozgas YES`. Not for merge.
struct NapiMozgasSpike: View {
    @State private var openGym = true
    @State private var openRun = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                hero
                summary
                crossEffects
                gymBlock
                runBlock
                Text("A pulzusos részek csak akkor jelennek meg, ha az órád küld pulzust.")
                    .font(.footnote).foregroundStyle(VK.ink3).multilineTextAlignment(.center)
                    .padding(.horizontal, 24).padding(.top, 4)
            }
            .padding(.horizontal, 20).padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .background(VK.ground.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    // MARK: Hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "chevron.left").font(.headline).foregroundStyle(VK.ink)
                    .frame(width: 44, height: 44).background(Circle().fill(.white.opacity(0.12)))
                VStack(alignment: .leading, spacing: 0) {
                    Text("Aznapi mozgás").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                    Text("december 8., hétfő").font(.subheadline).foregroundStyle(VK.ink2)
                }
                Spacer()
            }
            HStack(spacing: 6) {
                ForEach(Array(["H 8", "K 9", "Sze 10", "Cs 11", "P 12", "Szo 13", "V 14"].enumerated()), id: \.offset) { i, d in
                    let parts = d.split(separator: " ")
                    VStack(spacing: 4) {
                        Text(parts[0]).font(.caption).foregroundStyle(VK.ink3)
                        Text(parts[1]).font(.headline).foregroundStyle(i == 0 ? VK.ink : VK.ink2)
                        Circle().fill(i == 0 || i == 2 ? VK.terheles : .white.opacity(0.15)).frame(width: 6, height: 6)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 16).fill(.white.opacity(i == 0 ? 0.14 : 0)))
                }
            }
            HStack(alignment: .bottom, spacing: 22) {
                stat("2 ó 18 p", "mozgás")
                stat("1010", "kcal égetés", icon: burnedEnergyArt)
                stat("2", "edzés")
            }
            .padding(.top, 6)
        }
        .padding(.horizontal, 20).padding(.top, 60).padding(.bottom, 26)
        .background { VKHeroPanel(tone: .terheles) }
        .padding(.horizontal, -20)
    }

    private func stat(_ v: String, _ t: String, icon: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                if let icon { Image(icon).resizable().scaledToFit().frame(width: 20, height: 20) }
                Text(v).font(.system(.title, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink)
            }
            Text(t).font(.footnote).foregroundStyle(VK.ink2)
        }
    }

    // MARK: Összesítő

    private var summary: some View {
        VKGlassCard {
            VStack(alignment: .leading, spacing: 16) {
                head("chart.bar.fill", "Összesítő")
                VStack(alignment: .leading, spacing: 10) {
                    loadRow("Izomterhelés", level: 0.72, word: "erős", color: VK.terheles)
                    loadRow("Szívterhelés", level: 0.48, word: "közepes", color: VK.alvas)
                    Text("Izom: szettek × ismétlés × súly. Szív: a futás pulzusából; az edzőteremhez a Huawei nem küld pulzust.")
                        .font(.caption).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                }
                HStack(alignment: .center, spacing: 16) {
                    NKBodyMap([NKBodyHeat(muscle: "lats", level: 0.9), NKBodyHeat(muscle: "biceps", level: 0.8),
                               NKBodyHeat(muscle: "traps", level: 0.5), NKBodyHeat(muscle: "quads", level: 0.45),
                               NKBodyHeat(muscle: "calves", level: 0.4), NKBodyHeat(muscle: "hamstring", level: 0.35)],
                              hue: .mozgas, views: .both)
                        .frame(height: 170)
                    VStack(alignment: .leading, spacing: 9) {
                        muscleLine("Hát", 9, 0.9)
                        muscleLine("Bicepsz", 6, 0.8)
                        muscleLine("Csuklyás", 3, 0.5)
                        muscleLine("Comb (futás)", nil, 0.45)
                        muscleLine("Vádli (futás)", nil, 0.4)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func loadRow(_ t: String, level: Double, word: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(t).font(.subheadline.weight(.medium)).foregroundStyle(VK.ink)
                Spacer()
                Text(word).font(.subheadline).foregroundStyle(VK.ink2)
            }
            HStack(spacing: 3) {
                ForEach(0..<24, id: \.self) { i in
                    Capsule().fill(Double(i) / 24 < level ? color : VK.track).frame(height: 16)
                        .shadow(color: Double(i) / 24 < level ? color.opacity(0.5) : .clear, radius: 4)
                }
            }
        }
    }

    private func muscleLine(_ n: String, _ sets: Int?, _ level: Double) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(n).font(.footnote).foregroundStyle(VK.ink)
                Spacer()
                Text(sets.map { "\($0) szett" } ?? "futás").font(.caption).foregroundStyle(VK.ink3)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(VK.track)
                    Capsule().fill(LinearGradient(colors: [VK.terheles2, VK.terheles], startPoint: .leading, endPoint: .trailing))
                        .frame(width: g.size.width * level)
                }
            }
            .frame(height: 6)
        }
    }

    // MARK: Kereszthatások

    private var crossEffects: some View {
        VKGlassCard {
            VStack(alignment: .leading, spacing: 14) {
                head("arrow.triangle.branch", "Kereszthatások")
                effect(icon: DayMacro.kcal.art, title: "Evés és égetés",
                       text: "Evett 2420 · égetett 1010 → +1410 kcal. Izomépítéshez jó nap: a fehérje 162 g.")
                effect(icon: "kaja-protein", title: "Fehérje a hátnak",
                       text: "A két edzés után 30–40 g fehérje vacsorára segít a regenerációban.")
                effect(symbol: "bed.double.fill", hue: VK.alvas, title: "Ma este",
                       text: "Két edzés egy napon: feküdj le 22:30 körül, hogy holnapra visszatöltődj.")
                effect(symbol: "arrow.clockwise", hue: VK.better, title: "Holnapra",
                       text: "A hát és a bicepsz pihenjen 48 órát. A lábad bírja: holnap jöhet láb vagy könnyű kardió.")
            }
        }
    }

    private func effect(icon: String? = nil, symbol: String? = nil, hue: Color = VK.terheles, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Group {
                if let icon { Image(icon).resizable().scaledToFit() }
                else if let symbol { edzesIcon(symbol, hue: hue, size: 22) }
            }
            .frame(width: 30, height: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Text(text).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Edzőterem block (Huawei: no heart data)

    private var gymBlock: some View {
        VKGlassCard {
            VStack(alignment: .leading, spacing: 16) {
                Button { withAnimation(.snappy) { openGym.toggle() } } label: {
                    HStack(spacing: 12) {
                        edzesIcon("dumbbell.fill", hue: VK.terheles, size: 26).frame(width: 40, height: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("EDZŐTEREM · 20:31–21:57").font(.caption.weight(.bold)).foregroundStyle(VK.terheles2)
                            Text("Hát–bicepsz").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                        }
                        Spacer()
                        Image(systemName: openGym ? "chevron.up" : "chevron.down").foregroundStyle(VK.ink3)
                    }
                }
                .buttonStyle(.plain)
                HStack {
                    StarRow(stars: 4, size: 22)
                    Spacer()
                    Text("Jó edzés, a terv 92%-a").font(.footnote).foregroundStyle(VK.ink2)
                }
                grid([("1:26:19", "aktív idő"), ("1:26:20", "teljes idő"), ("360 kcal", "Huawei mérte"), ("8,4 t", "megmozgatott súly")])
                if openGym {
                    chips
                    compareCard
                    effort
                    exercises
                    Label("A Huawei ehhez az edzéshez nem küld pulzust.", systemImage: "heart.slash")
                        .font(.caption).foregroundStyle(VK.ink3)
                }
            }
        }
    }

    private func grid(_ items: [(String, String)]) -> some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 14) {
            ForEach(items, id: \.1) { v, t in
                VStack(alignment: .leading, spacing: 2) {
                    Text(v).font(.system(.title2, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(VK.ink)
                    Text(t).font(.caption).foregroundStyle(VK.ink3)
                }
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(.white.opacity(0.06)))
    }

    private var chips: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("ÚJ CSÚCSOK").font(.caption.weight(.bold)).foregroundStyle(VK.ink3)
            HStack(spacing: 8) {
                chip("Húzódzkodás", "+2,5 kg")
                chip("Evezés", "12 ismétlés")
            }
        }
    }

    private func chip(_ t: String, _ v: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "trophy.fill").font(.caption).foregroundStyle(Color(red: 1, green: 0.75, blue: 0.3))
            Text(t).font(.footnote.weight(.medium)).foregroundStyle(VK.ink)
            Text(v).font(.footnote).foregroundStyle(VK.ink2)
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background(Capsule().fill(Color(red: 1, green: 0.75, blue: 0.3).opacity(0.14)))
    }

    private var compareCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("A LEGUTÓBBI HÁT–BICEPSZ ÓTA (dec. 1.)").font(.caption.weight(.bold)).foregroundStyle(VK.ink3)
            HStack(spacing: 18) {
                delta("Súly", "+6%", up: true)
                delta("Ismétlés", "+4", up: true)
                delta("Idő", "−8 p", up: true)
            }
        }
    }

    private func delta(_ t: String, _ v: String, up: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(v).font(.headline).foregroundStyle(up ? VK.better : VK.worse)
            Text(t).font(.caption).foregroundStyle(VK.ink3)
        }
    }

    private var effort: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().stroke(VK.track, lineWidth: 6)
                Circle().trim(from: 0, to: 0.8).stroke(VK.terheles, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("8").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
            }
            .frame(width: 54, height: 54)
            VStack(alignment: .leading, spacing: 2) {
                Text("Mennyire volt kemény: 8 / 10").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Text("A hagyott ismétlésekből (átlag 2) és a visszajelzéseidből: jó pumpa, ízület rendben.")
                    .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var exercises: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("GYAKORLATOK").font(.caption.weight(.bold)).foregroundStyle(VK.ink3)
            exercise("Húzódzkodás", ["+10 kg × 8", "+10 kg × 7", "+7,5 kg × 8"], pr: true)
            exercise("Döntött törzsű evezés", ["70 kg × 12", "70 kg × 10", "65 kg × 10"], pr: true)
            exercise("Lehúzás", ["60 kg × 12", "60 kg × 11", "55 kg × 12"])
            exercise("Bicepsz rúddal", ["35 kg × 10", "35 kg × 9", "30 kg × 12"])
        }
    }

    private func exercise(_ n: String, _ sets: [String], pr: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text(n).font(.subheadline.weight(.medium)).foregroundStyle(VK.ink)
                if pr { Image(systemName: "trophy.fill").font(.caption2).foregroundStyle(Color(red: 1, green: 0.75, blue: 0.3)) }
            }
            HStack(spacing: 6) {
                ForEach(sets, id: \.self) { s in
                    Text(s).font(.caption).monospacedDigit().foregroundStyle(VK.ink2)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Capsule().fill(.white.opacity(0.07)))
                }
            }
        }
    }

    // MARK: Futás block (Apple Watch: full heart data)

    private var runBlock: some View {
        VKGlassCard {
            VStack(alignment: .leading, spacing: 16) {
                Button { withAnimation(.snappy) { openRun.toggle() } } label: {
                    HStack(spacing: 12) {
                        edzesIcon("figure.run", hue: VK.alvas, size: 26).frame(width: 40, height: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("FUTÁS · 07:10–08:02")
                                .font(.caption.weight(.bold)).foregroundStyle(VK.alvas2)
                            Text("Könnyű kör").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                        }
                        Spacer()
                        Image(systemName: openRun ? "chevron.up" : "chevron.down").foregroundStyle(VK.ink3)
                    }
                }
                .buttonStyle(.plain)
                grid([("7,2 km", "táv"), ("7:13 /km", "tempó"), ("650 kcal", "Apple Watch mérte"), ("142 / 171", "átlag / csúcspulzus")])
                if openRun {
                    hrChart
                    zones
                    recovery
                }
            }
        }
    }

    private var hrChart: some View {
        let points: [Double] = [98, 112, 128, 136, 141, 145, 139, 148, 152, 147, 150, 158, 166, 171, 160, 149, 142, 135, 120, 108]
        return VStack(alignment: .leading, spacing: 8) {
            Text("PULZUS").font(.caption.weight(.bold)).foregroundStyle(VK.ink3)
            GeometryReader { g in
                let lo = 90.0, hi = 180.0
                let y = { (v: Double) in g.size.height * (1 - (v - lo) / (hi - lo)) }
                ZStack {
                    ForEach([98.0, 117, 137, 156, 176], id: \.self) { z in
                        Path { p in p.move(to: .init(x: 0, y: y(z))); p.addLine(to: .init(x: g.size.width, y: y(z))) }
                            .stroke(.white.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    }
                    Path { p in
                        for (i, v) in points.enumerated() {
                            let pt = CGPoint(x: g.size.width * Double(i) / Double(points.count - 1), y: y(v))
                            i == 0 ? p.move(to: pt) : p.addLine(to: pt)
                        }
                    }
                    .stroke(LinearGradient(colors: [VK.alvas, VK.terheles, VK.worse], startPoint: .bottom, endPoint: .top),
                            style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .shadow(color: VK.terheles.opacity(0.5), radius: 6)
                }
            }
            .frame(height: 120)
            HStack { Text("07:10"); Spacer(); Text("07:36"); Spacer(); Text("08:02") }
                .font(.caption2).foregroundStyle(VK.ink3)
        }
    }

    private var zones: some View {
        let rows: [(String, Double, String, Color)] = [
            ("5 · csúcs", 0.04, "2 p", VK.worse), ("4 · kemény", 0.18, "9 p", VK.terheles),
            ("3 · tempó", 0.41, "21 p", VK.terheles2), ("2 · könnyű", 0.29, "15 p", VK.better),
            ("1 · bemelegítés", 0.08, "5 p", VK.alvas2),
        ]
        return VStack(alignment: .leading, spacing: 8) {
            Text("PULZUSZÓNÁK").font(.caption.weight(.bold)).foregroundStyle(VK.ink3)
            ForEach(rows, id: \.0) { n, share, t, c in
                HStack(spacing: 10) {
                    Text(n).font(.caption).foregroundStyle(VK.ink2).frame(width: 104, alignment: .leading)
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(VK.track)
                            Capsule().fill(c).frame(width: max(6, g.size.width * share / 0.41))
                        }
                    }
                    .frame(height: 8)
                    Text(t).font(.caption).monospacedDigit().foregroundStyle(VK.ink).frame(width: 36, alignment: .trailing)
                }
            }
        }
    }

    private var recovery: some View {
        HStack(spacing: 14) {
            edzesIcon("heart.fill", hue: VK.worse, size: 22).frame(width: 30, height: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text("Pulzus-visszaállás: −34 / perc").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Text("Kiváló: a szíved gyorsan megnyugszik a terhelés után.").font(.footnote).foregroundStyle(VK.ink2)
            }
        }
    }

    private func head(_ symbol: String, _ title: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).font(.subheadline).foregroundStyle(VK.ink3)
            Text(title).font(.headline).foregroundStyle(VK.ink)
        }
    }
}
#endif
