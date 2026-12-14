import SwiftUI
import BoopCore
import BoopDesign

/// mezo-r36n9.480 — Keretem: what today's planned day earns (the night judge pays it), what is still open, and the
/// week's perfect days toward the weekly bonus. Words come from `KeretemNapLabels`; this view only lays them out.
struct KeretemNap: View {
    let hue: Hue
    let day: CreditDay

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            NKBare("Ma ennyit gyűjthetsz", hue: hue) { today }
            NKBare("A heted", hue: hue) { weekStrip }
        }
    }

    // MARK: today

    private var today: some View {
        VStack(alignment: .leading, spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) { todaySum; Spacer(); yesterday(.trailing) }
                VStack(alignment: .leading, spacing: 12) { todaySum; yesterday(.leading) }
            }
            .padding(.bottom, 14)
            if day.neutral {
                Text("Ma kímélő nap van: nem gyűjtesz, és nem is maradsz le semmiről.")
                    .nkFont(14).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 10)
            }
            ForEach(KeretemNapLabels.rows(day)) { row in
                rowView(row, big: false)
                Divider().overlay(VK.fg.opacity(0.08))
            }
            if let p = KeretemNapLabels.perfectDay(day) {
                rowView(p, big: true).padding(.top, 3)
            }
        }
        .padding(18)
        .nkGlass()
    }

    private var todaySum: some View {
        VStack(alignment: .leading, spacing: 4) {
            NKMono("MA")
            (Text(creditText(day.todayTenths)).font(.nkNumber(30)) +
             Text(" / \(creditText(day.maxTenths)) kredit").font(.system(.subheadline)))
                .foregroundStyle(VK.fg).monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ma eddig \(creditText(day.todayTenths)) kredit a lehetséges \(creditText(day.maxTenths))-ből, éjjel írjuk jóvá")
    }

    private func yesterday(_ align: HorizontalAlignment) -> some View {
        VStack(alignment: align, spacing: 4) {
            NKMono("TEGNAP")
            Text("+" + creditText(day.yesterdayTenths)).font(.nkNumber(22)).foregroundStyle(VK.fg).monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tegnap plusz \(creditText(day.yesterdayTenths)) kredit")
    }

    private func rowView(_ r: KeretemNapLabels.Row, big: Bool) -> some View {
        HStack(spacing: 12) {
            markView(r.status, size: big ? 26 : 22)
            VStack(alignment: .leading, spacing: 3) {
                Text(r.title).nkFont(16, .semibold).foregroundStyle(r.status == "none" ? VK.ink3 : VK.fg)
                Text(r.detail).nkFont(13).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Text("+" + creditText(r.tenths)).nkFont(15, .semibold)
                .foregroundStyle(r.status == "done" ? VK.fg : VK.ink3).monospacedDigit()
        }
        .padding(.vertical, 11)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(KeretemNapLabels.spoken(r))
    }

    @ViewBuilder private func markView(_ status: String, size: CGFloat) -> some View {
        switch status {
        case "done":
            Circle().fill(LinearGradient(colors: hue.sky, startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: size, height: size)
                .overlay(Circle().fill(VK.fg).frame(width: size * 0.32, height: size * 0.32))
        case "open":
            Circle().stroke(VK.fg.opacity(0.35), lineWidth: 2).frame(width: size, height: size)
        default:
            Capsule().fill(VK.fg.opacity(0.25)).frame(width: size * 0.6, height: 2).frame(width: size, height: size)
        }
    }

    // MARK: week

    private static let dayNames = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
    private static let spokenDays = ["hétfő", "kedd", "szerda", "csütörtök", "péntek", "szombat", "vasárnap"]

    private var weekStrip: some View {
        let line = KeretemNapLabels.weekLine(day)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 0) {
                ForEach(Array(day.week.prefix(7).enumerated()), id: \.offset) { i, d in
                    VStack(spacing: 8) {
                        dayDot(d.state)
                        Text(Self.dayNames[i]).nkFont(12).foregroundStyle(d.state == "today" ? VK.fg : VK.ink3)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(Self.spokenDays[i]): \(Self.spokenState(d.state))")
                }
            }
            (Text(line.bold).font(.system(.subheadline, weight: .semibold)) + Text(line.rest).font(.system(.subheadline)))
                .foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            if let note = KeretemNapLabels.neutralNote(day) {
                Text(note).nkFont(13).foregroundStyle(VK.ink3)
            }
        }
        .padding(18)
        .nkGlass()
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

    @ViewBuilder private func dayDot(_ state: String) -> some View {
        let s: CGFloat = 28
        switch state {
        case "perfect":
            Circle().fill(LinearGradient(colors: hue.sky, startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: s, height: s)
        case "short":
            Circle().stroke(VK.fg.opacity(0.35), lineWidth: 2).frame(width: s, height: s)
        case "neutral":
            Capsule().fill(VK.fg.opacity(0.25)).frame(width: 14, height: 2).frame(width: s, height: s)
        case "today":
            Circle().stroke(LinearGradient(colors: hue.sky, startPoint: .top, endPoint: .bottom),
                            style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
                .frame(width: s, height: s)
        default:
            Circle().fill(VK.fg.opacity(0.06)).frame(width: s, height: s)
        }
    }
}
