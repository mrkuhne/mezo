import SwiftUI
import BoopCore
import BoopDesign

/// **Keretem's day and week in Porcelán** (`KeretemNap`'s content, `mezo-r36n9.421.24`): what today's planned day
/// earns, yesterday's credit, every item with its state, the perfect day, and the week's perfect days toward the
/// weekly bonus. Read, never tapped: each group is one pressed-in well. Words come from `KeretemNapLabels`.
struct PKeretemNap: View {
    let day: CreditDay

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            PCGroupHead("Ma ennyit gyűjthetsz")
            today
        }
        .padding(.top, 6)
        VStack(alignment: .leading, spacing: 10) {
            PCGroupHead("A heted")
            week
        }
        .padding(.top, 6)
    }

    // MARK: today

    private var today: some View {
        PCWell(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline) { todaySum; Spacer(); yesterday(.trailing) }
                    VStack(alignment: .leading, spacing: 12) { todaySum; yesterday(.leading) }
                }
                .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 8)
                if day.neutral {
                    Text("Ma kímélő nap van: nem gyűjtesz, és nem is maradsz le semmiről.")
                        .font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 16).padding(.bottom, 8)
                }
                ForEach(KeretemNapLabels.rows(day)) { row in
                    PCRule()
                    rowView(row)
                }
                if let p = KeretemNapLabels.perfectDay(day) {
                    PCRule()
                    rowView(p, big: true)
                }
            }
            .padding(.bottom, 4)
        }
    }

    private var todaySum: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Ma").pcLabel()
            (Text(creditText(day.todayTenths)).font(PCFont.number(30, .semibold, relativeTo: .title)) +
             Text(" / \(creditText(day.maxTenths)) kredit").font(.system(.subheadline, design: .rounded)))
                .foregroundStyle(PC.ink).monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ma eddig \(creditText(day.todayTenths)) kredit a lehetséges \(creditText(day.maxTenths))-ből, éjjel írjuk jóvá")
    }

    private func yesterday(_ align: HorizontalAlignment) -> some View {
        VStack(alignment: align, spacing: 4) {
            Text("Tegnap").pcLabel()
            Text("+" + creditText(day.yesterdayTenths)).font(PCFont.number(22, .semibold, relativeTo: .title2))
                .foregroundStyle(PC.ink).monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tegnap plusz \(creditText(day.yesterdayTenths)) kredit")
    }

    /// One item: its clay icon (a tick on it when done, faded when it does not count today), the name, the detail,
    /// and what it brings (strong when earned).
    private func rowView(_ r: KeretemNapLabels.Row, big: Bool = false) -> some View {
        let done = r.status == "done"
        let off = r.status == "none"
        return HStack(spacing: 12) {
            PCGlyphSeat(PKredit.symbol(forDayItem: r.key), hue: done ? .action : .neutral, size: big ? 42 : 36, disc: true)
                .opacity(off ? 0.45 : 1)
                .overlay(alignment: .bottomTrailing) {
                    if done {
                        Image(systemName: "checkmark").font(.system(size: 9, weight: .heavy)).foregroundStyle(PC.onAction)
                            .frame(width: 17, height: 17).background(Circle().fill(PC.action))
                            .offset(x: 3, y: 3)
                    } else if r.status == "open" {
                        Circle().strokeBorder(PC.ink3.opacity(0.6), lineWidth: 1.5).background(Circle().fill(PC.tile))
                            .frame(width: 15, height: 15).offset(x: 3, y: 3)
                    }
                }
            VStack(alignment: .leading, spacing: 2) {
                Text(r.title).font(big ? PCFont.tile : PCFont.bodyStrong).foregroundStyle(off ? PC.ink3 : PC.ink)
                Text(r.detail).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Text("+" + creditText(r.tenths)).font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(done ? PC.actionText : PC.ink3).monospacedDigit()
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(KeretemNapLabels.spoken(r))
    }

    // MARK: week

    private static let dayNames = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
    private static let spokenDays = ["hétfő", "kedd", "szerda", "csütörtök", "péntek", "szombat", "vasárnap"]

    private var week: some View {
        let line = KeretemNapLabels.weekLine(day)
        return PCWell(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 0) {
                    ForEach(Array(day.week.prefix(7).enumerated()), id: \.offset) { i, d in
                        VStack(spacing: 8) {
                            dayDot(d.state)
                            Text(Self.dayNames[i]).font(.system(.caption, design: .rounded).weight(d.state == "today" ? .semibold : .regular))
                                .foregroundStyle(d.state == "today" ? PC.ink : PC.ink3)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(Self.spokenDays[i]): \(Self.spokenState(d.state))")
                    }
                }
                (Text(line.bold).font(.system(.subheadline, weight: .semibold)) + Text(line.rest).font(.system(.subheadline)))
                    .foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                if let note = KeretemNapLabels.neutralNote(day) {
                    Text(note).font(PCFont.footnote).foregroundStyle(PC.ink3)
                }
            }
        }
    }

    private static func spokenState(_ s: String) -> String {
        switch s {
        case "perfect": "tökéletes nap"
        case "short": "nem lett tökéletes"
        case "neutral": "kímélő nap"
        case "today": "ma"
        default: "még előtted"
        }
    }

    /// The week's days drawn as the calendar draws them: a perfect day filled in the action colour, a missed one a
    /// ring, a kímélő day a dash, today a dashed ring, days to come a faint dot.
    @ViewBuilder private func dayDot(_ state: String) -> some View {
        let s: CGFloat = 28
        switch state {
        case "perfect":
            Circle().fill(LinearGradient(colors: [PC.actionGlow, PC.action], startPoint: .top, endPoint: .bottom))
                .frame(width: s, height: s)
                .overlay(Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(PC.onAction))
        case "short":
            Circle().strokeBorder(PC.ink3.opacity(0.5), lineWidth: 2).frame(width: s, height: s)
        case "neutral":
            Capsule().fill(PC.ink3.opacity(0.4)).frame(width: 14, height: 2).frame(width: s, height: s)
        case "today":
            Circle().strokeBorder(PC.action, style: StrokeStyle(lineWidth: 2, dash: [3, 3])).frame(width: s, height: s)
        default:
            Circle().fill(PC.ink3.opacity(0.12)).frame(width: s, height: s)
        }
    }
}
