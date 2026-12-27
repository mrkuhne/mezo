import SwiftUI
import BoopCore
import BoopDesign

// Ma in Porcelán — the day in clock order, at the bottom of the page.

// MARK: - Timeline

/// The day in clock order, on a rail: flat text, because nothing here opens anything (read-only is never raised).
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
                    ForEach(Array(entries.enumerated()), id: \.element.id) { i, e in
                        row(e, first: i == 0, last: i == entries.count - 1)
                    }
                }
            }
        }
    }

    @ViewBuilder private func row(_ e: TimelineEntry, first: Bool, last: Bool) -> some View {
        // at the largest sizes the rail goes: time, title and number under each other, so nothing breaks
        if typeSize.isAccessibilitySize { stackedRow(e) } else { railRow(e, first: first, last: last) }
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

    private func railRow(_ e: TimelineEntry, first: Bool, last: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(e.time).font(PCFont.number(13, .semibold, relativeTo: .caption)).foregroundStyle(PC.ink3)
                .frame(width: 44, alignment: .trailing).padding(.top, 11)
            // the rail and its bead
            ZStack(alignment: .top) {
                Rectangle().fill(PC.hairline).frame(width: 2)
                    .padding(.top, first ? 18 : 0).padding(.bottom, last ? 30 : 0)
                seat(e)
            }
            .frame(width: 36)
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
            .padding(.top, 9).padding(.bottom, 14)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(e.time), \(e.title)\(e.planned ? ", tervezett" : ""). \(e.detail)")
    }

    private func seat(_ e: TimelineEntry) -> some View {
        let hue = e.kind.pcHue
        // a check-in still ahead is a thing to fill in; the tick is kept for the done one
        return PCSymbol(e.kind == .checkin && e.planned ? "pencil" : e.kind.pcSymbol, size: 14)
            .foregroundStyle(e.planned ? PC.ink3 : hue.text)
            .frame(width: 36, height: 36)
            .background {
                if e.planned {
                    Circle().fill(PCSkin.ma.ground).overlay(Circle().strokeBorder(PC.ink3.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])))
                } else {
                    // on the open ground, over the line of the day: opaque, with the edge but no cast shadow
                    Circle().fill(PC.tile).overlay(PCSeatDisc(fill: hue.soft, size: 36)).environment(\.pcSeatLift, false)
                }
            }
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
