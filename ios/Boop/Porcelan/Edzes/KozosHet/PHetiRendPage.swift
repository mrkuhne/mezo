import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — Heti rend (spec §5.3): the one editor of the week. On top the week itself, gym and sport on one
// time scale; under it one card per thing that repeats every week, then the one-off events.

struct HetiRendActions {
    var back: () -> Void = {}
    /// A new plan, or an edited one; throws when it could not be saved.
    var save: (SportPlan) async throws -> Void = { _ in }
    var delete: (SportPlan) async throws -> Void = { _ in }
    var undoDelete: () async throws -> Void = {}
    var saveGym: ([HetKondiNap]) async throws -> Void = { _ in }
    var saveEvent: (SportEvent) async throws -> Void = { _ in }
    var deleteEvent: (SportEvent) async throws -> Void = { _ in }
    var retry: () -> Void = {}
}

struct PHetiRendPage: View {
    /// nil = not read yet.
    let slots: [SportSlot]?
    /// The running mezociklus's days, also those without a time; empty = no block, then no gym card.
    let gym: [HetKondiNap]
    let events: [SportEvent]
    let today: String
    var offline = false
    var failed = false
    /// The sport just deleted, while it can be taken back.
    var removed: SportKind?
    let actions: HetiRendActions
    var startSheet: String?

    private enum Sheet: Identifiable {
        case sport(SportPlan), newSport, gym, event(SportEvent), newEvent
        var id: String {
            switch self {
            case .sport(let p): "s-\(p.sport)"
            case .newSport: "new"
            case .gym: "gym"
            case .event(let e): "e-\(e.id)"
            case .newEvent: "newEvent"
            }
        }
    }
    @State private var sheet: Sheet?
    @State private var undoing = false
    @State private var undoProblem: String?
    private var plans: [SportPlan] { SportPlan.cards(slots ?? []) }
    private var planGym: [SportPlanGym] { gym.compactMap(\.plan) }

    var body: some View {
        PMcPage(title: "Heti rend", onBack: actions.back) {
            EmptyView()
        } content: {
            if offline, slots != nil {
                PSportOffline(text: "Nincs net. A heti rendedet látod, módosítani kapcsolattal tudod.")
            }
            if slots == nil && (failed || offline) {
                PSportProblem(title: "A heti rendedet most nem érem el", text: hetNoData(offline), retry: actions.retry)
            } else if slots == nil {
                VStack(spacing: PC.gap) {
                    PCBone(height: 260, radius: PC.tileRadius).pcWide()
                    PCBone(height: 130, radius: PC.tileRadius).pcWide()
                    PCBone(height: 130, radius: PC.tileRadius).pcWide()
                }
                .accessibilityElement(children: .ignore).accessibilityLabel("Töltöm a heti rendedet")
            } else {
                PHetiRendWeek(slots: slots ?? [], gym: gym)
                every
                once
            }
        } foot: {
            EmptyView()
        }
        .sheet(item: $sheet) { s in
            sheetView(s).pcSheetStyle([.large])
        }
        #if DEBUG
        .task {
            guard let startSheet else { return }
            try? await Task.sleep(for: .milliseconds(600))
            sheet = switch startSheet {
            case "uj": .newSport
            case "kondi": .gym
            case "esemeny": events.first.map(Sheet.event)
            case "ujesemeny": .newEvent
            default: plans.first.map(Sheet.sport)
            }
        }
        #endif
    }

    // MARK: Minden héten

