import SwiftUI
import BoopDesign

// The diet-style step „Milyen arányokat szeretnél megcélozni?” (mezo-r36n9.339, approved spike 2026-12-10;
// the ring moved over the button and the cards lost their grams on 2026-12-23, owner, mezo-r36n9.421.62).

/// Wire key · name · one-line description · icon, in the order the cards show.
let rtStyles: [(key: String, name: String, line: String, art: String)] = [
    ("balanced", "Kiegyensúlyozott", "A legtöbb embernek; könnyű tartani.", "ikon-weight"),
    ("high_protein", "Magas fehérje", "Fogyás és izomépítés: jobban telít, izmot véd.", "ikon-facts"),
    ("high_carb", "Sportolói", "Sok sport, hosszú vagy kemény edzések: több üzemanyag.", "ikon-load"),
    ("low_carb", "Kevesebb szénhidrát", "Ha a sok szénhidrát nem esik jól, vagy ülő a napod.", "ikon-trend"),
    ("keto", "Keto", "Nagyon kevés szénhidrát, a zsír adja az energiát.", "ikon-target"),
    ("custom", "Egyéni", "Te állítod be a fehérjét és az arányt.", "ikon-steps"),
]

/// The style's everyday name; an older `low_fat` setting shows as Egyéni.
func rtStyleName(_ key: String) -> String { rtStyles.first { $0.key == key }?.name ?? "Egyéni" }

extension RTModel {
    /// The card that shows as picked (`low_fat` → Egyéni).
    var styleCard: String { rtStyles.contains { $0.key == macroStyle } ? macroStyle : "custom" }
    /// Why Boop recommends what it does, from the server's reason codes (or the same rule locally).
    var whyLine: String {
        let reasons = preview?.after.macro?.reasons ?? []
        switch reasons.first ?? (recommendedStyle == "high_carb" ? "SPORT_LOAD" : recommendedStyle == "high_protein"
                                  ? (draft.goal == .cut ? "CUT_WITH_GYM" : "BUILD_FREQUENT") : "DEFAULT") {
        case "SPORT_LOAD": return "Sokat sportolsz, és a kemény alkalmakhoz üzemanyag kell: több szénhidrát, ugyanannyi fehérje."
        case "CUT_WITH_GYM": return "Fogysz, és közben edzel: a több fehérje megvédi az izmot és jobban telít."
        case "BUILD_FREQUENT": return "Heti négy edzéssel építesz: a több fehérje segíti az izomnövekedést."
        default: return "A heted vegyes: a kiegyensúlyozott arány a legkönnyebben tartható."
        }
    }
}

/// The day he is choosing, pinned over „Tovább” so it stays in sight while the styles scroll.
struct RTAranyRing: View {
    @Environment(RTModel.self) private var d
    var body: some View {
        let m = d.styleGrams(d.macroStyle)
        let kp = m.p * 4, kc = m.c * 4, kf = m.f * 9, total = max(kp + kc + kf, 1)
        HStack(spacing: 22) {
            ZStack {
                Circle().fill(.white.opacity(0.10)).frame(width: 112, height: 112)
                Circle().stroke(.white.opacity(0.18), lineWidth: 2).frame(width: 112, height: 112)
                seg(0, kc / total, VK.carbs)
                seg(kc / total, (kp + kc) / total, VK.protein)
                seg((kp + kc) / total, 1, VK.fat)
                VStack(spacing: 0) {
                    Text(rtNum(d.avgKcal)).font(.system(size: 20, weight: .bold, design: .rounded)).foregroundStyle(VK.ink)
                        .contentTransition(.numericText(value: d.avgKcal))
                    Text("kcal / nap").font(.caption2).foregroundStyle(VK.ink2)
                }
                .dynamicTypeSize(...DynamicTypeSize.xLarge)     // inside the ring; the amounts beside it grow
            }
            .animation(.spring(duration: 0.6, bounce: 0.25), value: d.macroStyle)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                row(VK.carbs, "Szénhidrát", m.c, kc / total)
                row(VK.protein, "Fehérje", m.p, kp / total)
                row(VK.fat, "Zsír", m.f, kf / total)
            }
        }
        .frame(maxWidth: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .combine)
    }
    func seg(_ a: Double, _ b: Double, _ c: Color) -> some View {
        Circle().trim(from: a + 0.004, to: max(b - 0.004, a + 0.005))
            .stroke(c, style: StrokeStyle(lineWidth: 16, lineCap: .butt))
            .rotationEffect(.degrees(-90)).frame(width: 92, height: 92)
    }
    func row(_ c: Color, _ t: String, _ g: Double, _ share: Double) -> some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 3).fill(c).frame(width: 8, height: 26)
            VStack(alignment: .leading, spacing: 0) {
                Text("\(rtNum(g)) g").font(.headline.monospacedDigit()).foregroundStyle(VK.ink).contentTransition(.numericText(value: g))
                Text("\(t) · \(Int((share * 100).rounded())) %").font(.caption).foregroundStyle(VK.ink2)
            }
        }
    }
}

