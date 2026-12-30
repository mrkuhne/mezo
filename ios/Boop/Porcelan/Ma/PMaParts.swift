import SwiftUI
import BoopCore
import BoopDesign

// Ma in Porcelán — the day in clock order, at the bottom of the page.

// MARK: - Timeline

/// The day in clock order: flat text, because nothing here opens anything (read-only is never raised).
struct PMaTimeline: View {
    let entries: [TimelineEntry]
    var brief: Brief?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if entries.isEmpty {
                Text("Ma még nem történt semmi.").font(PCFont.body).foregroundStyle(PC.ink2)
            } else {
                VStack(spacing: 0) {
                    ForEach(entries) { e in
                        row(e)
                    }
                }
            }
        }
    }

    @ViewBuilder private func row(_ e: TimelineEntry) -> some View {
        // at the largest sizes the columns go: time, title and number under each other, so nothing breaks
        if typeSize.isAccessibilitySize { stackedRow(e) } else { columnRow(e) }
    }

    private func stackedRow(_ e: TimelineEntry) -> some View {
        // the name gets the whole width, so a long word is not broken in the middle
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                seat(e)
                Text(e.time).font(PCFont.number(13, .semibold, relativeTo: .caption)).foregroundStyle(PC.ink2)
            }
            Text(e.title).font(PCFont.bodyStrong).foregroundStyle(e.planned ? PC.ink2 : PC.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let n = slept(e) {
                Text(n).font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(PCHue.sleep.text)
            } else if let m = meal(e) {
                Text("\(m.kcal) kcal").font(PCFont.number(13, .medium, relativeTo: .caption)).foregroundStyle(PC.ink2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 18)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(e.time), \(e.title)\(e.planned ? ", tervezett" : ""). \(e.detail)")
    }

    private func columnRow(_ e: TimelineEntry) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(e.time).font(PCFont.number(13, .semibold, relativeTo: .caption)).foregroundStyle(PC.ink3)
                .frame(width: 44, alignment: .trailing).padding(.top, 11)
            seat(e)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(e.title).font(PCFont.bodyStrong).foregroundStyle(e.planned ? PC.ink2 : PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    // one number at the end of the row; the details are spoken and live on their own pages
                    if let n = slept(e) {
                        Text(n).font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(PCHue.sleep.text)
                    } else if let m = meal(e) {
                        Text("\(m.kcal) kcal").font(PCFont.number(13, .medium, relativeTo: .caption)).foregroundStyle(PC.ink2)
                    }
                }
            }
            .padding(.top, 8).padding(.bottom, 14)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(e.time), \(e.title)\(e.planned ? ", tervezett" : ""). \(e.detail)")
    }

    private func seat(_ e: TimelineEntry) -> some View {
        let hue = e.kind.pcHue
        // a check-in still ahead is a thing to fill in; the tick is kept for the done one
        return PCSymbol(e.kind == .checkin && e.planned ? "pencil" : e.kind.pcSymbol, size: 19)
            .foregroundStyle(e.planned ? PC.ink3 : hue.text)
            .frame(width: 36, height: 36)
            .opacity(e.planned ? 0.6 : 1)
            .accessibilityHidden(true)
    }

    private func meal(_ e: TimelineEntry) -> Brief.Meal? {
        guard e.kind == .meal, let brief, let i = Int(e.id.dropFirst("meal-".count)), brief.day.meals.indices.contains(i) else { return nil }
        return brief.day.meals[i]
    }

    /// How long the night was, on the sleep entry. The Alvás score is on its ring at the top, not here again.
    private func slept(_ e: TimelineEntry) -> String? {
        guard e.kind == .sleep else { return nil }
        if let night = brief?.day.sleep { return sleepDuration(night.totalMin) }
        let length = e.detail.components(separatedBy: " · ").first ?? ""
        return length.isEmpty ? nil : length
    }
}

extension TimelineEntry.Kind {
    var pcSymbol: String {
        switch self {
        case .sleep: "moon.fill"
        case .checkin: "checkmark"
        case .meal: "fork.knife"
        case .workout: "dumbbell.fill"
        case .sport: "figure.run"
        case .bedtime: "bed.double.fill"
        }
    }
    var pcHue: PCHue {
        switch self {
        case .sleep, .bedtime: .sleep
        case .checkin: .recovery
        case .meal: .food
        case .workout, .sport: .load
        }
    }
}
