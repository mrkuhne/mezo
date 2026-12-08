import SwiftUI
import BoopCore
import BoopDesign

// The Napok tab's day picker (mezo-r36n9.288.28, spec 2026-12-08 §7.4, the approved spike): no card, edge to edge, the
// day in the middle and its neighbours faint on both sides (the Sleep Cycle swipe). The pencil renames the day.

struct DayPager: View {
    let days: [DraftDay]
    /// Estimated minutes of a day (0 for a rest day).
    let minutes: (Int) -> Int
    /// The day whose workout runs now; its face says so.
    let runningIndex: Int?
    /// 0 = Monday, the device's calendar.
    let todayIndex: Int
    @Binding var selected: Int
    /// Renames a day; false = refused (empty or over 40 characters).
    let rename: (Int, String) -> Bool

    @State private var scroll: Int?
    @State private var width: CGFloat = 390
    @State private var renaming: Int?
    @State private var newName = ""
    @State private var renameNote: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(days: [DraftDay], minutes: @escaping (Int) -> Int, runningIndex: Int?, todayIndex: Int, selected: Binding<Int>,
         rename: @escaping (Int, String) -> Bool) {
        self.days = days; self.minutes = minutes; self.runningIndex = runningIndex; self.todayIndex = todayIndex
        _selected = selected; self.rename = rename
        _scroll = State(initialValue: selected.wrappedValue)
    }

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(Array(days.enumerated()), id: \.element.id) { i, day in
                    face(day, i)
                        .containerRelativeFrame(.horizontal)
                        .scrollTransition(.interactive, axis: .horizontal) { v, phase in
                            v.opacity(phase.isIdentity ? 1 : 0.32)
                                .scaleEffect(phase.isIdentity || reduceMotion ? 1 : 0.82)
                        }
                        .id(i)
                        .onTapGesture { if i != selected { withAnimation(reduceMotion ? nil : .snappy) { scroll = i } } }
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, width * 0.29, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $scroll)
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: scroll)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .onChange(of: scroll) { _, v in if let v, v != selected { selected = v } }
        .onChange(of: selected) { _, v in if scroll != v { scroll = v } }
        .frame(height: 150)
        .alert("A nap neve", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("például Felső A", text: $newName)
            Button("Mentés") { commit() }
            Button("Mégsem", role: .cancel) { renameNote = nil }
        } message: {
            Text(renameNote ?? "Így látod a hét sávjában és az edzés indításakor.")
        }
    }

    private func commit() {
        guard let i = renaming else { return }
        if rename(i, newName) {
            renameNote = nil
        } else {
            // Refused: the name asks again, with the reason.
            renameNote = "A nap neve 1 és 40 karakter között legyen."
            Task { try? await Task.sleep(for: .milliseconds(400)); renaming = i }
        }
    }

    private func face(_ day: DraftDay, _ i: Int) -> some View {
        let m = minutes(i)
        let rest = day.exercises.isEmpty
        let running = runningIndex == i
        let warnings = EditorRules.warnings(day).count
        return VStack(spacing: 6) {
            HStack(spacing: 5) {
                Text(day.name.uppercased()).font(.caption.weight(.bold).monospaced()).foregroundStyle(PlanInk.accent)
                if day.weekdayIndex == todayIndex {
                    Circle().fill(PlanInk.accent).frame(width: 5, height: 5).accessibilityLabel("ma")
                }
            }
            if rest {
                Text("Pihenőnap").font(.system(size: 30, weight: .semibold, design: .serif)).foregroundStyle(VK.ink2)
                    .lineLimit(1).minimumScaleFactor(0.6)
            } else {
                Button { newName = day.title; renameNote = nil; renaming = i } label: {
                    HStack(spacing: 6) {
                        Text(day.title).font(.system(size: 30, weight: .semibold, design: .serif)).foregroundStyle(VK.ink)
                            .lineLimit(1).minimumScaleFactor(0.6)
                        Image(systemName: "pencil").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3)
                    }
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(i != selected)
                .accessibilityLabel("\(day.title), átnevezés")
            }
            HStack(spacing: 6) {
                ForEach(0..<6, id: \.self) { k in
                    Capsule().fill(Double(k) < Double(m) / 12 ? PlanInk.accent : VK.track).frame(width: 14, height: 4)
                }
            }
            .accessibilityHidden(true)
            HStack(spacing: 6) {
                Text(running ? "most fut" : (rest ? "nincs edzés" : "kb. \(m) perc")).font(.caption)
                    .foregroundStyle(running ? PlanInk.warn : VK.ink2)
                if warnings > 0 {
                    Image(systemName: "exclamationmark.triangle.fill").font(.caption2).foregroundStyle(PlanInk.warn)
                        .accessibilityLabel("\(warnings) figyelmeztetés")
                }
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
}
