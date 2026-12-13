import SwiftUI
import BoopCore
import BoopDesign

// The glance-adjacent sections of the Étel face (`TSEtelFace.swift`, mezo-r36n9.432): jobs, the day's meals and the
// hour grid. Each is a pure view of the day (`KVModel`) and the host's routes; nothing here loads, saves or presents.

// MARK: - Jobs: what Atlas is analysing, or has finished and waits for one look

/// The old job cards as calm rows in one shore card, with the same actions and the same discard confirmation.
struct TSEtelJobs: View {
    let cards: [PendingDraft]
    let online: Bool
    let onAction: (PendingCardAction, PendingDraft) -> Void
    @State private var discarding: PendingDraft?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        TSCard(padding: 16) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(cards.enumerated()), id: \.element.id) { i, card in
                    if i > 0 { TSEtelDivider(inset: 50).padding(.vertical, 4) }
                    row(card)
                }
            }
        }
        .confirmationDialog("Biztosan elveted? A kártya és a fotó véglegesen törlődik.",
                            isPresented: Binding(get: { discarding != nil }, set: { if !$0 { discarding = nil } }),
                            titleVisibility: .visible) {
            Button("Elvetem", role: .destructive) { if let c = discarding { onAction(.discard, c) }; discarding = nil }
            Button("Mégsem", role: .cancel) { discarding = nil }
        }
    }

    private func row(_ card: PendingDraft) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icon(card)).font(.body).foregroundStyle(TS.ochreText)
                    .frame(width: 38, height: 38)
                    .background { TSPebble(seed: 3).fill(TS.ochre.opacity(0.16)) }
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(label(card)).tsEyebrow(TS.ink2)
                        Spacer(minLength: 8)
                        Text(card.capturedAt, format: .dateTime.hour().minute())
                            .font(TSType.small).monospacedDigit().foregroundStyle(TS.ink2)
                    }
                    Text(verbatim: kajaJobTitle(card)).font(TSType.bodyStrong).foregroundStyle(TS.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: kajaJobLine(card, online: online)).font(TSType.small).foregroundStyle(TS.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
            actions(card)
                .padding(.leading, typeSize.isAccessibilitySize ? 0 : 50)
        }
        .padding(.vertical, 8)
    }

    @ViewBuilder private func actions(_ card: PendingDraft) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                                                  : AnyLayout(HStackLayout(spacing: 10))
        switch card.state {
        case .waiting:
            if online { TSEtelJobProgress() }
        case .ready:
            layout {
                TSButton("Megnézem", kind: .secondary, wide: false) { onAction(.edit, card) }
                    .accessibilityHint("Megnyitja az elemzést, hogy átnézd és elmentsd")
                TSButton("Elvetem", kind: .blush, wide: false) { discarding = card }
                    .accessibilityHint("Törli a kártyát és a fotót, előtte rákérdez")
            }
        case .failed:
            layout {
                TSButton("Újra", kind: .secondary, wide: false) { onAction(.retry, card) }
                    .accessibilityHint("Újra elküldi elemzésre")
                TSButton("Elvetem", kind: .blush, wide: false) { discarding = card }
                    .accessibilityHint("Törli a kártyát és a fotót, előtte rákérdez")
            }
        case .photoWaiting:
            TSButton("Fotó feltöltése", kind: .secondary, wide: false) { onAction(.retryPhoto, card) }
                .accessibilityHint("Újra megpróbálja feltölteni a fotót")
        }
    }

    private func icon(_ card: PendingDraft) -> String {
        switch card.state {
        case .waiting: online ? "sparkles" : "wifi.slash"
        case .ready: "checkmark.circle"
        case .failed: "exclamationmark.triangle"
        case .photoWaiting: "photo"
        }
    }

    private func label(_ card: PendingDraft) -> String {
        switch card.state {
        case .waiting: online ? "Atlas elemzi" : "A telefonon van"
        case .ready: "Kész · jóváhagyásra vár"
        case .failed: "Nem sikerült"
        case .photoWaiting: "A fotó még a telefonon van"
        }
    }
}

/// A calm moving line while Atlas works; a still line under Reduce Motion.
struct TSEtelJobProgress: View {
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var phase: CGFloat = -0.4
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(TS.track)
                Capsule()
                    .fill(LinearGradient(colors: [TS.ochre.opacity(0), TS.ochre, TS.ochre.opacity(0)],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * 0.4)
                    .offset(x: still ? geo.size.width * 0.3 : geo.size.width * phase)
            }
        }
        .frame(height: 4)
        .clipShape(Capsule())
        .onAppear {
            guard !still else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: false)) { phase = 1.0 }
        }
        .accessibilityElement()
        .accessibilityLabel("Atlas elemzi az étkezést")
    }
}

// MARK: - Mai étkezések: the hours with meals first, the full day one tap away

struct TSEtelMeals: View {
    let model: KVModel
    @Binding var gridOpen: Bool
    let onMeal: (UUID) -> Void
    let onAdd: (Int) -> Void
    /// The fold's id: the past day's „Étkezés rögzítése" scrolls here.
    static let gridID = "etel.grid"

