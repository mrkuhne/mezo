import SwiftUI
import BoopCore
import BoopDesign

/// **The reminder editor in Porcelán** (`mezo-r36n9.421.78`): the same draft, rules and save as `ReminderEditSheet`.
/// What and a note on one field tray, the time on a wheel, how often as chips with the seven day keys (or the day of
/// a one-off), how loud as two choice rows; the foot saves, and deletes an existing one. A supplement group's
/// reminder shows its group's name read-only and has no repeat and no delete, as before.
struct PReminderEditSheet: View {
    @State var draft: ReminderDraft
    let store: ReminderStore
    let onDone: () -> Void
    @State private var confirmDelete = false
    @Environment(\.dynamicTypeSize) private var typeSize

    private var calendar: Calendar { .current }
    private var hue: PCHue { draft.isLinked ? .food : (PEml.lead ?? .action) }

    init(draft: ReminderDraft, store: ReminderStore, onDone: @escaping () -> Void) {
        _draft = State(initialValue: draft)
        self.store = store
        self.onDone = onDone
    }

    var body: some View {
        PCSheetPage(draft.isNew ? "Új emlékeztető" : "Emlékeztető", scene: "naptar", onClose: onDone) {
            what
            when
            if !draft.isLinked { repeats }
            strength
        } foot: {
            HStack(alignment: .bottom, spacing: 12) {
                if !draft.isNew, !draft.isLinked {
                    PCRoundButton("trash", label: "Törlöm", size: 48) { confirmDelete = true }
                }
                PCSheetFoot("Mentem", disabled: !draft.canSave, problem: problem) {
                    if draft.save(to: store, calendar: calendar) { onDone() }
                }
            }
        }
        .environment(\.pcSkin, .ma)
        .confirmationDialog("Törlöd ezt az emlékeztetőt?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Törlöm", role: .destructive) { store.delete(draft.id); onDone() }
            Button("Mégse", role: .cancel) {}
        }
    }

    /// Why the save waits, when the reason is not plain to see.
    private var problem: String? {
        draft.mode == .weekdays && draft.days.isEmpty ? "Jelölj ki legalább egy napot." : nil
    }

    // MARK: What

    @ViewBuilder private var what: some View {
        if draft.isLinked {
            PCWell {
                HStack(spacing: 12) {
                    PCGlyphSeat("pills.fill", hue: .food, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(draft.title).font(PCFont.tile).foregroundStyle(PC.ink)
                        Text("A kiegészítőknél szerkeszted").font(PCFont.footnote).foregroundStyle(PC.ink3)
                    }
                    Spacer(minLength: 0)
                }
            }
            .accessibilityElement(children: .combine)
            // the name is the group's; the note is his, and it is the notification's second line
            PCFieldTray { PCField("Megjegyzés", text: $draft.note, prompt: "nem kötelező", last: true) }
        } else {
            PCFieldTray {
                PCField("Mire szóljak?", text: $draft.title, prompt: "pl. Esti magnézium")
                PCField("Megjegyzés", text: $draft.note, prompt: "nem kötelező", last: true)
            }
        }
    }

    // MARK: When

    private var when: some View {
        PCWell(padding: 4) {
            DatePicker("Mikor?", selection: timeBinding, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel).labelsHidden()
                .environment(\.locale, Locale(identifier: "hu_HU"))
                .frame(maxWidth: .infinity).frame(height: 132).clipped()
                .accessibilityLabel("Mikor?")
        }
    }

    private var timeBinding: Binding<Date> {
        Binding {
            calendar.date(bySettingHour: draft.hour, minute: draft.minute, second: 0, of: Date()) ?? Date()
        } set: { date in
            let c = calendar.dateComponents([.hour, .minute], from: date)
            draft.hour = c.hour ?? draft.hour
            draft.minute = c.minute ?? draft.minute
        }
    }

    // MARK: How often

    private var repeats: some View {
        VStack(alignment: .leading, spacing: 12) {
            let chips = Group {
                PCChip("Egyszer", selected: draft.mode == .once) { draft.pick(mode: .once) }
                PCChip("Minden nap", selected: draft.mode == .daily) { draft.pick(mode: .daily) }
                PCChip("Ezeken a napokon", selected: draft.mode == .weekdays) { draft.pick(mode: .weekdays) }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { chips }
                VStack(alignment: .leading, spacing: 8) { chips }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Ismétlés")
            if draft.mode == .once {
                HStack(spacing: 10) {
                    PCSymbol("calendar", size: 18).foregroundStyle(PC.ink2).accessibilityHidden(true)
                    DatePicker("Melyik napon?", selection: $draft.onceDate, in: calendar.startOfDay(for: Date())...,
                               displayedComponents: .date)
                        .datePickerStyle(.compact).labelsHidden()
                        .environment(\.locale, Locale(identifier: "hu_HU")).tint(PC.action)
                        .accessibilityLabel("Melyik napon?")
                    Spacer(minLength: 0)
                }
            } else {
                dayKeys
            }
        }
    }

    /// Seven round keys, Monday first: a chosen day is pressed in, in the hue.
    private var dayKeys: some View {
        let letters = ["H", "K", "Sz", "Cs", "P", "Szo", "V"]
        let names = ["hétfő", "kedd", "szerda", "csütörtök", "péntek", "szombat", "vasárnap"]
        let big = typeSize.isAccessibilitySize
        let layout = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            ForEach(1...7, id: \.self) { d in
                let on = draft.mode == .daily || draft.days.contains(d)
                Button { draft.toggle(day: d) } label: {
                    Text(big ? names[d - 1] : letters[d - 1])
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(on ? hue.text : PC.ink2)
                        .padding(.horizontal, big ? 16 : 0)
                        .frame(minWidth: 42, minHeight: 42)
                        .background {
                            if on { PCPressed(radius: 21, tint: hue) } else { PCRaised(radius: 21) }
                        }
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityLabel(names[d - 1])
                .accessibilityAddTraits(on ? .isSelected : [])
                if d < 7, !big { Spacer(minLength: 0) }
            }
        }
        .sensoryFeedback(.selection, trigger: draft.days)
    }

    // MARK: How loud

    private var strength: some View {
        PCTray {
            strengthRow(.alarm, "Ébresztő", "Egész képernyőn szól, némítva és alvó módban is. Leállíthatod, vagy rámondhatod, hogy kész.")
            PCRule(inset: 66)
            strengthRow(.notification, "Értesítés", "Felugró üzenet hanggal. Rámondhatod, hogy kész, vagy kérhetsz még 10 percet.")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Milyen erősen?")
        .sensoryFeedback(.selection, trigger: draft.strength)
    }

    private func strengthRow(_ s: ReminderStrength, _ title: String, _ line: String) -> some View {
        let on = draft.strength == s
        return Button { draft.strength = s } label: {
            HStack(spacing: 12) {
                PCGlyphSeat(PEml.symbol(s), hue: hue, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    Text(line).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                PAloldalRadio(on: on)
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
