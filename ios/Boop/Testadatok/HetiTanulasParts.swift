import SwiftUI
import BoopCore
import BoopDesign

// Heti tanulás's parts (`mezo-r36n9.288.29`): the seven-day strip, a gauge row, the 12-week chart, the day sheet with
// its marks, and the Monday card on Ma.

/// Seven day tiles; at the accessibility text sizes they become a list so nothing is clipped.
struct TDDayStrip: View {
    let tiles: [TDDayTile]
    let onPick: (TDDayTile) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: 6) { ForEach(tiles) { row($0) } }
        } else {
            HStack(spacing: 5) { ForEach(tiles) { tile($0) } }
        }
    }

    private func label(_ d: TDDayTile) -> String {
        "\(d.weekday) \(tdDateText(d.date, year: false)): \(d.kind.word)" + (d.kcal.map { ", \($0) kilokalória" } ?? "")
            + (d.weighed ? ", mérés volt" : "")
    }

    private func badge(_ d: TDDayTile) -> some View {
        ZStack {
            Circle().fill(d.kind.color.opacity(d.kind == .unlogged ? 0.12 : 0.22)).frame(width: 28, height: 28)
            Image(systemName: d.kind.symbol).font(.caption.weight(.heavy))
                .foregroundStyle(d.kind == .unlogged ? VK.ink3 : d.kind.color)
        }
    }

    private func tile(_ d: TDDayTile) -> some View {
        Button { if d.markable { onPick(d) } } label: {
            VStack(spacing: 6) {
                Text(d.weekday).font(.caption.weight(.bold)).foregroundStyle(VK.ink2)
                badge(d)
                Text(d.kcal.map { tdKcal($0) } ?? "–").font(.caption2.weight(.semibold)).monospacedDigit()
                    .foregroundStyle(VK.ink).lineLimit(1).minimumScaleFactor(0.6)
                Text(d.kind.short).font(.system(size: 9, weight: .semibold)).foregroundStyle(VK.ink3)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Circle().fill(d.weighed ? VK.fg : .clear).frame(width: 5, height: 5)
            }
            .padding(.vertical, 8).frame(maxWidth: .infinity)
            .background { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(VK.fg.opacity(0.05)) }
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(d.kind == .suspicious ? VK.terheles.opacity(0.7) : .clear, lineWidth: 1.2))
        }
        .buttonStyle(.plain)
        .allowsHitTesting(d.markable)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label(d))
        .accessibilityAddTraits(d.markable ? .isButton : [])
        .accessibilityHint(d.markable ? "Megnyitja a nap jelölését" : "")
    }

    private func row(_ d: TDDayTile) -> some View {
        Button { if d.markable { onPick(d) } } label: {
            HStack(spacing: 10) {
                badge(d)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(d.weekday) · \(tdDateText(d.date, year: false))").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                    Text(d.kind.word + (d.kcal.map { " · \(tdKcal($0)) kcal" } ?? "") + (d.weighed ? " · mérés" : ""))
                        .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .background { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(VK.fg.opacity(0.05)) }
        }
        .buttonStyle(.plain)
        .allowsHitTesting(d.markable)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label(d))
        .accessibilityAddTraits(d.markable ? .isButton : [])
    }
}

/// „Jó napok ●●●○○○○ 3/4": seven dots, the needed one ringed.
struct TDGaugeRow: View {
    let label: String
    let have: Int
    let need: Int
    let color: Color
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 10))
        layout {
            Text(label).font(.subheadline).foregroundStyle(VK.ink2)
                .frame(minWidth: typeSize.isAccessibilitySize ? nil : 82, alignment: .leading)
            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { i in
                    ZStack {
                        Circle().fill(i < have ? color : VK.track).frame(width: 16, height: 16)
                            .shadow(color: i < have ? color.opacity(0.55) : .clear, radius: 4)
                        if i == need - 1 { Circle().strokeBorder(VK.fg.opacity(0.7), lineWidth: 1.5).frame(width: 22, height: 22) }
                    }
                    .frame(width: 22, height: 22)
                }
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
            HStack(spacing: 4) {
                if have >= need { Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(VK.better) }
                Text("\(have)/\(need)").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(have >= need ? VK.ink : VK.ink2)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(have), kell \(need)")
    }
}

