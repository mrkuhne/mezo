import SwiftUI
import BoopCore
import BoopDesign

// The upper panels of the Étel face (`TSEtelFace.swift`, mezo-r36n9.432, round 2): jobs, the meal photo cards and the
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
        TSPanel {
            VStack(alignment: .leading, spacing: TS.stack) {
                ForEach(cards) { card in
                    row(card).tsEtelInner()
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
                Image(systemName: icon(card)).font(.body).foregroundStyle(TS.blushText)
                    .frame(width: 38, height: 38)
                    .background { TSPebble(seed: 3).fill(TS.blush.opacity(0.35)) }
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
                    if card.state.tsNeedsLine {
                        Text(verbatim: kajaJobLine(card, online: online)).font(TSType.small).foregroundStyle(TS.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .accessibilityElement(children: .combine)
            actions(card)
                .padding(.leading, typeSize.isAccessibilitySize ? 0 : 50)
        }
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
                    .fill(LinearGradient(colors: [TS.sage.opacity(0), TS.sage, TS.sage.opacity(0)],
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

// MARK: - Mai étkezések: photo cards of the meals, or the whole day hour by hour (a segment switches)

struct TSEtelMeals: View {
    let model: KVModel
    @Binding var gridOpen: Bool
    let onMeal: (UUID) -> Void
    let onAdd: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The panel's id: the past day's „Étkezés rögzítése" scrolls here, to the hours.
    static let gridID = "etel.grid"

    var body: some View {
        TSPanel {
            VStack(alignment: .leading, spacing: TS.stack) {
                TSSegment([(false, "Étkezések"), (true, "Óránként")], selected: gridOpen) { gridOpen = $0 }
                if gridOpen {
                    TSEtelHourGrid(model: model, onMeal: onMeal, onAdd: onAdd)
                } else if model.meals.isEmpty {
                    Image(systemName: "fork.knife").font(.title2).foregroundStyle(TS.ink3)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .tsEtelInner()
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(model.isToday
                            ? "Még nem rögzítettél ma. Az órák melletti plusz jellel bármikorra beírhatod."
                            : "Erre a napra nincs rögzített étkezés.")
                } else {
                    let columns = typeSize.isAccessibilitySize
                        ? [GridItem(.flexible())]
                        : [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(model.meals) { m in
                            TSEtelMealCard(meal: m) { onMeal(m.id) }
                        }
                    }
                }
            }
        }
        .id(TSEtelMeals.gridID)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(model.isToday ? "Mai étkezések" : "A nap étkezései")
    }
}

/// One meal as a photo card (no photo on the day read, so the soft painted leaf is the picture): its time as the
/// eyebrow, the name, energy and macros, the score as a small round badge. A tap opens the meal page.
struct TSEtelMealCard: View {
    let meal: KVMeal
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    Text(verbatim: KVModel.time(meal.hour)).font(TSType.panel).tracking(0.9).monospacedDigit()
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background { Capsule().fill(.ultraThinMaterial) }
                    Spacer(minLength: 4)
                    if let score = meal.score {
                        Text(verbatim: String(score)).font(.footnote.weight(.semibold)).monospacedDigit()
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background { Circle().fill(.ultraThinMaterial) }
                            .overlay { Circle().strokeBorder(.white.opacity(0.5), lineWidth: 1) }
                    }
                }
                .environment(\.colorScheme, .dark)
                Spacer(minLength: 0)
                Text(verbatim: meal.name).font(.headline).foregroundStyle(.white)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: "\(huInt(meal.kcal)) kcal").font(TSType.small.weight(.semibold)).monospacedDigit()
                    HStack(spacing: 8) {
                        macro(.protein, meal.p)
                        macro(.carbs, meal.c)
                        macro(.fat, meal.f)
                    }
                }
                .foregroundStyle(.white.opacity(0.92))
            }
            .padding(TS.pad)
            .frame(maxWidth: .infinity, minHeight: 170, alignment: .leading)
            .background {
                Color.clear
                    .overlay { TSIllustration(.leaf, radius: 0) }
                    .overlay {
                        LinearGradient(colors: [.black.opacity(0.0), .black.opacity(0.12), .black.opacity(0.55)],
                                       startPoint: .top, endPoint: .bottom)
                    }
            }
            .clipShape(shape)
            .overlay { shape.strokeBorder(.white.opacity(0.45), lineWidth: 1) }
            .shadow(color: Color(red: 0.18, green: 0.24, blue: 0.27).opacity(0.12), radius: 12, y: 6)
            .contentShape(shape)
        }
        .buttonStyle(TSPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(KVModel.time(meal.hour)), \(meal.name), \(meal.kcal) kilokalória, fehérje \(meal.p), szénhidrát \(meal.c), zsír \(meal.f) gramm"
                            + (meal.score.map { ", pontszám \($0)" } ?? ""))
        .accessibilityHint("Megnyitja az étkezést")
        .accessibilityAddTraits(.isButton)
    }
}

extension TSEtelMealCard {
    /// One macro: its icon (the page-wide set) and the grams, on one line; three of them sit on one grid.
    fileprivate func macro(_ m: TSMacro, _ grams: Int) -> some View {
        HStack(spacing: 3) {
            Image(systemName: m.symbol).font(.caption2.weight(.semibold)).foregroundStyle(m.tint)
                .frame(width: 12)
            Text(verbatim: String(grams)).font(.caption).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
        .padding(.horizontal, TS.pad).padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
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
            TSRoundButton("plus", label: "Étkezés rögzítése \(h) órára", kind: .primary, size: 34) { onAdd(h) }
                .accessibilityHint("Megnyitja a rögzítést erre az órára")
        }
        .frame(minHeight: 52)
    }
}


private extension PendingDraft.State {
    /// Only a failed job or a photo still on the phone keeps its explaining line on the card (round 4).
    var tsNeedsLine: Bool {
        switch self { case .failed, .photoWaiting: true; default: false }
    }
}
