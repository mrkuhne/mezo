import SwiftUI
import BoopCore
import BoopDesign

// The quick loggers of the „+" in Porcelán (Átépítés 1 · Keret, `mezo-r36n9.421.10`): the faces of `WaterSheet`,
// `WeightSheet`, `SleepLogSheet` and `SupplementsSheet`. Every write, toast, default and problem line is theirs: water
// and supplements straight to the server, weight and the night through the outbox. Each wears the hue of the main page
// its data lives on (`kanon.md` §3): water and supplements Étel, weight and sleep Test. The journal line uses the Napló
// page's own Porcelán sheet (`PNaploJournalSheet`, A4).

/// The `WhenChoice` wiring of `PCWhenPicker` (the same as `VWhenRow`'s).
struct PWhenPicker: View {
    let title: String
    var withTime = false
    @Binding var choice: WhenChoice
    var now: () -> Date = { BoopClock.now() }
    var calendar: Calendar = .current

    var body: some View {
        let current = now()
        PCWhenPicker(
            title: title, withTime: withTime,
            label: whenLabel(choice, now: current, withTime: withTime, calendar: calendar),
            pick: { switch choice { case .now: .now; case .yesterday: .yesterday; case .other: .other } }(),
            picked: Binding(get: { whenResolved(choice, now: current, calendar: calendar) },
                            set: { choice = .other(whenClamp($0, now: current, calendar: calendar)) }),
            range: whenEarliest(now: current, calendar: calendar)...current,
            onNow: { choice = .now },
            onYesterday: { choice = .yesterday },
            onOther: { if case .now = choice { choice = .other(current) } })
    }
}

// MARK: - Víz

struct PWaterSheet: View {
    let onDone: (String?) -> Void
    @Environment(\.foodClient) private var food
    @Environment(\.dismiss) private var dismiss
    @State private var busy = false
    @State private var problem: String?