    private var every: some View {
        VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("Minden héten")
            VStack(spacing: PC.gap) {
                gymCard
                ForEach(plans) { p in
                    PHetiRendCard(sport: p, offline: offline) { sheet = .sport(p) }
                }
                if let removed {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            Text("\(removed.name) törölve").font(PCFont.body).foregroundStyle(PC.ink2)
                            Spacer(minLength: 8)
                            PCSecondaryButton("Visszavonás", symbol: "arrow.uturn.backward") { Task { await undo() } }
                                .disabled(undoing || offline).opacity(undoing || offline ? 0.45 : 1)
                        }
                        if let undoProblem {
                            Text(undoProblem).font(PCFont.body).foregroundStyle(PC.worseText).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.horizontal, 4)
                    .onAppear { undoProblem = nil; AccessibilityNotification.Announcement("\(removed.name) törölve. Visszavonhatod.").post() }
                }
                if firstFree != nil {
                    PCQuietButton(title: "Új sport", symbol: "plus") { sheet = .newSport }
                        .disabled(offline).opacity(offline ? 0.45 : 1)
                }
            }
        }
    }

    private func undo() async {
        guard !undoing else { return }
        undoing = true; undoProblem = nil
        defer { undoing = false }
        do { try await actions.undoDelete() } catch { undoProblem = "Most nem sikerült visszahozni. Próbáld újra." }
    }

    @ViewBuilder private var gymCard: some View {
        if !gym.isEmpty {
            let none = gym.filter { $0.time == nil }.count
            let same = Set(gym.map(\.time)).count <= 1
            let missing = none == 0 ? nil : none == gym.count ? "még nincs időpontja" : "\(none) napnak még nincs időpontja"
            PHetiRendCard(name: "Kondi", symbol: "dumbbell.fill", hue: PEdzes.gym, days: Set(gym.map(\.dayOfWeek)),
                 value: missing ?? (same ? hetClock(gym[0].time ?? "") : "naponként más"),
                 spoken: "Kondi, \(hetDaysSpoken(Set(gym.map(\.dayOfWeek)))), " + (missing ?? (same ? "\(hetClock(gym[0].time ?? ""))-kor" : "naponként más időpontban")),
                 hint: "Az időpontot itt állíthatod", offline: offline) { sheet = .gym }
        }
    }

    // MARK: Egyszeri események

    private var once: some View {
        VStack(alignment: .leading, spacing: 14) {
            PCGroupHead("Egyszeri események")
            VStack(spacing: PC.gap) {
                ForEach(events) { e in
                    Button { sheet = .event(e) } label: { PHetiRendEvent(event: e, opens: !offline) }
                        .buttonStyle(PCPress()).disabled(offline)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(sportEventDateLabel(e.date)), \(sportEventTitle(e)), \(hetClock(e.time)), \(hetSpan(e.durationMin))\(e.location.map { ", \($0)" } ?? "")")
                        .accessibilityHint("Megnyitja a szerkesztést").accessibilityAddTraits(.isButton)
                }
                PCQuietButton(title: "Új esemény", symbol: "plus") { sheet = .newEvent }
                    .accessibilityHint("Például egy torna vagy egy meccs, ami nem ismétlődik")
                    .disabled(offline).opacity(offline ? 0.45 : 1)
            }
        }
    }

    // MARK: Sheets

    /// Closes the sheet that saved, not one opened since.
    private func done(_ s: Sheet) { if sheet?.id == s.id { sheet = nil } }

    @ViewBuilder private func sheetView(_ s: Sheet) -> some View {
        switch s {
        case .sport(let p):
            PSportlapSheet(plan: p, isNew: false, slots: slots ?? [], gym: planGym,
                           save: { try await actions.save($0); done(s) }, delete: { try await actions.delete($0); done(s) })
        case .newSport:
            PSportlapSheet(plan: SportPlan(sport: (firstFree ?? .other).rawValue), isNew: true, slots: slots ?? [], gym: planGym,
                           save: { try await actions.save($0); done(s) }, delete: { _ in })
        case .gym:
            PKondiIdoSheet(days: gym, slots: slots ?? []) { try await actions.saveGym($0); done(s) }
        case .event(let e):
            PEsemenySheet(event: e, isNew: false, today: today, slots: slots ?? [], gym: planGym,
                          save: { try await actions.saveEvent($0); done(s) }, delete: { try await actions.deleteEvent($0); done(s) })
        case .newEvent:
            PEsemenySheet(event: SportEvent(id: "", date: sportAddDays(today, 7), time: "09:00", durationMin: 120, kind: "match",
                                            sport: plans.first?.sport ?? "volleyball"),
                          isNew: true, today: today, slots: slots ?? [], gym: planGym,
                          save: { try await actions.saveEvent($0); done(s) }, delete: { _ in })
        }
    }

    /// nil = every sport has its card: a new one would overwrite one of them.
    private var firstFree: SportKind? {
        let used = Set(plans.map(\.kind))
        return SportKind.chips.first { !used.contains($0) }
    }
}

