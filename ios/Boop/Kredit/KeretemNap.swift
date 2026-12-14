import SwiftUI
import BoopCore
import BoopDesign

/// SPIKE (mezo-r36n9.480, throwaway) — Keretem: what today's planned day earns, what is still open, and the week's
/// perfect days toward the weekly bonus. Sample data only; the real one reads the server's day judgement.
struct KeretemNap: View {
    let hue: Hue

    enum Mark { case done, open, neutral }
    struct Row: Identifiable { let id = UUID(); let title: String; let detail: String; let tenths: Int; let mark: Mark }
    enum Day { case perfect, short, neutral, today, ahead }

    private let rows: [Row] = [
        Row(title: "Reggeli lánc", detail: "kész 7:40-kor", tenths: 1, mark: .done),
        Row(title: "Esti lánc", detail: "ma este, lefekvésig", tenths: 1, mark: .open),
        Row(title: "Check-in", detail: "2 / 4 megvan", tenths: 2, mark: .open),
        Row(title: "Étel a célon", detail: "kalória ±10 %, fehérje a célig · éjjel dől el", tenths: 2, mark: .open),
        Row(title: "Tervezett edzés", detail: "Felsőtest A · kész", tenths: 2, mark: .done),
    ]
    private let week: [Day] = [.perfect, .perfect, .short, .perfect, .neutral, .today, .ahead]
    private let dayNames = ["H", "K", "Sz", "Cs", "P", "Sz", "V"]

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            NKBare("Ma ennyit gyűjthetsz", hue: hue) { today }
            NKBare("A heted", hue: hue) { weekStrip }
        }
    }

    // MARK: today

    private var today: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    NKMono("MA")
                    (Text("0,3").font(.nkNumber(30)) + Text(" / 1,0 kredit").font(.system(size: 15)))
                        .foregroundStyle(VK.fg).monospacedDigit()
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    NKMono("TEGNAP")
                    Text("+0,8").font(.nkNumber(22)).foregroundStyle(VK.fg).monospacedDigit()
                }
            }
            .padding(.bottom, 14)
            ForEach(rows) { row in
                rowView(row)
                Divider().overlay(VK.fg.opacity(0.08))
            }
            HStack(spacing: 12) {
                markView(.open, big: true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Tökéletes nap").nkFont(16, .semibold).foregroundStyle(VK.fg)
                    Text("ha minden megvan, ami mára tervezve volt").nkFont(13).foregroundStyle(VK.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Text("+0,2").nkFont(15, .semibold).foregroundStyle(VK.ink2).monospacedDigit()
            }
            .padding(.top, 14)
        }
        .padding(18)
        .nkGlass()
    }

    private func rowView(_ r: Row) -> some View {
        HStack(spacing: 12) {
            markView(r.mark, big: false)
            VStack(alignment: .leading, spacing: 3) {
                Text(r.title).nkFont(16, .semibold).foregroundStyle(r.mark == .neutral ? VK.ink3 : VK.fg)
                Text(r.detail).nkFont(13).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Text("+" + creditText(r.tenths)).nkFont(15, .semibold)
                .foregroundStyle(r.mark == .done ? VK.fg : VK.ink3).monospacedDigit()
        }
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func markView(_ m: Mark, big: Bool) -> some View {
        let size: CGFloat = big ? 26 : 22
        switch m {
        case .done:
            Circle().fill(LinearGradient(colors: hue.sky, startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: size, height: size)
                .overlay(Circle().fill(VK.fg).frame(width: size * 0.32, height: size * 0.32))
        case .open:
            Circle().stroke(VK.fg.opacity(0.35), lineWidth: 2).frame(width: size, height: size)
        case .neutral:
            Capsule().fill(VK.fg.opacity(0.25)).frame(width: size * 0.6, height: 2).frame(width: size, height: size)
        }
    }

    // MARK: week

    private var weekStrip: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 0) {
                ForEach(Array(week.enumerated()), id: \.offset) { i, d in
                    VStack(spacing: 8) {
                        dayDot(d)
                        Text(dayNames[i]).nkFont(12).foregroundStyle(d == .today ? VK.fg : VK.ink3)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            (Text("3 tökéletes nap").font(.system(size: 15, weight: .semibold)) +
             Text(" · még 3 kell a heti +1,0 kredithez").font(.system(size: 15)))
                .foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            Text("A pénteki kímélő nap nem számít bele.").nkFont(13).foregroundStyle(VK.ink3)
        }
        .padding(18)
        .nkGlass()
    }

    @ViewBuilder private func dayDot(_ d: Day) -> some View {
        let s: CGFloat = 28
        switch d {
        case .perfect:
            Circle().fill(LinearGradient(colors: hue.sky, startPoint: .topLeading, endPoint: .bottomTrailing)).frame(width: s, height: s)
        case .short:
            Circle().stroke(VK.fg.opacity(0.35), lineWidth: 2).frame(width: s, height: s)
        case .neutral:
            Capsule().fill(VK.fg.opacity(0.25)).frame(width: 14, height: 2).frame(width: s, height: s)
        case .today:
            Circle().stroke(LinearGradient(colors: hue.sky, startPoint: .top, endPoint: .bottom), style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
                .frame(width: s, height: s)
        case .ahead:
            Circle().fill(VK.fg.opacity(0.06)).frame(width: s, height: s)
        }
    }
}