    var body: some View {
        PCSheetPage("Víz", scene: "viz", onClose: { dismiss() }) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: 3), spacing: 10) {
                ForEach(WaterSheet.amounts, id: \.self) { ml in amount(ml) }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Mennyit ittál?")
            if let problem {
                Text(problem).font(PCFont.footnote).foregroundStyle(PC.worse).padding(.horizontal, 4)
            }
            PCSheetNote("A Napló oldalon a nap sorai között látod.")
        }
    }

    /// One tap per amount; the drop grows with it.
    private func amount(_ ml: Int) -> some View {
        let i = CGFloat(WaterSheet.amounts.firstIndex(of: ml) ?? 0)
        return Button { Task { await send(ml) } } label: {
            PCTile(padding: 12) {
                VStack(spacing: 6) {
                    PCSymbol("drop.fill", size: 15 + i * 2.5).foregroundStyle(PCHue.fat.strong).frame(height: 34)
                    Text(waterLabel(ml)).font(PCFont.number(22, .semibold, relativeTo: .title3)).foregroundStyle(PC.ink)
                    Text("\(ml) ml").font(PCFont.footnote).foregroundStyle(PC.ink3)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(PCPress())
        .disabled(busy)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(waterLabel(ml)), \(ml) milliliter")
        .accessibilityAddTraits(.isButton)
    }

    private func send(_ ml: Int) async {
        guard let food else { problem = "Most nem tudom elküldeni."; return }
        busy = true
        defer { busy = false }
        let now = Date()
        do {
            try await food.water(ml: ml, date: now, clientRef: UUID(), capturedAt: now)
            onDone("Víz +\(ml) ml")
        } catch FoodFetchError.offline {
            problem = "Nincs net — a vizet csak nettel tudom elküldeni. Próbáld újra, ha van."
        } catch {
            problem = "Nem sikerült elküldeni — próbáld újra."
        }
    }
}

// MARK: - Súly

struct PWeightSheet: View {
    let onDone: (String?) -> Void
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(\.dismiss) private var dismiss
    @State private var kg: Double = WeightSheet.lastKg
    @State private var when: WhenChoice = .previewDefault
    @State private var busy = false
    @State private var problem: String?

    var body: some View {
        PCSheetPage("Súly", scene: "merleg", onClose: { dismiss() }) {
            PCScale(label: "Súly", value: kg, step: 0.1, range: 30...250, hue: .lavender, format: { kgText($0) },
                    onChange: { kg = $0 },
                    onSet: { typed in
                        if let v = Double(typed.replacingOccurrences(of: ",", with: ".")) { kg = min(250, max(30, v)) }
                    })
            PWhenPicker(title: "Melyik nap", choice: $when)
            PCSheetNote("Reggel, étkezés előtt a legjobb. Egy napra a legutóbb beírt mérés számít.")
        } foot: {
            PCSheetFoot("Rögzítem", busy: busy, problem: problem) { Task { await save() } }
        }
    }

    private func save() async {
        guard let ritmus else { problem = "Most nem tudom eltenni."; return }
        busy = true
        defer { busy = false }
        let now = BoopClock.now()
        do {
            try await ritmus.captureWeight(kg: kg, at: whenResolved(when, now: now, calendar: .current))
            UserDefaults.standard.set(kg, forKey: "quick.weightKg")
            onDone(whenToast("Súly \(kgText(kg)) rögzítve", choice: when, now: now, calendar: .current))
        } catch {
            problem = "Nem tudtam eltenni a telefonra — próbáld újra."
        }
    }
}

// MARK: - Alvás

struct PSleepSheet: View {
    let onDone: (String?) -> Void
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var bed = Self.opens("previewBed", 23)
    @State private var wake = Self.opens("previewWake", 7)
    @State private var quality: Int?
    @State private var when: WhenChoice = .previewDefault
    @State private var busy = false
    @State private var problem: String?

    private var bedText: String { clockLabel(bed) }
    private var wakeText: String { clockLabel(wake) }
    private var hours: Double? { sleepDurationHours(bedtime: bedText, wakeup: wakeText) }
    /// The hour a clock opens on; `-previewBed 13 -previewWake 14` for the simulator's stills of a daytime sleep.
    private static func opens(_ key: String, _ hour: Int) -> Date {
        #if DEBUG
        if UserDefaults.standard.object(forKey: key) != nil { return SleepLogSheet.clock(UserDefaults.standard.integer(forKey: key), 0) }
        #endif
        return SleepLogSheet.clock(hour, 0)
    }
    /// The server keeps it apart from the nights, and a night's rating has no meaning for it.
    private var daytime: Bool { isDaytimeSleep(bedtime: bedText, wakeup: wakeText) }

    var body: some View {
        PCSheetPage("Alvás", scene: "ebredes", onClose: { dismiss() }) {
            // the night's length is read, the two clocks are set: one lavender well (the sheet's one coloured card)
            PCWell(padding: PC.tilePadding, tint: .lavender, lead: true) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(hours.map(sleepHoursText) ?? "–").font(PCFont.number(40, .semibold, relativeTo: .largeTitle))
                        .foregroundStyle(hours == nil ? PC.ink3 : PCHue.lavender.text)
                    Text("alvás").font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                }
                .accessibilityElement(children: .combine)
            }
            // at the largest text the two stand under each other: side by side they ran off a small phone
            let pair = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
            pair {
                timeTile("Lefekvés", "moon.fill", $bed)
                timeTile("Ébredés", "sun.max.fill", $wake)
            }
            if !daytime {
                PCStepper(label: "Milyen volt (1–10)", value: quality.map(String.init) ?? "–",
                          onDown: { quality = quality.map { max(1, $0 - 1) } },
                          onUp: { quality = min(10, (quality ?? 6) + 1) })
            }
            PWhenPicker(title: daytime ? "Melyik napon aludtál" : "Melyik reggel ébredtél", choice: $when)
            if daytime {
                PCSheetNote("Ez nem éjszakai alvás, ezért külön jelölöm, és az éjszakáid átlagába nem számít bele.")
            } else {
                if let note = whenSleepNote(when) { PCSheetNote(note) }
                PCSheetNote("Ha az órád mérte az éjszakát, nem kell beírnod — ez a kézi út, például óra nélkül vagy egy délutáni alváshoz. Arra a reggelre kerül, amelyiket választod.")
            }
        } foot: {
            PCSheetFoot("Rögzítem", busy: busy, disabled: hours == nil, problem: problem) { Task { await save() } }
        }
    }

    private func timeTile(_ label: String, _ icon: String, _ selection: Binding<Date>) -> some View {
        PCTile(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    PCSymbol(icon, size: 17).accessibilityHidden(true)
                    Text(label).font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                }
                DatePicker(label, selection: selection.haptic(), displayedComponents: .hourAndMinute)
                    .labelsHidden().pcOpenTap().datePickerStyle(.compact).tint(PC.action)
            }
        }
    }

    private func save() async {
        guard let ritmus, let hours else { problem = "A két időpont egyforma."; return }
        busy = true
        defer { busy = false }
        let now = BoopClock.now()
        let payload = SleepLogSheet.payload(bed: bedText, wake: wakeText, hours: hours, quality: daytime ? nil : quality,
                                            morning: ritmus.day(of: whenResolved(when, now: now, calendar: .current)))
        do {
            try await ritmus.captureSleep(payload)
            onDone(whenToast("Alvás \(sleepHoursText(hours)) rögzítve", choice: when, now: now, calendar: .current))
        } catch {
            problem = "Nem tudtam eltenni a telefonra — próbáld újra."
        }
    }
}

