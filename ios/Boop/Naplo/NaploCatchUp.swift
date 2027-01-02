import SwiftUI
import BoopCore
import BoopDesign

// A day's catch-ups on its Napló sheet (`mezo-r36n9.159`, spec §3.4): the missing check-in moments, the gym day and
// the close — and the day's journal lines (A NAP SORAI), so a line written for a past day is visible where it was put.

/// What the day's sheet needs beyond the ledger: the block's template day for the weekday and whether it was done
/// that date (the training client), the day's journal lines (ledger + server) and, for a close, that day's brief.
@MainActor @Observable
final class NaploCatchUpModel {
    let date: String
    private(set) var catchUps: NaploCatchUps = .nothing
    private(set) var doneSlots: Set<String> = []
    private(set) var journalLines: [JournalLineLite] = []
    private(set) var brief: Brief?
    private(set) var loading = true
    /// The gym door's title: the template day's own, once the training client said it.
    private(set) var gymTitle: String?
    private(set) var gymTemplateId: UUID?

    @ObservationIgnored private let env: RitmusEnvironment
    @ObservationIgnored private let train: TrainClient?
    @ObservationIgnored private let morning: MorningStore?
    /// The workout in progress on this phone, as the Edzés store keeps it: present while a session is open.
    @ObservationIgnored private let liveWorkoutFile: URL?
    /// What the training client said about the day (the block's template day and whether it was done that date), kept
    /// so a ledger change (a merge, a catch-up) recomputes the block without another read.
    @ObservationIgnored private var template: (id: UUID, title: String)?
    @ObservationIgnored private var completed = false
    @ObservationIgnored private var serverLines: [JournalLineLite] = []

    init(env: RitmusEnvironment, date: String, train: TrainClient?, morning: MorningStore?, liveWorkoutFile: URL? = nil) {
        self.env = env; self.date = date; self.train = train; self.morning = morning; self.liveWorkoutFile = liveWorkoutFile
    }

    private var liveWorkoutOpen: Bool { liveWorkoutFile.map { FileManager.default.fileExists(atPath: $0.path) } ?? false }

    static let dayLabels = ["Hét", "Kedd", "Sze", "Csü", "Pén", "Szo", "Vas"]

    /// The server's weekday label of a `yyyy-MM-dd` day (Monday first), nil for a malformed day.
    static func weekdayLabel(of day: String, calendar: Calendar) -> String? {
        guard let noon = noon(day, calendar: calendar) else { return nil }
        let weekday = calendar.component(.weekday, from: noon) // 1 = Sunday
        return dayLabels[(weekday + 5) % 7]
    }

    /// The block's template day of a date: with two alternating weeks the one of that date's own week.
    static func templateDay(in plan: BlockPlan, on date: String, calendar: Calendar) -> BlockDay? {
        guard let label = weekdayLabel(of: date, calendar: calendar), let noon = noon(date, calendar: calendar) else { return nil }
        return plan.on(noon).thisWeek.first { $0.day == label }
    }

    static func noon(_ day: String, calendar: Calendar) -> Date? {
        let p = day.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
    }

    /// The day's journal lines: the phone's own (pending or not) first by id, the server's for the rest, newest first.
    static func mergedLines(local: [JournalLineLite], server: [JournalLineLite]) -> [JournalLineLite] {
        var seen = Set<UUID>()
        var out: [JournalLineLite] = []
        for line in local + server where !seen.contains(line.id) {
            seen.insert(line.id); out.append(line)
        }
        return out.sorted { $0.createdAt > $1.createdAt }
    }

    func load() async {
        loading = true
        let today = env.today
        template = nil; completed = false
        if date != today, let train {
            if let plan = try? await train.blockPlan(), let day = Self.templateDay(in: plan, on: date, calendar: env.calendar), let id = day.id {
                let title = (try? await train.todayWorkout(templateSessionId: id))?.title ?? day.type
                template = (id, title.isEmpty ? "edzés" : title)
            }
            // The week's history and the queue (spec §3.4, §3.6): the server books a template day once per Mon–Sun
            // week, and a booking still waiting on the phone already counts — so the door never offers a day the
            // server would refuse, and never comes back after a Megvolt.
            let week = NaploDays.week(containing: date)
            if let id = template?.id, let from = Self.noon(week.from, calendar: env.calendar), let to = Self.noon(week.to, calendar: env.calendar) {
                let history = (try? await train.history(from: from, to: to)) ?? []
                let queued = asPlannedBookings(in: await env.outbox.queue)
                completed = gymDone(templateSessionId: id, week: week, history: history, queued: queued)
            }
        }
        serverLines = (try? await env.journalLines(on: date)) ?? []
        recompute()
        if catchUps.canClose, brief == nil { brief = try? await morning?.brief(for: date) }
        loading = false
    }

    /// The block and the lines from the ledger as it is now — again whenever the day's ledger changes (the Napló's
    /// merge landing after the sheet opened, a catch-up just saved).
    func recompute() {
        let ledger = env.ledger.ledger(for: date)
        doneSlots = Set(ledger.checkIns.map(\.slot))
        catchUps = NaploCatchUps.compute(date: date, today: env.today, now: env.clock(), checkIns: ledger.checkIns,
                                         closed: ledger.close != nil, templateDay: template, completedInWeek: completed,
                                         liveWorkoutOpen: liveWorkoutOpen, calendar: env.calendar)
        gymTitle = catchUps.gymTitle; gymTemplateId = catchUps.gymTemplateId
        let local = ledger.journal.compactMap { j in
            j.text.flatMap { $0.isEmpty ? nil : JournalLineLite(id: j.id, text: $0, occurredOn: date, createdAt: j.capturedAt) }
        }
        journalLines = Self.mergedLines(local: local, server: serverLines)
    }
}

