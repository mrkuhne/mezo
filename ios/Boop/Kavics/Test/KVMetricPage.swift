import SwiftUI
import BoopCore
import BoopDesign

/// One body value on its own page (a documented addition of the Kavics Test page: the old trend cards were not
/// tappable). Everything shown comes from the series the tile already has: the latest value, its status line, the
/// line with your usual band, and the plain lowest / highest / count of the shown series. No new data, no advice.
struct KVMetricPage: View {
    let metric: TestState.Metric
    @Environment(\.dismiss) private var dismiss
    private var hue: KVHue { .lavender }

    var body: some View {
        let parts = kvTestSplitTitle(metric.title)
        let real = metric.series.compactMap { $0 }
        ScrollView {
            VStack(alignment: .leading, spacing: KV.s20) {
                HStack(alignment: .center, spacing: 12) {
                    Image(systemName: metric.icon).font(.system(size: 17, weight: .medium)).foregroundStyle(hue.ink)
                        .frame(width: 40, height: 40).background(Circle().fill(hue.tint)).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(parts.name).font(KVType.headline).foregroundStyle(KV.ink)
                            .accessibilityAddTraits(.isHeader)
                        if let p = parts.period { Text(p).kvLabel() }
                    }
                    Spacer(minLength: 0)
                }

                VStack(alignment: .leading, spacing: 8) {
                    if let v = metric.value {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(v).font(KVType.numXL).foregroundStyle(KV.ink).lineLimit(1).minimumScaleFactor(0.5)
                            Text(metric.unit).font(KVType.body).foregroundStyle(KV.ink2).lineLimit(1).minimumScaleFactor(0.7)
                        }
                    } else {
                        Text("Nincs mai adat").font(KVType.headline).foregroundStyle(KV.ink3)
                    }
                    if let s = metric.status { KVTestStatusLine(status: s) }
                }
                .accessibilityElement(children: .combine)

                Group {
                    if real.count > 1 {
                        KVSparkline(values: metric.series, band: metric.band, hue: hue, line: 2.5)
                            .frame(height: 180).padding(KV.s16)
                    } else {
                        Text("Még nincs elég adat").font(KVType.callout).foregroundStyle(KV.ink3)
                            .frame(maxWidth: .infinity, minHeight: 120)
                    }
                }
                .frame(maxWidth: .infinity)
                .kvWell(radius: KV.rTile)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(metric.band != nil ? "Az érték alakulása a saját szokásos sávoddal." : "Az érték alakulása.")

                if !real.isEmpty {
                    VStack(alignment: .leading, spacing: KV.s12) {
                        Text("Az időszakban").kvLabel()
                        VStack(spacing: 0) {
                            factRow("Legalacsonyabb", shown(real.min() ?? 0))
                            KVHair()
                            factRow("Legmagasabb", shown(real.max() ?? 0))
                            KVHair()
                            factRow("Mért napok", "\(real.count)")
                        }
                        .padding(.horizontal, KV.s16)
                        .kvFlat(radius: KV.rTile, tint: KV.surfaceLo)
                    }
                }

                KVPillButton(title: "Kész", kind: .secondary, wide: true) { dismiss() }
                    .padding(.top, KV.s8)
            }
            .padding(.horizontal, KV.margin)
            .padding(.top, KV.s28)
            .padding(.bottom, KV.s28)
        }
        .scrollIndicators(.hidden)
    }

    private func factRow(_ label: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Text(label).font(KVType.body).foregroundStyle(KV.ink2)
            Spacer(minLength: 8)
            Text(value).font(KVType.numS).foregroundStyle(KV.ink)
        }
        .frame(minHeight: 48)
        .accessibilityElement(children: .combine)
    }

    /// The same number format the tile uses for this value.
    private func shown(_ v: Double) -> String {
        let unit = metric.unit.isEmpty ? "" : " " + metric.unit
        switch metric.id {
        case "wristTemp":
            if let f = metric.value?.first, "+−±".contains(f) { return testSigned(v) + unit }
            return testNum(v) + unit
        case "respRate", "bodyFat", "leanMass", "fat", "lean": return testNum(v) + unit
        default: return "\(Int(v.rounded()))" + unit
        }
    }
}
