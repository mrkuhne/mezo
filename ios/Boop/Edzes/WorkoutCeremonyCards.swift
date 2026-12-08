import SwiftUI
import BoopDesign

// The ceremony's cards: what is his from now on, and the day's numbers (mezo-r36n9.240.6).

/// The gold card's frame and head. Its rows are `WorkoutRecordRows`.
struct WorkoutRecordCard: View {
    let records: [WorkoutRecord]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                edzesIcon("medal.fill", hue: vkGold, size: 26.4).frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Ez a tiéd mostantól").font(.footnote.weight(.semibold))
                        .foregroundStyle(vkGold)
                    Text("\(records.count) új rekord").font(.title2.weight(.bold)).foregroundStyle(VK.ink)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            WorkoutRecordRows(records: records)
                .padding(.horizontal, 15)
                .vkInner()
        }
        .padding(14)
        .background {
            // Gold is the record's alone: a faint gold wash and rim on the one card that holds records.
            let shape = RoundedRectangle(cornerRadius: VK.cardRadius, style: .continuous)
            ZStack {
                KajaGlass()
                shape.fill(LinearGradient(colors: [vkGold.opacity(0.16), .clear], startPoint: .topLeading, endPoint: .center))
                shape.strokeBorder(vkGold.opacity(0.45), lineWidth: 1)
            }
        }
    }
}

/// The **only** view that draws the closing page's record rows (`.235` changes them here and nowhere else).
struct WorkoutRecordRows: View {
    let records: [WorkoutRecord]
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(records.enumerated()), id: \.offset) { i, record in
                if i > 0 { Rectangle().fill(.white.opacity(0.08)).frame(height: 0.5) }
                row(record)
            }
        }
    }

    /// The level in gold under the name; the value stands on the right, and at the largest text sizes under the level,
    /// above „előtte …" (spec 2026-11-30 §5.9).
    private func row(_ record: WorkoutRecord) -> some View {
        HStack(spacing: 12) {
            VKWGlyph("medal-sun", vkGold, size: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(record.name).font(.subheadline.weight(.medium)).foregroundStyle(VK.ink)
                if let label = record.label {
                    Text(label).font(.footnote).foregroundStyle(vkGold.opacity(0.9))
                }
                if type.isAccessibilitySize { value(record) }
                if let before = record.before {
                    Text("előtte \(before)").font(.caption.weight(.medium))
                        .foregroundStyle(VK.ink3)
                }
            }
            Spacer(minLength: 0)
            if !type.isAccessibilitySize { value(record) }
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }

    private func value(_ record: WorkoutRecord) -> some View {
        Text(record.value).font(.callout.weight(.medium)).foregroundStyle(vkGold)
    }
}

struct WorkoutNumbersCard: View {
    let totals: [WorkoutTotal]
    let hue: Hue
    let pass: CeremonyPass
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 14)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            ForEach(Array(totals.enumerated()), id: \.offset) { i, total in
                if i > 0, !type.isAccessibilitySize {
                    Rectangle().fill(.white.opacity(0.12)).frame(width: 0.5, height: 44)
                }
                VStack(spacing: 3) {
                    TimelineView(.animation(paused: pass.paused)) { timeline in
                        let p = CeremonyClock.ramp(pass.time(at: timeline.date), from: CeremonyClock.cards, length: 0.6)
                        Text(ceremonyNumber(Int((Double(total.value) * p).rounded())))
                            .font(.system(.title, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(VK.terheles2)
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                    Text(total.label).font(.caption).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                // The final number, also while it counts up.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(total.value) \(total.label)")
            }
        }
        .padding(.vertical, 18).padding(.horizontal, 8)
        .background { KajaGlass() }
    }
}

/// „12 340": whole numbers as they are written in Hungarian.
func ceremonyNumber(_ n: Int) -> String { n.formatted(.number.locale(Locale(identifier: "hu_HU"))) }