    var body: some View {
        VStack(alignment: .leading, spacing: TS.gap) {
            TSSectionHead(model.isToday ? "Mai étkezések" : "A nap étkezései")
            if model.meals.isEmpty {
                Text(model.isToday ? "Még nem rögzítettél ma. Az órák melletti + jellel bármikorra beírhatod."
                                   : "Erre a napra nincs rögzített étkezés.")
                    .font(TSType.label).foregroundStyle(TS.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(model.meals.enumerated()), id: \.element.id) { i, m in
                        if i > 0 { TSEtelDivider(inset: 56) }
                        TSEtelMealRow(meal: m, seed: i) { onMeal(m.id) }
                    }
                }
            }
            TSFold("Teljes nap óránként", open: $gridOpen) {
                TSEtelHourGrid(model: model, onMeal: onMeal, onAdd: onAdd)
            }
            .id(TSEtelMeals.gridID)
        }
    }
}

/// One meal: its time, what it was, its energy and macros, its score as a small tarn. A tap opens the meal page.
struct TSEtelMealRow: View {
    let meal: KVMeal
    let seed: Int
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                             : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        Button(action: action) {
            layout {
                Text(verbatim: KVModel.time(meal.hour)).font(TSType.small.weight(.semibold)).monospacedDigit()
                    .foregroundStyle(TS.ink2)
                    .frame(minWidth: 44, alignment: .leading)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: tsEtelOutline(meal.icon)).font(.footnote).foregroundStyle(TS.ochreText)
                        Text(verbatim: meal.name).font(TSType.bodyStrong).foregroundStyle(TS.ink)
                            .lineLimit(stacked ? nil : 2).multilineTextAlignment(.leading)
                    }
                    Text(verbatim: "\(huInt(meal.kcal)) kcal · F \(meal.p) g · Sz \(meal.c) g · Zs \(meal.f) g")
                        .font(TSType.small).monospacedDigit().foregroundStyle(TS.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: stacked ? nil : CGFloat.infinity, alignment: .leading)
                TSEtelMiniTarn(score: meal.score, seed: seed)
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(TSPressStyle())
        .accessibilityLabel("\(KVModel.time(meal.hour)), \(meal.name), \(meal.kcal) kilokalória, fehérje \(meal.p), szénhidrát \(meal.c), zsír \(meal.f) gramm"
                            + (meal.score.map { ", pontszám \($0)" } ?? ""))
        .accessibilityHint("Megnyitja az étkezést")
    }
}

/// A meal's 0–100 score as a small tarn ("–" when it has none).
struct TSEtelMiniTarn: View {
    let score: Int?
    let seed: Int
    var body: some View {
        TSDepthGauge(value: score.map { Double($0) / 100 }, tint: TS.ochre, rings: 3, seed: Double(seed) * 0.9 + 0.4,
                     size: 44) {
            Text(verbatim: score.map(String.init) ?? "–").font(.footnote.weight(.semibold)).monospacedDigit()
                .foregroundStyle(score == nil ? TS.ink2 : TS.ink)
                .minimumScaleFactor(0.7)
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityHidden(true)
    }
}

/// The whole day 06:00–22:00, one row per hour: the meals of that hour and its „+". Today the current hour says
/// „most"; an hour's „+" backdates as the old grid did (the host's `at(_:)` decides).
struct TSEtelHourGrid: View {
    let model: KVModel
    let onMeal: (UUID) -> Void
    let onAdd: (Int) -> Void

    var body: some View {
        let byHour = Dictionary(grouping: model.meals) { min(max(Int($0.hour), 6), 22) }
        let now = model.nowHour.map { Int($0) }
        VStack(spacing: 0) {
            ForEach(6..<23, id: \.self) { h in
                if h > 6 { TSEtelDivider() }
                row(h, meals: byHour[h] ?? [], now: now == h)
            }
        }
    }

    private func row(_ h: Int, meals: [KVMeal], now: Bool) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: String(format: "%02d:00", h)).font(TSType.small.weight(now ? .semibold : .regular))
                    .monospacedDigit().foregroundStyle(now ? TS.sageText : TS.ink2)
                if now {
                    Text("most").font(.caption2.weight(.semibold)).foregroundStyle(TS.sageText)
                }
            }
            .frame(minWidth: 52, alignment: .leading)
            .accessibilityElement(children: .combine)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(meals) { m in
                    Button { onMeal(m.id) } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(verbatim: m.name).font(TSType.label).foregroundStyle(TS.ink).lineLimit(2)
                                .multilineTextAlignment(.leading)
                            Text(verbatim: "\(huInt(m.kcal)) kcal").font(TSType.small).monospacedDigit()
                                .foregroundStyle(TS.ink2)
                        }
                        .frame(minHeight: TS.touch, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(TSPressStyle())
                    .accessibilityLabel("\(KVModel.time(m.hour)), \(m.name), \(m.kcal) kilokalória" + (m.score.map { ", pontszám \($0)" } ?? ""))
                    .accessibilityHint("Megnyitja az étkezést")
                }
            }
            Spacer(minLength: 8)
            Button { onAdd(h) } label: {
                Image(systemName: "plus").font(.body.weight(.regular)).foregroundStyle(TS.sageText)
                    .frame(width: 36, height: 36)
                    .background { TSPebble(seed: h).fill(TS.sageSoft) }
                    .frame(width: TS.touch, height: TS.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(TSPressStyle())
            .accessibilityLabel("Étkezés rögzítése \(h) órára")
            .accessibilityHint("Megnyitja a rögzítést erre az órára")
        }
        .frame(minHeight: 52)
    }
}