/// The reviewed weeks as bars of the applied base (zoomed to the range), coloured by status, the picked one lit.
struct TDWeeksChart: View {
    let weeks: [TDWeek]
    let selected: String?
    let onPick: (String) -> Void
    var body: some View {
        let values = weeks.map(\.appliedBaseKcal)
        let lo = Double((values.min() ?? 0) - 60), hi = Double((values.max() ?? 1) + 20)
        GeometryReader { g in
            HStack(alignment: .bottom, spacing: 5) {
                ForEach(Array(weeks.enumerated()), id: \.element.weekStart) { i, w in
                    let h = max(10, (g.size.height - 34) * (Double(w.appliedBaseKcal) - lo) / max(hi - lo, 1))
                    let on = w.weekStart == selected
                    Button { onPick(w.weekStart) } label: {
                        VStack(spacing: 4) {
                            Text(on ? tdKcal(w.appliedBaseKcal) : " ").font(.system(size: 9, weight: .bold)).foregroundStyle(VK.ink)
                                .fixedSize()
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(tdStatusColor(w.status).opacity(on ? 1 : 0.5))
                                .frame(height: h)
                                .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(on ? VK.fg : .clear, lineWidth: 1.5))
                                .shadow(color: on ? tdStatusColor(w.status).opacity(0.6) : .clear, radius: 6)
                            Text(i == weeks.count - 1 ? "most" : "\(weeks.count - 1 - i)").font(.system(size: 9)).foregroundStyle(VK.ink3)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(tdWeekRange(w.weekStart)): \(w.appliedBaseKcal) kilokalória, \(tdStatusWord(w.status))")
                    .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
    }
}

/// A logged day: why it was judged so (generic words), and „Teljes volt" / „Hiányos volt" (+ „Jelölés törlése").
/// After a mark: the base before → after from the server's answer.
struct TDDaySheet: View {
    let tile: TDDayTile
    let store: TestadatokStore
    let onMarked: () async -> Void
    @State private var result: (complete: Bool?, r: TDMarkResult)?
    @State private var busy = false
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var marked: Bool { tile.kind == .markedIncomplete || tile.kind == .confirmedComplete }

    var body: some View {
        VKSheetFrame(tone: .regeneracio, eyebrow: "\(tile.weekday) · \(tdDateText(tile.date, year: false))", title: tile.kind.word) {
            HStack(spacing: 12) {
                VKGlossIcon(symbol: "flame.fill", hue: VK.terheles, size: 18, art: "macro-kcal").frame(width: 38, height: 38)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(tile.kcal.map { tdKcal($0) } ?? "–").font(.system(.largeTitle, design: .rounded).weight(.semibold)).foregroundStyle(VK.ink)
                    Text("kcal felírva").font(.subheadline).foregroundStyle(VK.ink2)
                }
                .accessibilityElement(children: .combine)
                Spacer()
            }
            Text(tile.kind.why).font(.body).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let res = result {
                VStack(alignment: .leading, spacing: 8) {
                    Text(res.complete == true ? "Beszámítottam ezt a napot." : res.complete == false ? "Kihagyom ezt a napot."
                         : "Töröltem a jelölést, újra én döntök erről a napról.")
                        .font(.headline).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    if let b = res.r.appliedBaseBeforeKcal, let a = res.r.appliedBaseAfterKcal {
                        TDBeforeAfter(before: b, after: a, unit: "kcal alap", note: a == b ? "nem változott" : "\(tdSigned(a - b)) kcal")
                    } else {
                        Text("Az alapod még a képletből jön, ezt a napot a következő tanulásnál veszem figyelembe.")
                            .font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .transition(.opacity)
                VKButton("Kész") { dismiss() }
            } else {
                Text("Te tudod a legjobban. Ha jelölöd, újraszámolom a hetet.").font(.subheadline).foregroundStyle(VK.ink2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if store.offline { TDOfflineLine(text: "Ehhez internet kell. Amint lesz net, itt jelölhetsz.") }
                if let error { TDErrorLine(text: error) }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { markButtons }
                    VStack(spacing: 10) { markButtons }
                }
                .disabled(busy || store.offline)
                if marked {
                    Button("Jelölés törlése") { mark(nil) }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2).frame(minHeight: 44)
                        .disabled(busy || store.offline)
                }
            }
        }
    }

    @ViewBuilder private var markButtons: some View {
        VKButton(busy ? "Jelölöm…" : "Teljes volt", primary: tile.kind != .confirmedComplete, icon: "checkmark") { mark(true) }
        VKButton("Hiányos volt", primary: false, icon: "xmark") { mark(false) }
    }

    private func mark(_ complete: Bool?) {
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do throws(PlanFetchError) {
                let r = try await store.mark(tile.date, complete: complete)
                withAnimation(reduceMotion ? nil : .smooth) { result = (complete, r) }
                await onMarked()
            } catch {
                self.error = tdErrorText(error)
            }
        }
    }
}

// MARK: - The Monday card on Ma

/// The week's headline, the base before → after, one line about a suspicious day; „Megnézem" / „Rendben".
struct MaTanulasCard: View {
    let card: TDWeeklyCard
    let onOpen: () -> Void
    let onDismiss: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 12) {
                    if typeSize.isAccessibilitySize {
                        VKGlossCardHead(symbol: "chart.line.uptrend.xyaxis", art: "ikon-trend", hue: VK.regen, title: "Heti tanulás")
                        Text(tdWeekRange(card.weekStart)).font(.subheadline).foregroundStyle(VK.ink3)
                    } else {
                        VKGlossCardHead(symbol: "chart.line.uptrend.xyaxis", art: "ikon-trend", hue: VK.regen, title: "Heti tanulás",
                                        trailing: tdWeekRange(card.weekStart))
                    }
                    Text(tdCardHeadline(card))
                        .font(.title3.weight(.semibold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 4) { dots; baseLine.padding(.leading, 6) }
                        VStack(alignment: .leading, spacing: 6) { dots; baseLine }
                    }
                    if let line = tdSuspiciousLine(card) {
                        HStack(alignment: .top, spacing: 10) {
                            VKGlossIcon(symbol: "questionmark", hue: VK.terheles, size: 13, art: "ikon-question").frame(width: 26, height: 26)
                            Text(line).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(VK.terheles.opacity(0.1)))
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja a heti tanulást")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { buttons }
                VStack(spacing: 10) { buttons }
            }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background { VKGlass() }
        .vkTint(VK.regen, strength: 0.22)
    }

    private var dots: some View {
        HStack(spacing: 4) {
            ForEach(0..<7, id: \.self) { i in
                Circle().fill(i < card.usableDays ? VK.better : VK.track).frame(width: 9, height: 9)
            }
        }
        .accessibilityLabel("\(card.usableDays) jó nap a hétből")
    }

    private var baseLine: some View {
        Text("\(tdKcal(card.appliedBaseKcal - card.stepKcal)) → \(tdKcal(card.appliedBaseKcal)) kcal")
            .font(.footnote.weight(.semibold)).foregroundStyle(VK.ink2)
    }

    @ViewBuilder private var buttons: some View {
        Button(action: onOpen) {
            Label("Megnézem", systemImage: "arrow.right").font(.subheadline.weight(.semibold))
                .foregroundStyle(VK.ground).frame(maxWidth: .infinity, minHeight: 46)
                .background(Capsule().fill(VK.fg))
        }
        .buttonStyle(.plain)
        Button(action: onDismiss) {
            Text("Rendben").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(Capsule().fill(VK.fg.opacity(0.08)).overlay(Capsule().strokeBorder(VK.fg.opacity(0.16))))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Elrejti a kártyát")
    }
}
