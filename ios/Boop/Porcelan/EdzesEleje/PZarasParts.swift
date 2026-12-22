import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the closing page's building blocks: one section shape, and the few kinds of rows inside it.

/// A part of the closing page: its title (and a quiet line), and one white card under it. The rows bring their own
/// vertical padding and the hairlines run between them, so every card has the same edge and rhythm.
struct PZarasSection<Content: View>: View {
    let title: String
    let line: String?
    @ViewBuilder let content: Content
    init(_ title: String, line: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title; self.line = line?.isEmpty == true ? nil : line; self.content = content()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            // Capped: at the two largest sizes „megdolgoztattál" would break inside the word.
            PCGroupHead(title, line: line).padding(.horizontal, 4).dynamicTypeSize(...DynamicTypeSize.accessibility3)
            VStack(alignment: .leading, spacing: 0) { content }
                .padding(.horizontal, PC.tilePadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background { PCRaised(radius: PC.tileRadius) }
        }
    }
}

/// `CeremonyArrival` where there is a pass; the settled part where there is none.
struct PZarasArrival: ViewModifier {
    let pass: CeremonyPass?
    let from: Double, length: Double
    func body(content: Content) -> some View {
        if let pass { content.modifier(CeremonyArrival(pass: pass, from: from, length: length, rise: 18)) } else { content }
    }
}

/// What is his from now on: a medal a row, the value in gold (gold is a record's alone).
struct PZarasRecords: View {
    let records: [WorkoutRecord]
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        ForEach(Array(records.enumerated()), id: \.offset) { i, record in
            if i > 0 { PCRule(inset: 0) }
            HStack(spacing: 14) {
                PCSymbol("medal.fill", size: 28).frame(width: 36).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(record.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    if let label = record.label { Text(label).font(PCFont.footnote).foregroundStyle(PC.ink2) }
                    if type.isAccessibilitySize { value(record) }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                if !type.isAccessibilitySize { value(record) }
            }
            .padding(.vertical, 14)
            .accessibilityElement(children: .combine)
        }
    }

    private func value(_ record: WorkoutRecord) -> some View {
        VStack(alignment: type.isAccessibilitySize ? .leading : .trailing, spacing: 2) {
            Text(record.value).font(PCFont.number(19, .semibold, relativeTo: .headline)).foregroundStyle(PEleje.goldText)
            if let before = record.before { Text("előtte \(before)").font(PCFont.footnote).foregroundStyle(PC.ink2) }
        }
    }
}

/// Numbers in equal columns, split by hairlines; at large text one under the other.
struct PZarasCells: View {
    let cells: [PZarasCell]
    var columns = 2
    var pass: CeremonyPass?
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let per = type.isAccessibilitySize ? 1 : columns
        let rows = stride(from: 0, to: cells.count, by: per).map { Array(cells[$0..<min($0 + per, cells.count)]) }
        ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
            if i > 0 { PCRule(inset: 0) }
            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(row.enumerated()), id: \.offset) { j, cell in
                    if j > 0 { Rectangle().fill(PC.hairline).frame(width: 1).padding(.trailing, 16).accessibilityHidden(true) }
                    one(cell)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 16)
        }
    }

    private func one(_ cell: PZarasCell) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            if let symbol = cell.symbol {
                // One seat for every picture (the stack is drawn wide): the values under them share a line.
                PCSymbol(symbol, size: symbol == "square.stack.fill" ? 15 : 20).frame(width: 32, height: 28).padding(.bottom, 4)
            }
            value(cell)
                .font(PCFont.number(cell.symbol == nil ? 21 : 26, .semibold, relativeTo: .title2)).monospacedDigit()
                .foregroundStyle(cell.tone == .better ? PC.better : cell.tone == .worse ? PC.worse : PC.ink)
                .lineLimit(1).minimumScaleFactor(0.55)
            Text(cell.label).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(cell.spoken)
    }

    /// Counts up with the pass; the final number is what is spoken.
    @ViewBuilder private func value(_ cell: PZarasCell) -> some View {
        if let pass, let count = cell.count {
            TimelineView(.animation(paused: pass.paused)) { timeline in
                let p = CeremonyClock.ramp(pass.time(at: timeline.date), from: CeremonyClock.cards, length: 0.6)
                Text(ceremonyNumber(Int((Double(count) * p).rounded())) + cell.unit)
            }
        } else {
            Text(cell.value)
        }
    }
}

/// Every exercise he did: the name, its muscle and set count, and the sets in three equal columns.
struct PZarasExercises: View {
    let exercises: [MovementBlock.Exercise]
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        ForEach(Array(exercises.enumerated()), id: \.offset) { i, ex in
            if i > 0 { PCRule(inset: 0) }
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ex.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                        Text([ex.muscle.map { muscleName($0).capitalizedFirst }, "\(ex.sets.count) szett"]
                            .compactMap { $0 }.joined(separator: " · "))
                            .font(PCFont.footnote).foregroundStyle(PC.ink2)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if ex.record { PCSymbol("medal.fill", size: 22).accessibilityLabel("új csúcs") }
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: type.isAccessibilitySize ? 1 : 3),
                          spacing: 8) {
                    ForEach(Array(ex.sets.enumerated()), id: \.offset) { _, s in
                        Text(PZarasFacts.set(s))
                            .font(PCFont.number(14, .medium, relativeTo: .footnote)).monospacedDigit().foregroundStyle(PC.ink)
                            .lineLimit(1).minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity).padding(.horizontal, 6).padding(.vertical, 8)
                            .background { PCPressed(radius: 12) }
                    }
                }
            }
            .padding(.vertical, 16)
            .accessibilityElement(children: .combine)
        }
    }
}

/// The body map over its own list: a muscle a line, the bars starting and ending at the same place.
struct PZarasMuscles: View {
    struct Row { let name: String, value: String, level: Double }
    let heat: [NKBodyHeat]
    let rows: [Row]
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        NKBodyMap(heat, hue: .mozgas, views: .both)
            .frame(height: 210).frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .accessibilityHidden(true)
        PCRule(inset: 0)
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 14) {
            ForEach(rows, id: \.name) { row in
                if type.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(row.name), \(row.value)").font(PCFont.body).foregroundStyle(PC.ink)
                        bar(row)
                    }
                } else {
                    GridRow {
                        Text(row.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                            .accessibilityLabel("\(row.name), \(row.value)")
                        bar(row).accessibilityHidden(true)
                        Text(row.value).font(PCFont.footnote).monospacedDigit().foregroundStyle(PC.ink2)
                            .gridColumnAlignment(.trailing).accessibilityHidden(true)
                    }
                }
            }
        }
        .padding(.vertical, 18)
    }

    private func bar(_ row: Row) -> some View {
        PCBar(fraction: min(1, max(0, row.level)), hue: PEleje.hue, height: 8)
    }
}

/// One load: its name and its word on a line, the bar under it, and a sentence where there is one.
struct PZarasBarRow {
    let name: String, value: String
    let level: Double?
    var line: String?
}

struct PZarasBars: View {
    let rows: [PZarasBarRow]
    var body: some View {
        ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
            if i > 0 { PCRule(inset: 0) }
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(row.name).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    Spacer(minLength: 8)
                    Text(row.value).font(PCFont.body).foregroundStyle(PC.ink2)
                }
                if let level = row.level {
                    PCBar(fraction: min(1, max(0, level)), hue: PEleje.hue, height: 8).accessibilityHidden(true)
                }
                if let line = row.line {
                    Text(line).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 16)
            .accessibilityElement(children: .combine)
        }
    }
}