/// What repeats every week, on one card: its days as dots and its time. The Heti rend and the Rutin's sport step.
struct PHetiRendCard: View {
    let name: String
    let symbol: String
    let hue: PCHue
    let days: Set<Int>
    let value: String
    let spoken: String
    let hint: String
    var offline = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PCTile(padding: PCCalm.padding) {
                VStack(alignment: .leading, spacing: 16) {
                    PCCardHead(fallback: symbol, hue: hue, name: name, end: offline ? .none : .chevron)
                    HetDayDots(days: days, hue: hue)
                    Text(value).font(PCFont.number(22, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                        .lineLimit(2).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(PCPress())
        .disabled(offline)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityHint(offline ? "" : hint)
        .accessibilityAddTraits(.isButton)
    }
}

extension PHetiRendCard {
    init(sport p: SportPlan, offline: Bool = false, action: @escaping () -> Void) {
        let value = p.perDay || p.varies ? "naponként más" : sportTerms(p.common)
        self.init(name: p.kind.name, symbol: HetAlkalom(id: "", date: "", sport: p.kind, name: "").symbol, hue: PEdzes.sport, days: p.chosen,
                  value: value, spoken: "\(p.kind.name), \(hetDaysSpoken(p.chosen)), \(value)", hint: "Megnyitja a szerkesztést",
                  offline: offline, action: action)
    }
}

/// Why there is nothing to show: no net and nothing kept, or the server is silent.
func hetNoData(_ offline: Bool) -> String { offline ? "Nincs net, és még nincs mit mutatnom." : "A szerver most nem válaszolt." }

func sportTerms(_ d: SportPlanDay) -> String { "\(hetClock(d.time)) · \(hetSpan(d.durationMin))" }

// MARK: - The week on one time scale

/// Seven columns from morning to evening: the gym rose, the sport blue, each block as tall as it is long.
struct PHetiRendWeek: View {
    let slots: [SportSlot]
    let gym: [HetKondiNap]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let height: CGFloat = 230

    private struct Block: Identifiable { let id: String; let from, to: Double; let gym: Bool; let kind: SportKind? }

    private func hour(_ t: String) -> Double {
        let p = t.split(separator: ":").compactMap { Double($0) }
        return p.count == 2 ? p[0] + p[1] / 60 : 0
    }
    /// What runs past midnight is drawn to the day's end.
    private func end(_ from: Double, _ minutes: Int) -> Double { min(24, from + Double(minutes) / 60) }
    private func blocks(_ d: Int) -> [Block] {
        let g = gym.filter { $0.dayOfWeek == d }.compactMap(\.plan).map {
            Block(id: "g\(d)\($0.time)", from: hour($0.time), to: end(hour($0.time), $0.durationMin), gym: true, kind: nil)
        }
        let s = slots.filter { $0.dayOfWeek == d }.map {
            Block(id: "s\($0.sport)\(d)\($0.time)", from: hour($0.time), to: end(hour($0.time), $0.durationMin), gym: false, kind: $0.sportKind)
        }
        return (g + s).sorted { $0.from < $1.from }
    }
    /// The scale: a waking day from six to ten, stretched when something falls outside it.
    private var span: (from: Double, to: Double) {
        let all = (0..<7).flatMap(blocks)
        return (min(6, all.map(\.from).min()?.rounded(.down) ?? 6), min(24, max(22, all.map(\.to).max()?.rounded(.up) ?? 22)))
    }
    private var marks: [Int] {
        let s = span
        return stride(from: Int(s.from.rounded(.up)), through: Int(s.to), by: 1).filter { $0 % 4 == 0 && Double($0) < s.to && Double($0) > s.from }
    }

    var body: some View {
        let s = span
        PCWell(padding: PC.tilePadding, radius: PC.tileRadius, tint: .load, lead: true) {
            VStack(spacing: 10) {
                HStack(spacing: 6) {
                    Color.clear.frame(width: 34, height: 1)
                    ForEach(0..<7, id: \.self) { d in
                        Text(hetDayLetters[d]).font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(blocks(d).isEmpty ? PC.ink3 : PC.ink).frame(maxWidth: .infinity)
                    }
                }
                HStack(alignment: .top, spacing: 6) {
                    ZStack(alignment: .topLeading) {
                        ForEach(marks, id: \.self) { h in
                            Text("\(h):00").font(.system(.caption, design: .rounded).weight(.medium)).foregroundStyle(PC.ink3)
                                .fixedSize().position(x: 15, y: y(Double(h), s))
                        }
                    }
                    .frame(width: 34, height: height)
                    ForEach(0..<7, id: \.self) { d in column(d, s) }
                }
                if slots.isEmpty && gym.isEmpty {
                    Text("Még üres a heted. Vedd fel, mikor mozogsz.").font(PCFont.body).foregroundStyle(PC.ink2)
                        .frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .animation(reduceMotion ? nil : PCMotion.component, value: slots)
        .animation(reduceMotion ? nil : PCMotion.component, value: gym)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A heted. " + (0..<7).map(daySpoken).joined(separator: ". "))
    }

    private func y(_ h: Double, _ s: (from: Double, to: Double)) -> CGFloat { height * CGFloat((h - s.from) / (s.to - s.from)) }

    private func column(_ d: Int, _ s: (from: Double, to: Double)) -> some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 10, style: .continuous).fill(PC.ink3.opacity(0.10))
            ForEach(blocks(d)) { b in
                let hue = b.gym ? PEdzes.gym : PEdzes.sport
                let h = max(20, y(b.to, s) - y(b.from, s))
                RoundedRectangle(cornerRadius: 9, style: .continuous).fill(hue.strong)
                    .overlay {
                        PCSymbol(b.gym ? "dumbbell.fill" : HetAlkalom(id: "", date: "", sport: b.kind, name: "").symbol, size: 16)
                    }
                    .frame(height: h).padding(.horizontal, 2)
                    .offset(y: min(y(b.from, s), height - h))
            }
        }
        .frame(maxWidth: .infinity).frame(height: height, alignment: .top)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func daySpoken(_ d: Int) -> String {
        let g = gym.filter { $0.dayOfWeek == d }.map { "kondi" + ($0.time.map { " \(hetClock($0))" } ?? "") }
        let s = slots.filter { $0.dayOfWeek == d }.map { "\($0.sportKind.name.lowercased()) \(hetClock($0.time)), \(hetSpan($0.durationMin))" }
        return "\(sportDayNames[d]): " + ((g + s).isEmpty ? "szabad" : (g + s).joined(separator: ", "))
    }
}

/// A coming one-off event: its day as a calendar leaf, its name, its time and place.
struct PHetiRendEvent: View {
    let event: SportEvent
    var opens = true
    private var line: String {
        let day = sportLegacyWeekday(event.date).map { sportDayNames[$0].lowercased() } ?? ""
        return ["\(day) \(hetClock(event.time))", hetSpan(event.durationMin), event.location ?? ""]
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.joined(separator: " · ")
    }
    var body: some View {
        let tile = sportEventTile(event.date)
        PCTile(padding: 16) {
            HStack(spacing: 14) {
                VStack(spacing: 0) {
                    Text(vkSentence(tile.month)).font(PCFont.label).foregroundStyle(PEdzes.sport.text)
                    Text(tile.day).font(PCFont.number(22, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                }
                .lineLimit(1).minimumScaleFactor(0.5)
                .frame(width: 54, height: 56).background { PCPressed(radius: 14) }
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                VStack(alignment: .leading, spacing: 3) {
                    Text(sportEventTitle(event)).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    Text(line).font(PCFont.body).foregroundStyle(PC.ink2)
                }
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if opens { PCQuietChevron() }
            }
        }
    }
}