struct RTArany: View {
    @Environment(RTModel.self) private var d
    var body: some View {
        VStack(spacing: 10) {
            ForEach(rtStyles, id: \.key) { s in card(s) }
        }
        RTInfo(title: "A fehérje az alap", line: "A célodból és az edzéseidből számolom, a stílus csak a maradékot osztja szénhidrát és zsír között.", art: "ikon-facts", hue: VK.protein)
        RTInfo(title: "A menü is ehhez igazodik", line: "Ha kevés a hozzá illő recepted, a recepteknél Boop ír újakat — te döntöd el, melyik marad.", art: "ikon-question", hue: VKHue.kaja.strong)
    }

    func card(_ s: (key: String, name: String, line: String, art: String)) -> some View {
        let on = d.styleCard == s.key, rec = d.recommendedStyle == s.key
        let m = d.styleGrams(s.key)
        return VStack(alignment: .leading, spacing: 8) {
            Button { withAnimation(.snappy) { if !on { d.macroStyle = s.key } } } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 12) {
                    VKGlossIcon(symbol: "circle", hue: VKHue.kaja.strong, size: 16, art: s.art).frame(width: 38, height: 38)
                        .scaleEffect(on ? 1.12 : 1)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(rec ? "\(s.name) · ajánlott" : s.name).font(.headline).foregroundStyle(VK.ink)
                        Text(s.line).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0)
                    Circle().strokeBorder(on ? VKHue.kaja.strong : VK.ink3, lineWidth: on ? 7 : 2).frame(width: 22, height: 22)
                }
                bar(m)
                if rec {
                    Text(d.whyLine).font(.footnote).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                        .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 12).fill(VKHue.kaja.strong.opacity(0.18)))
                }
                if on && m.tight {
                    Text(s.key == "keto" ? "Ennyi kalóriából szűkös a keto: a zsír a legkisebb biztonságos mennyiségen marad."
                         : "Ennyi kalóriából szűk a szénhidrát: a fehérje és a zsír a legkisebb biztonságos mennyiségen.")
                        .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                if s.key == "keto" && d.intenseSport {
                    Text("Az intenzív sportjaidhoz kevés lehet az üzemanyag.").font(.footnote.weight(.semibold))
                        .foregroundStyle(Color(red: 1, green: 0.78, blue: 0.35)).fixedSize(horizontal: false, vertical: true)
                }
            }
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("\(s.name)\(rec ? ", ajánlott" : ""). Fehérje \(rtNum(m.p)) gramm, szénhidrát \(rtNum(m.c)) gramm, zsír \(rtNum(m.f)) gramm.")
          .accessibilityAddTraits(on ? .isSelected : [])
          if s.key == "custom" && on { custom }
        }
        .padding(14)
        .background {
            ZStack {
                VKGlass(radius: 20)
                if on { RoundedRectangle(cornerRadius: 20).strokeBorder(VKHue.kaja.strong, lineWidth: 2) }
            }
        }
        .accessibilityElement(children: .contain)
    }

    func bar(_ m: (p: Double, c: Double, f: Double, tight: Bool)) -> some View {
        let kp = m.p * 4, kc = m.c * 4, kf = m.f * 9, t = max(kp + kc + kf, 1)
        return GeometryReader { g in
            HStack(spacing: 2) {
                RoundedRectangle(cornerRadius: 3).fill(VK.carbs).frame(width: g.size.width * kc / t)
                RoundedRectangle(cornerRadius: 3).fill(VK.protein).frame(width: g.size.width * kp / t)
                RoundedRectangle(cornerRadius: 3).fill(VK.fat)
            }
        }
        .frame(height: 8)
    }

    @ViewBuilder var custom: some View {
        @Bindable var d = d
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Fehérje").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Spacer()
                RTStep(value: String(format: "%.1f g/kg", d.customProtein), width: 92,
                       down: { d.customProtein = max(1.6, d.customProtein - 0.1) }, up: { d.customProtein = min(2.6, d.customProtein + 0.1) })
            }
            HStack {
                Text("Több szénhidrát").font(.caption).foregroundStyle(VK.ink2)
                Spacer()
                Text("Több zsír").font(.caption).foregroundStyle(VK.ink2)
            }
            Slider(value: $d.customFat, in: d.customFatFloor...0.45, step: 0.01).tint(VKHue.kaja.strong)
                .accessibilityLabel("Zsír aránya").accessibilityValue("\(Int(d.customFat * 100)) százalék")
        }
        .padding(.top, 4)
    }
}
