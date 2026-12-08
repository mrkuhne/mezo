import SwiftUI
import BoopDesign

/// "A MAI NAPOD" (spec §5.4): the closed day's rows and the journal line on one glass card — the evening close's
/// summary, and Napló's day, are this one view.
struct ClosedDayCard: View {
    let rows: [EsteFlow.Row]
    let quote: EsteFlow.Quote?
    /// *Újra* on a recording that could not be written down; nil hides the button (a past day's card).
    var onRetry: (() -> Void)?
    /// The close (or its typed line) was refused by the server: "nem sikerült elküldeni" with this *Újra*; nil = none.
    var onRetrySend: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("A mai napod").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
            ForEach(rows, id: \.label) { row in
                HStack {
                    Text(row.label).font(.subheadline).foregroundStyle(VK.ink2)
                    Spacer()
                    Text(row.value).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                }
                .accessibilityElement(children: .combine)
            }
            if let quote {
                Rectangle().fill(VK.hairline).frame(height: 1)
                switch quote {
                case .text(let t):
                    Text("„\(t)”").font(.body).foregroundStyle(VK.ink.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
                case .waitingForTranscript:
                    Text("Hangfelvétel · szöveggé alakítom, amint lesz net").font(.subheadline).foregroundStyle(VK.ink2)
                case .transcriptFailed:
                    if let onRetry {
                        RefusedRow(text: "Hangfelvétel · nem sikerült leírni", onRetry: onRetry)
                    } else {
                        Text("Hangfelvétel · nem sikerült leírni").font(.subheadline).foregroundStyle(VK.ink2)
                    }
                }
            }
            if let onRetrySend {
                Rectangle().fill(VK.hairline).frame(height: 1)
                RefusedRow(text: "A zárás · nem sikerült elküldeni", onRetry: onRetrySend)
            }
        }
        .padding(20).frame(maxWidth: .infinity, alignment: .leading).background { VKCardBackground() }
        .vkTint(VK.alvas2, strength: 0.16)
    }
}
