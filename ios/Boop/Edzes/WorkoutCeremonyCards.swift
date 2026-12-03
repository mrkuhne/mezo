import SwiftUI
import BoopDesign

// The ceremony's cards: what is his from now on, and the day's numbers (mezo-r36n9.240.6).

/// The gold card's frame and head. Its rows are `WorkoutRecordRows`.
struct WorkoutRecordCard: View {
    let records: [WorkoutRecord]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                NKGlyph("medal-sun", NK.gold, size: 34)
                    .background {
                        Circle().fill(RadialGradient(colors: [Color(hex: 0xFFB347).opacity(0.5), .clear], center: .center,
                                                     startRadius: 0, endRadius: 36)).frame(width: 72, height: 72)
                    }
                VStack(alignment: .leading, spacing: 2) {
                    Text("EZ A TIÉD MOSTANTÓL").nkFont(10, .semibold, design: .monospaced).tracking(1.5)
                        .foregroundStyle(NK.gold)
                    Text("\(records.count) új rekord").nkFont(23, design: .serif).foregroundStyle(.white)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            WorkoutRecordRows(records: records)
                .padding(.horizontal, 15)
                .nkInnerCard()
        }
        .padding(14)
        .modifier(CeremonyCard(gold: true))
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
            NKGlyph("medal-sun", Color(hex: 0xF2C94C), size: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(record.name).nkFont(15, .medium).foregroundStyle(.white)
                if let label = record.label {
                    Text(label).nkFont(13).foregroundStyle(Color(hex: 0xF2C94C).opacity(0.9))
                }
                if type.isAccessibilitySize { value(record) }
                if let before = record.before {
                    Text("előtte \(before)").nkFont(12, design: .monospaced)
                        .foregroundStyle(.white.opacity(0.45))
                }
            }
            Spacer(minLength: 0)
            if !type.isAccessibilitySize { value(record) }
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }

    private func value(_ record: WorkoutRecord) -> some View {
        Text(record.value).nkFont(16, .medium).foregroundStyle(Color(hex: 0xF2C94C))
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
                            .nkFont(31, .medium).monospacedDigit().foregroundStyle(hue.glow)
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                    Text(total.label).nkFont(12).foregroundStyle(.white.opacity(0.72)).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                // The final number, also while it counts up.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(total.value) \(total.label)")
            }
        }
        .padding(.vertical, 18).padding(.horizontal, 8)
        .modifier(CeremonyCard())
    }
}

/// „12 340": whole numbers as they are written in Hungarian.
func ceremonyNumber(_ n: Int) -> String { n.formatted(.number.locale(Locale(identifier: "hu_HU"))) }
