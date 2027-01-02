import SwiftUI
import UIKit
import BoopCore
import BoopDesign

/// The Nap room's Napok tab (`mezo-r36n9.196`, was the Napló place, spec §7.7): the last 14 days as glass rows, newest
/// first; the week is always there, an empty day is a row too. A tap asks the room to open that day (the day's sheet
/// hangs at the room's page level, boop-ios.md §9). The old „Minták" placeholder is gone — it said nothing.
struct NapokTab: View {
    @Environment(RitmusEnvironment.self) private var env: RitmusEnvironment?
    let open: (String) -> Void

    var body: some View {
        Group {
            if let env { days(env) } else { empty }
        }
        // The daily loop arrives a moment after the first frame: the task starts again when it does.
        .task(id: env.map(ObjectIdentifier.init)) { await env?.refreshNaplo() }
    }

    @ViewBuilder private func days(_ env: RitmusEnvironment) -> some View {
        let range = NaploDays.range(endingOn: env.today)
        let (closes, checkIns) = NaploDays.sources(from: NaploDays.days(from: range.from, to: range.to).map { env.ledger.ledger(for: $0) })
        let rows = NaploDays.rows(closes: closes, checkIns: checkIns, from: range.from, to: range.to)
        let entries = NaploDays.weekEntries(rows: rows, today: env.today)
        VStack(alignment: .leading, spacing: 12) {
            NKMono("A NAPOK").padding(.leading, 4)
            ForEach(entries) { entry in
                Button { open(entry.id) } label: {
                    switch entry {
                    case .day(let row): NaploDayRowView(row: row, today: env.today, calendar: env.calendar)
                    case .empty(let date): NaploEmptyDayRow(date: date, today: env.today, calendar: env.calendar)
                    }
                }
                .buttonStyle(VKPressStyle())
            }
        }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 10) {
            NKMono("A NAPOK")
            Text("A napjaid és Boop következtetései hamarosan itt gyűlnek.").nkFont(19, design: .serif).lineSpacing(3).foregroundStyle(VK.fg)
        }
        .padding(20).frame(maxWidth: .infinity, alignment: .leading).nkGlass()
    }
}

/// "Szerda · nov. 12." for a `yyyy-MM-dd` date; today and yesterday say so.
enum NaploDate {
    static func label(_ date: String, today: String, calendar: Calendar) -> String {
        let p = date.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, let d = calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)) else { return date }
        let f = DateFormatter()
        f.calendar = calendar; f.timeZone = calendar.timeZone; f.locale = Locale(identifier: "hu_HU")
        f.dateFormat = "EEEE · MMM d."
        let base = f.string(from: d)
        let days = NaploDays.days(from: min(date, today), to: max(date, today)).count - 1
        switch (date <= today, days) {
        case (true, 0): return "Ma · \(base)"
        case (true, 1): return "Tegnap · \(base)"
        default: return base
        }
    }
}

private struct NaploDayRowView: View {
    let row: NaploDayRow
    let today: String
    let calendar: Calendar

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(NaploDate.label(row.date, today: today, calendar: calendar).uppercased())
                    .nkFont(12, .medium, design: .monospaced).tracking(1.2).foregroundStyle(VK.fg.opacity(0.65))
                Spacer(minLength: 8)
                if row.pending {
                    NKGlyph("offline", VK.fg.opacity(0.6), size: 14)
                }
                if let word = row.ratingWord {
                    Text(word).nkFont(15, .medium).foregroundStyle(VK.fg)
                }
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(VK.fg.opacity(0.4))
            }
            if let goal = row.goalText {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(goal).nkFont(17, design: .serif).foregroundStyle(VK.fg).lineLimit(2)
                    Spacer(minLength: 8)
                    if let outcome = row.goalOutcomeLabel {
                        Text(outcome).nkFont(13).foregroundStyle(VK.fg.opacity(0.6))
                    }
                }
            }
            if !row.points.isEmpty {
                MiniEnergyLine(points: row.points, calendar: calendar).frame(height: 34)
            }
            if let line = row.journalLine {
                Text("„\(line)”").nkFont(14, design: .serif).foregroundStyle(VK.fg.opacity(0.7)).lineLimit(1)
            }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading).nkGlass(22)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Megnyitja a napot")
    }
}

/// The day's energy answers as a small line with dots, on the energy curve's own geometry (06:00 → 24:00).
private struct MiniEnergyLine: View {
    let points: [CurvePoint]
    let calendar: Calendar