// MARK: - Kiegészítők

struct PSupplementsSheet: View {
    let onDone: (String?) -> Void
    @Environment(\.foodClient) private var food
    @Environment(\.dismiss) private var dismiss
    @State private var store = EtelStore()
    @State private var note: String?

    var body: some View {
        PCSheetPage("Kiegészítők", scene: "kiegeszito", onClose: { dismiss() }) {
            if !store.groupsLoaded {
                PCTray {
                    ForEach(0..<3, id: \.self) { i in
                        if i > 0 { PCRule(inset: 56) }
                        HStack(spacing: 12) {
                            PCBone(width: 22, height: 22, radius: 8).frame(width: 28, height: 38, alignment: .leading)
                            VStack(alignment: .leading, spacing: 6) { PCBone(width: 110, height: 12); PCBone(width: 60, height: 10) }
                            Spacer()
                        }
                        .padding(.horizontal, 16).padding(.vertical, 12)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Töltöm a listádat")
            } else if store.groups.isEmpty {
                PCWell(padding: PC.tilePadding) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Még nincs kiegészítő listád").font(PCFont.tile).foregroundStyle(PC.ink)
                        Text("Az Étel oldal beállításaiban állítod össze; utána innen egy koppintás a bevétel.")
                            .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            } else {
                PCTray {
                    ForEach(Array(store.groups.enumerated()), id: \.element.key) { i, group in
                        if i > 0 { PCRule(inset: 56) }
                        row(group)
                    }
                }
                if let note { PCSheetNote(note) }
                PCSheetNote("Egy koppintás az egész csoportot bevettnek jelöli; még egy visszavonja.")
            }
        }
        .task {
            guard let food else { return }
            await store.load(food: food, now: Date(), extras: false)
        }
    }

    private func row(_ group: SupplementGroup) -> some View {
        let taken = store.isTaken(group)
        return PCShelfRow(symbol: taken ? "checkmark" : "pills.fill", hue: taken ? .recovery : .food,
                          title: group.label, line: "\(group.count) tétel") {
            Button { Task { note = await store.toggle(group) } } label: {
                HStack(spacing: 5) {
                    if taken { Image(systemName: "checkmark").font(.footnote.weight(.bold)).accessibilityHidden(true) }
                    Text(taken ? "Bevéve" : "Bevettem").font(.system(.subheadline, design: .rounded).weight(.semibold))
                }
                .foregroundStyle(taken ? PC.ink2 : PC.actionText)
                .padding(.horizontal, 14).frame(minHeight: 40)
                .background { if taken { PCPressed(radius: 20) } else { PCRaised(radius: 20) } }
                .contentShape(Capsule())
                .frame(minHeight: 44)
            }
            .buttonStyle(PCPress())
            .disabled(store.isBusy(group))
        }
    }
}
