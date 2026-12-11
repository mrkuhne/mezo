import SwiftUI
import BoopCore
import BoopDesign

/// Where a derived habit's „Rögzítem" leads: the room that records the thing it is measured from.
enum SzLogTarget: Equatable {
    case weight, workout, breakfast, sleep

    static func of(metric: String) -> SzLogTarget? {
        switch metric {
        case "weight_logged_today": .weight
        case "training_done_today": .workout
        case "breakfast_protein": .breakfast
        case "sleep_wake_window": .sleep
        default: nil
        }
    }

    var room: RoomEntry {
        switch self {
        case .weight: RoomEntry(.suly)
        case .workout: RoomEntry(.mozgas)
        case .breakfast: RoomEntry(.fuel)
        case .sleep: RoomEntry(.alvas)
        }
    }
}

extension SzHue {
    var color: Color { self == .evening ? VK.alvas : VK.terheles }
    var color2: Color { self == .evening ? VK.alvas2 : VK.terheles2 }
    var text: Color { self == .evening ? VKHue.alvas.text : VKHue.terheles.text }
    var art: String { self == .evening ? "ikon-evening" : "ikon-morning" }
    var perfect: String { self == .evening ? "Tökéletes este" : "Tökéletes reggel" }
}

extension SzHabitView {
    /// The drawn icon of the habit: by what it measures, then by its words, then by its chain.
    func art(_ hue: SzHue) -> String {
        switch metric {
        case "sleep_wake_window": return "ikon-sleep-time"
        case "bedtime_next_day": return "ikon-bed"
        case "weight_logged_today": return "ikon-weight"
        case "no_stim_after", "stim_intake_today": return "ikon-caffeine"
        case "breakfast_protein": return "meal-breakfast"
        case "last_meal_before": return "ikon-facts"
        case "ritual_closed", "intention_reflected", "intention_focus_set": return "ikon-journal"
        default: break
        }
        let t = title.lowercased()
        if t.contains("víz") { return "water" }
        if t.contains("reggeli") || t.contains("étel") { return "meal-breakfast" }
        if t.contains("fény") || t.contains("nap") && hue == .morning { return "ikon-morning" }
        if t.contains("képernyő") || t.contains("olvas") || t.contains("napló") { return "ikon-journal" }
        if t.contains("lefekv") || t.contains("alv") { return "ikon-bed" }
        return hue.art
    }

    /// The quiet line under a habit that ticks itself: what it is read from.
    var sourceLine: String? {
        switch timing {
        case .endOfDay: return "este dől el"
        case .nextMorning: return "holnap reggel az alvásodból derül ki"
        case .now: break
        }
        guard derived else { return nil }
        switch metric {
        case "weight_logged_today": return "a mérlegelésből pipálódik"
        case "breakfast_protein": return "az étkezés rögzítéséből pipálódik"
        case "training_done_today": return "az edzésből pipálódik"
        case "sleep_wake_window": return "az alvásodból pipálódik"
        case "ritual_closed": return "a napzárással pipálódik"
        case "intention_reflected", "intention_focus_set": return "a napi szándékodból pipálódik"
        default: return "adatból pipálódik"
        }
    }

    var accessibilityState: String {
        switch status {
        case .done: "kész"
        case .missed: "kimaradt"
        case .pending: timing == .now ? "még hátravan" : (sourceLine ?? "még hátravan")
        }
    }
}

/// The chain's filling ring: one segment per habit, done ones lit.
struct SzRing: View {
    let total: Int, done: Int, hue: Color
    var size: CGFloat = 56, line: CGFloat = 7
    var label: String? = nil
    @State private var shown = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            ForEach(0..<max(total, 1), id: \.self) { i in
                let gap = total > 1 ? 0.035 : 0, seg = 1.0 / Double(max(total, 1))
                Circle().trim(from: Double(i) * seg + gap / 2, to: Double(i + 1) * seg - gap / 2)
                    .stroke(i < shown ? hue : VK.track, style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: i < shown ? hue.opacity(0.45) : .clear, radius: 5)
            }
            Text(label ?? "\(done)/\(total)").font(.system(size: size * 0.27, weight: .bold, design: .rounded))
                .foregroundStyle(VK.ink).minimumScaleFactor(0.6)
        }
        .frame(width: size, height: size)
        .onAppear {
            if reduceMotion { shown = done } else { withAnimation(.spring(duration: 0.9).delay(0.3)) { shown = done } }
        }
        .onChange(of: done) { _, d in
            if reduceMotion { shown = d } else { withAnimation(.spring(duration: 0.5, bounce: 0.3)) { shown = d } }
        }
        .accessibilityElement().accessibilityLabel("\(done) kész a \(total)-ból")
    }
}

/// The forgiving streak: the count and this week's seven days, Monday first (forgiven = hollow ring).
struct SzStreakView: View {
    let streak: SzStreak?
    let hue: Color
    var compact = false

    var body: some View {
        let days = streak?.streakDays ?? 0
        VStack(alignment: compact ? .leading : .center, spacing: 5) {
            if days == 0, (streak?.bestStreakDays ?? 0) > 0 {
                Text("Kezdjük újra").font(compact ? .caption.weight(.semibold) : .subheadline.weight(.semibold))
                    .foregroundStyle(VK.ink2)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text("\(days)").font(.system(size: compact ? 17 : 26, weight: .bold, design: .rounded)).foregroundStyle(VK.ink)
                    Text("nap").font(compact ? .caption.weight(.semibold) : .subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                }
            }
            HStack(spacing: compact ? 3 : 5) {
                ForEach(Array(week.enumerated()), id: \.offset) { _, s in
                    let d: CGFloat = compact ? 6 : 9
                    switch s {
                    case .done: Circle().fill(hue).frame(width: d, height: d)
                    case .forgiven: Circle().strokeBorder(hue, lineWidth: 1.5).frame(width: d, height: d)
                    case .missed: Circle().fill(VK.worse.opacity(0.55)).frame(width: d, height: d)
                    case .skipped, .ahead: Circle().fill(VK.track).frame(width: d, height: d)
                    }
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(label(days))
    }

    private var week: [SzWeekState] {
        let w = streak?.week.map(\.state) ?? []
        return w.count == 7 ? w : Array(repeating: .ahead, count: 7)
    }

    private func label(_ days: Int) -> String {
        var s = days == 0 ? "Még nincs sorozat" : "\(days) napos sorozat"
        if streak?.forgivenThisWeek == true { s += ", egy kihagyást ezen a héten elengedtünk" }
        return s
    }
}