    var body: some View {
        GeometryReader { g in
            let pts = points.map { p in
                CGPoint(x: EnergyCurveGeometry.x(hour: EnergyCurveGeometry.hour(of: p.capturedAt, calendar: calendar), width: g.size.width),
                        y: 4 + (g.size.height - 8) * (1 - CGFloat(min(10, max(0, p.energy))) / 10))
            }
            ZStack {
                if pts.count > 1 {
                    Path { path in path.move(to: pts[0]); for q in pts.dropFirst() { path.addLine(to: q) } }
                        .stroke(VK.fg.opacity(0.8), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                }
                ForEach(pts.indices, id: \.self) { i in
                    Circle().fill(points[i].pending ? Color.clear : VK.fg)
                        .overlay { if points[i].pending { Circle().stroke(VK.fg.opacity(0.8), style: StrokeStyle(lineWidth: 1.2, dash: [2, 2])) } }
                        .frame(width: 7, height: 7).position(pts[i])
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// One past day (spec §7.7): its "A MAI NAPOD" summary and the energy curve card, as the phone has them.
struct NaploDayDetail: View {
    let env: RitmusEnvironment
    let date: String
    @State private var selected: UUID?
    /// The day's catch-ups (`mezo-r36n9.159`): built once the sheet is up, re-read after each cover closes.
    @Environment(\.trainClient) private var train
    @Environment(MorningStore.self) private var morning: MorningStore?
    @Environment(DayReviewStore.self) private var dayReviews: DayReviewStore?
    @Environment(\.workoutFolder) private var workoutFolder
    @State private var catchUp: NaploCatchUpModel?
    @State private var cover: NaploCover?
    @State private var gym: NaploGymDoor?

    private enum NaploCover: Identifiable {
        case checkin(CheckInMoment), este
        var id: String { switch self { case .checkin(let m): "checkin-\(m.rawValue)"; case .este: "este" } }
    }
    private struct NaploGymDoor: Identifiable { let id: UUID; let title: String }
    /// B4: the day's meal photos (nil food client = no food world, e.g. before sign-in: the section is simply absent).
    @Environment(\.foodClient) private var food
    @State private var meals = NaploMeals()

    var body: some View {
        let day = env.ledger.ledger(for: date)
        // Kaja-minta, spec §12 (`mezo-r36n9.288.26`): a sheet frame with the Napló's lit head, glass cards tinted in their
        // own hue, drawn icons. Same blocks and order as before.
        VKSheetFrame(tone: .naplo, eyebrow: "Napló", title: NaploDate.label(date, today: env.today, calendar: env.calendar), scene: "iras") {
            if let catchUp {
                NaploCatchUpBlock(model: catchUp, onCheckIn: { cover = .checkin($0) },
                                  onGym: { if let id = catchUp.gymTemplateId { gym = NaploGymDoor(id: id, title: catchUp.gymTitle ?? "edzés") } },
                                  onClose: { cover = .este })
            }
            if let review = dayReviews?.review(for: date) { NapErtekelesCard(review: review) }
            if let close = day.close {
                ClosedDayCard(rows: EsteFlow.summaryRows(for: close), quote: EsteFlow.quote(for: close, in: day, voiceFailed: false))
            }
            if !day.curvePoints.isEmpty {
                NaploDayEnergy(day: day, calendar: env.calendar, selected: $selected)
            }
            if let catchUp { NaploJournalLines(lines: catchUp.journalLines) }
            NaploMealPhotos(model: meals)
        }
        .task { if let food { await meals.load(food: food, date: date, calendar: env.calendar) } }
        .task { if date < env.today { await dayReviews?.load(date) } }
        .task {
            let model = NaploCatchUpModel(env: env, date: date, train: train, morning: morning,
                                          liveWorkoutFile: workoutFolder.map(EdzesStore.sessionFile))
            catchUp = model
            await model.load()
        }
        .onDayChange(date) {
            if let food { await meals.load(food: food, date: date, calendar: env.calendar) }
            if date < env.today { await dayReviews?.load(date, force: true) }
            await catchUp?.load()
        }
        // The Napló's merge may land after the sheet opened, and a catch-up changes the day: the block follows the ledger.
        .onChange(of: env.ledger.ledger(for: date)) { catchUp?.recompute() }
        // The catch-up covers hang on the sheet itself (a cover over a sheet), and the block re-reads when one closes.
        .fullScreenCover(item: $cover) { c in
            switch c {
            case .checkin(let moment):
                CheckinView(env: env, catchUp: .init(date: date, moment: moment)) { cover = nil; Task { await catchUp?.load() } }
            case .este:
                EsteView(env: env, brief: catchUp?.brief, date: date) { cover = nil; Task { await catchUp?.load() } }
            }
        }
        .sheet(item: $gym) { door in
            NaploGymCover(templateSessionId: door.id, date: date, title: door.title) { _ in gym = nil; Task { await catchUp?.load() } }
                .vkSheetStyle([.large])
        }
    }
}

/// A past day's energy: the owner's check-in dots on `VKEnergyCurveCard` (no prediction, no "most"
/// line), a tapped dot opening its answers under the card — `MaEnergyCard`'s behaviour, the Kaja-minta dress.
private struct NaploDayEnergy: View {
    let day: DayLedger
    let calendar: Calendar
    @Binding var selected: UUID?

    private func hour(_ d: Date) -> Double { EnergyCurveGeometry.hour(of: d, calendar: calendar) }

    var body: some View {
        VStack(spacing: 12) {
            VKEnergyCurveCard(title: "AZ ENERGIÁD", trailing: filledLabel(day), predicted: [],
                              dots: day.checkIns.compactMap { c in
                                  c.values["energy"].map { EnergyCurveDot(id: c.id, hour: hour(c.capturedAt), energy: $0, pending: c.pending) }
                              },
                              now: nil, hue: VK.terheles, selected: $selected, height: 130)
            if let c = day.checkIns.first(where: { $0.id == selected }) {
                VKCheckInDetail(heading: "\(CheckinDone.slotName(c.slot).uppercased()) · \(CheckinFlow.clock(c.capturedAt, calendar))",
                                pending: c.pending, answers: CheckinDone.answers(c), note: c.note, snapshot: CheckinDone.figures(c))
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: selected)
    }
}

// MARK: - The day's meal photos (B4 Task 15)

/// The meals of a day that carry a photo — `hasPhoto` decides, so no meal is ever probed with a GET.
func naploPhotoMeals(_ day: FoodDay?) -> [BoopCore.Meal] { (day?.meals ?? []).filter(\.hasPhoto) }

/// The one quiet line under the meal photos: still loading, could not read, no photo that day, or a photo that did not
/// come (only once the downloads are over — in flight, nothing has failed). nil = nothing to say (no meals at all, or every photo is on its card).
func naploPhotoNote(loaded: Bool, failed: Bool, mealCount: Int, photoMeals: Int, photosMissing: Int, photosDone: Bool) -> String? {
    if failed { return "Az étkezéseid képeit most nem látom." }
    if !loaded { return "Az étkezések betöltése folyamatban" }
    if mealCount > 0 && photoMeals == 0 { return "Erről a napról nincs étkezési fotód." }
    if photosDone && photosMissing > 0 { return "Egy-két képet most nem tudtam betölteni." }
    return nil
}

/// The day's meals and their photos for one Napló day. Loads once; a failure is said in a line, never a blank card.
@MainActor @Observable
final class NaploMeals {
    private(set) var meals: [BoopCore.Meal] = []
    /// All the day's meals (photo or not): "no photos" is only true of a day that has some.
    private(set) var mealCount = 0
    private(set) var photos: [UUID: UIImage] = [:]
    private(set) var loaded = false
    private(set) var failed = false
    /// True once every photo download has finished (a missing photo before that is still on its way).
    private(set) var photosDone = false
    var photosMissing: Int { meals.filter { photos[$0.id] == nil }.count }

    func load(food: FoodClient, date: String, calendar: Calendar) async {
        let p = date.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, let noon = calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)) else {
            failed = true; loaded = true; return
        }
        do {
            let day = try await food.day(noon)
            meals = naploPhotoMeals(day); mealCount = day.meals.count
            failed = false
        } catch { failed = true; loaded = true; return }
        loaded = true
        let wanted = meals.map(\.id)
        let fetched = await withTaskGroup(of: (UUID, Data?).self) { group in
            for id in wanted { group.addTask { (id, try? await food.photo(mealId: id)) } }
            var out: [(UUID, Data?)] = []
            for await r in group { out.append(r) }
            return out
        }
        for (id, data) in fetched { if let data, let image = UIImage(data: data) { photos[id] = image } }
        photosDone = true
    }
}

/// A photo on the card, nothing in between: each photographed meal of the day as one card.
private struct NaploMealPhotos: View {
    let model: NaploMeals

    private var note: String? {
        naploPhotoNote(loaded: model.loaded, failed: model.failed, mealCount: model.mealCount, photoMeals: model.meals.count,
                       photosMissing: model.photosMissing, photosDone: model.photosDone)
    }

    var body: some View {
        if model.failed || model.meals.isEmpty {
            if let note {
                // a state line, not a thing: the plain card (empty / loading states keep their look)
                VKCard { Text(note).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true) }
            }
        } else if !model.meals.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                VKGlossCardHead(symbol: "fork.knife", art: "meal-main", hue: VKHue.kaja.strong, title: "A nap ételei", arrow: false)
                    .padding(.horizontal, 4)
                ForEach(model.meals) { meal in
                    VStack(alignment: .leading, spacing: 0) {
                        Group {
                            if let image = model.photos[meal.id] {
                                Image(uiImage: image).resizable().scaledToFill().nkPhotoTone()
                            } else {
                                ZStack {
                                    VK.fg.opacity(0.06)
                                    VKGlossIcon(symbol: "camera.fill", hue: VK.ink2, size: 22, art: "ikon-photo")
                                }
                            }
                        }
                        .frame(height: 190).frame(maxWidth: .infinity).clipped()
                        HStack(spacing: 8) {
                            Text(meal.title.flatMap { $0.isEmpty ? nil : $0 } ?? etelSlotLabel(meal.slot))
                                .font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(2)
                            Spacer(minLength: 8)
                            Text(etelSlotLabel(meal.slot)).font(.footnote).foregroundStyle(VK.ink3)
                        }
                        .padding(14)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: VK.cardRadius, style: .continuous))
                    .background { VKCardBackground() }
                    .vkTint(VKHue.kaja.strong, at: .bottomLeading, strength: 0.16)
                    .accessibilityElement(children: .combine)
                }
                if let note {
                    Text(note).font(.footnote).foregroundStyle(VK.ink3).padding(.leading, 4)
                }
            }
        }
    }
}
