import SwiftUI
import BoopCore
import BoopDesign

/// **Test's instruments in the Atrium** (mezo-r36n9.428): what do my body's data say? One glass slab in front of the
/// window holds the trio the page is about — last night's sleep (its score as an arch dial), the trend weight with its
/// pace and month line, and the health monitor (how many of the checked values sit in your own range). Sleep and
/// weight open their rooms, as their scenes do. Every value comes from `TestState`; nothing is computed here.
struct AtriumTestHero: View {
    let state: TestState
    let onSleep: () -> Void
    let onWeight: () -> Void
    let width: CGFloat

    var body: some View {
        let col = (width - 2 * AT.margin - 24) / 3
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            HStack(alignment: .top, spacing: 0) {
                Button(action: onSleep) { sleep(col).contentShape(Rectangle()) }
                    .buttonStyle(ATPressStyle(scale: 0.96))
                    .accessibilityHint("Megnyitja az Alvás oldalt")
                divider
                Button(action: onWeight) { weight(col).contentShape(Rectangle()) }
                    .buttonStyle(ATPressStyle(scale: 0.96))
                    .accessibilityHint("Megnyitja a Súly oldalt")
                divider
                health(col)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12).padding(.vertical, 16)
            .atSlab(radius: AT.slabRadius)
            .padding(.horizontal, AT.margin)
            .padding(.bottom, 6)
        }
    }

    private var divider: some View {
        Rectangle().fill(AT.hairline).frame(width: 1).padding(.vertical, 8).accessibilityHidden(true)
    }

    private func sleep(_ col: CGFloat) -> some View {
        let s = state.sleep
        return VStack(spacing: 6) {
            ATArchDial(fraction: s.score.map { Double($0) / 100 }, value: s.score.map(String.init) ?? "–", label: "Alvás",
                       hue: .alvas, width: min(col - 6, 92))
            Text(s.lastNight ?? "nincs éjszaka").font(.caption.weight(.medium)).foregroundStyle(AT.ink2)
            if let t = s.times { Text(t).font(.caption2).foregroundStyle(AT.ink3).lineLimit(1).minimumScaleFactor(0.8) }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Alvás: " + (s.score.map { "pontszám \($0)" } ?? "nincs pontszám") + (s.lastNight.map { ", \($0)" } ?? ""))
    }

    private func weight(_ col: CGFloat) -> some View {
        let w = state.weight
        return VStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(w.kg ?? "–").font(.atNumber(26, relativeTo: .title2)).foregroundStyle(AT.ink)
                Text("kg").font(.caption2.weight(.medium)).foregroundStyle(AT.ink3)
            }
            .padding(.top, 8)
            if w.series.count > 1 {
                ATSpark(values: w.series, hue: .stone).frame(width: min(col - 16, 80), height: 26)
            } else {
                Rectangle().fill(AT.track).frame(width: min(col - 16, 80), height: 1).padding(.vertical, 12)
            }
            Text(w.pace ?? w.lastWeighIn ?? "nincs mérés").font(.caption2).foregroundStyle(AT.ink3)
                .lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Súly: " + (w.kg.map { "\($0) kilogramm" } ?? "nincs adat") + (w.pace.map { ", \($0)" } ?? ""))
    }

    private func health(_ col: CGFloat) -> some View {
        let h = state.hero
        return VStack(spacing: 6) {
            if h.loading {
                ATBone(width: 70, height: 36, radius: 18).padding(.top, 10)
                ATBone(width: 50, height: 9)
            } else {
                ATArchDial(fraction: h.dial.map { Double($0.normal) / Double(max($0.checked, 1)) },
                           value: h.dial.map { "\($0.normal)/\($0.checked)" } ?? "–", label: "Egészség",
                           hue: h.off.isEmpty ? .sage : .clay, width: min(col - 6, 92))
                if h.off.isEmpty && h.dial != nil {
                    Image(systemName: "checkmark.seal.fill").font(.system(size: 15)).foregroundStyle(AT.sage)
                        .accessibilityLabel("minden normál")
                } else {
                    Text(h.off.isEmpty ? "–" : "\(h.off.count) eltér")
                        .font(.caption.weight(.medium)).foregroundStyle(h.off.isEmpty ? AT.ink2 : ATHue.clay.text)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Egészségfigyelő: " + (h.dial.map { "\($0.normal) a \($0.checked) értékből normál" } ?? "nincs adat"))
    }
}