/// The PÓTLÁS block: the three moments with their marks, one door per missing moment, the gym day, the close.
struct NaploCatchUpBlock: View {
    let model: NaploCatchUpModel
    let onCheckIn: (CheckInMoment) -> Void
    let onGym: () -> Void
    let onClose: () -> Void

    var body: some View {
        if !model.catchUps.isEmpty {
            // Kaja-minta (spec §12, `mezo-r36n9.288.26`): a regen-tinted glass card, drawn icons, the moments as chips
            VKTintCard(hue: VK.regen, strength: 0.18) {
                VStack(alignment: .leading, spacing: 12) {
                    VKGlossCardHead(symbol: "checklist", art: "ikon-checkin", hue: VK.regen, title: "Pótlás", arrow: false)
                    HStack(spacing: 8) {
                        ForEach(CheckInMoment.allCases, id: \.self) { m in
                            moment(m, done: model.doneSlots.contains(m.slotId))
                        }
                    }
                    ForEach(model.catchUps.missingMoments, id: \.self) { m in
                        row("checkmark.bubble.fill", "ikon-checkin", VK.regen,
                            "Check-in pótlása: \(m.catchUpName.lowercased(with: Locale(identifier: "hu_HU")))") { onCheckIn(m) }
                    }
                    if let title = model.gymTitle, model.gymTemplateId != nil {
                        row("dumbbell.fill", "edzes-dumbbell", VK.terheles, "Edzés pótlása: \(title)") { onGym() }
                    }
                    if model.catchUps.canClose {
                        Text("A nap még nincs lezárva.").font(.footnote).foregroundStyle(VK.ink3)
                        row("sunset.fill", "ikon-evening", VK.alvas2, "Lezárom a napot") { onClose() }
                    }
                }
            }
        }
    }

    private func moment(_ m: CheckInMoment, done: Bool) -> some View {
        HStack(spacing: 5) {
            Text(m.catchUpName.lowercased(with: Locale(identifier: "hu_HU"))).font(.footnote.weight(.semibold))
                .foregroundStyle(done ? VK.ink : VK.ink3)
            if done {
                Image(systemName: "checkmark").font(.caption2.weight(.bold)).foregroundStyle(VK.better).accessibilityHidden(true)
            } else {
                Text("–").font(.footnote).foregroundStyle(VK.ink3)
            }
        }
        .padding(.horizontal, 10).frame(minHeight: 32)
        .background(Capsule().fill(VK.fg.opacity(done ? 0.10 : 0.05)))
        .overlay(Capsule().strokeBorder(VK.fg.opacity(0.10), lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(CheckinFlow.momentName(m)): \(done ? "megvolt" : "kimaradt")")
    }

    /// One door: the drawn icon, the words, the chevron — a glass row tinted in its own hue (§12.2).
    private func row(_ symbol: String, _ art: String, _ hue: Color, _ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VKGlyphDisc(icon: symbol, hue: hue, size: 34, art: art)
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(VK.ink3).accessibilityHidden(true)
            }
            .padding(.leading, 12).padding(.trailing, 14).frame(minHeight: 54)
            .background { VKCardBackground(radius: 18) }
            .vkTint(hue, at: .leading, strength: 0.13, radius: 18)
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(PCPlain())
    }
}

/// A NAP SORAI: the day's journal lines as the owner wrote them.
struct NaploJournalLines: View {
    let lines: [JournalLineLite]

    var body: some View {
        if !lines.isEmpty {
            VKTintCard(hue: VK.alvas2, strength: 0.18) {
                VStack(alignment: .leading, spacing: 12) {
                    VKGlossCardHead(symbol: "book.fill", art: "ikon-journal", hue: VK.alvas2, title: "A nap sorai", arrow: false)
                    ForEach(lines) { line in
                        Text("„\(line.text)”").font(.body).lineSpacing(3).foregroundStyle(VK.ink.opacity(0.88))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}

/// An empty day of the current week in the Napló's list: the date and one quiet line.
struct NaploEmptyDayRow: View {
    let date: String
    let today: String
    let calendar: Calendar

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(NaploDate.label(date, today: today, calendar: calendar).uppercased())
                    .nkFont(12, .medium, design: .monospaced).tracking(1.2).foregroundStyle(VK.fg.opacity(0.65))
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(VK.fg.opacity(0.4))
            }
            Text("Erről a napról még nincs semmi.").nkFont(14).foregroundStyle(VK.fg.opacity(0.55))
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading).nkGlass(22)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Megnyitja a napot")
    }
}

/// The gym catch-up door's sheet: the Megvolt sheet for that day's template day (`mezo-r36n9.161`).
struct NaploGymCover: View {
    let templateSessionId: UUID
    let date: String
    let title: String
    let onDone: (String?) -> Void
    @Environment(\.trainClient) private var train

    var body: some View {
        WorkoutAsPlannedSheet(templateSessionId: templateSessionId, date: date, title: title, train: train, onDone: onDone)
    }
}
