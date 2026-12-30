import SwiftUI
import BoopCore
import BoopDesign

// The rows the Porcelán page and Ma's card share: the round tick, a row of today, a row of the lists, and the line
// that says what is wrong with a reminder's arming. Same data and actions as `ReminderRows.swift`.

/// The round tick of today's row: a raised disc he taps, filled in the reminder's hue once done.
struct PEmlTick: View {
    let row: TodayRow
    /// Ma's card: a thin open ring instead of the raised disc.
    var quiet = false
    let action: () -> Void
    var body: some View {
        let hue = PEml.hue(row.reminder)
        Button(action: action) {
            ZStack {
                if row.done {
                    Circle().fill(hue.strong)
                    Image(systemName: "checkmark").font(.system(size: quiet ? 13 : 16, weight: .bold)).foregroundStyle(.white)
                } else if quiet {
                    Circle().strokeBorder(.white.opacity(0.34), lineWidth: 1.5)
                } else {
                    PCRaised(radius: 20)
                }
            }
            .frame(width: quiet ? 28 : 40, height: quiet ? 28 : 40)
            .frame(width: 44, height: 44)
            .contentShape(Circle())
        }
        .buttonStyle(PCPress())
        .accessibilityLabel("\(row.reminder.title), \(row.done ? "kész" : "nincs kész")")
        .accessibilityHint(row.done ? "koppints a visszavonáshoz" : "koppints a pipáláshoz")
    }
}

/// The time of a reminder, in one column on every row.
struct PEmlClock: View {
    let reminder: Reminder
    var dim = false
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        Text(clockLabel(hour: reminder.hour, minute: reminder.minute))
            .font(PCFont.number(20, .semibold, relativeTo: .title3)).monospacedDigit()
            .foregroundStyle(dim ? PC.ink3 : PC.ink)
            .lineLimit(1).minimumScaleFactor(0.8)
            // one column at the usual sizes; at the largest the time sits above the name and takes its own width
            .frame(width: typeSize.isAccessibilitySize ? nil : 58, alignment: .leading)
            .fixedSize(horizontal: typeSize.isAccessibilitySize, vertical: false)
    }
}

/// How loud a reminder is, as its small icon (a supplement group's reminder shows the pills beside it).
struct PEmlStrengthMark: View {
    let reminder: Reminder
    var body: some View {
        HStack(spacing: 6) {
            if case .supplement = reminder.link { PCSymbol("pills.fill", size: 17) }
            PCSymbol(PEml.symbol(reminder.strength), size: 17)
        }
        .foregroundStyle(PEml.hue(reminder).text)
        .accessibilityHidden(true)
    }
}

/// One occurrence of today: tick · time · name · strength. A done row is struck through and quiet. The row opens
/// what `onOpen` says (the editor on the page, the page from Ma's card).
struct PEmlTodayRow: View {
    let row: TodayRow
    let today: String
    var arm: ArmState?
    let onTick: () -> Void
    let onOpen: () -> Void
    var openHint = "Megnyitja az emlékeztetőt"
    /// Ma's card: the thin ring, no strength icon (it is spoken, and shown on the page the row opens).
    var quiet = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let r = row.reminder
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                PEmlTick(row: row, quiet: quiet, action: onTick)
                Button(action: onOpen) {
                    HStack(spacing: 10) {
                        if typeSize.isAccessibilitySize {
                            VStack(alignment: .leading, spacing: 2) { PEmlClock(reminder: r, dim: row.done); name(r) }
                        } else {
                            PEmlClock(reminder: r, dim: row.done)
                            name(r)
                        }
                        Spacer(minLength: 4)
                        if !quiet { PEmlStrengthMark(reminder: r).opacity(row.done ? 0.5 : 1) }
                    }
                    // its own height whatever it is offered: a `minHeight` frame alone gives way under a tall
                    // neighbour (the arm line at the largest text) and the words run over it
                    .frame(minHeight: 44).fixedSize(horizontal: false, vertical: true)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(clockLabel(hour: r.hour, minute: r.minute)), \(r.title), \(PEml.spoken(r.strength)), "
                                    + reminderSubtitle(r, today: today, inToday: true))
                .accessibilityHint(openHint)
            }
            if !row.done { PEmlArmLine(state: arm, reminder: r).padding(.leading, 54) }
        }
        .padding(.horizontal, 14).padding(.vertical, 6)
    }

    private func name(_ r: Reminder) -> some View {
        Text(r.title).font(PCFont.bodyStrong).foregroundStyle(row.done ? PC.ink3 : PC.ink)
            .strikethrough(row.done, color: PC.ink3)
            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
    }
}

/// A reminder in a list: time · name and when it rings · strength · the on / off switch. The row opens the editor.
struct PEmlListRow: View {
    let reminder: Reminder
    let today: String
    var arm: ArmState?
    let onOpen: () -> Void
    let onSwitch: (Bool) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let r = reminder
        let when = reminderSubtitle(r, today: today).components(separatedBy: " · ").first ?? ""
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Button(action: onOpen) {
                    HStack(spacing: 10) {
                        if !typeSize.isAccessibilitySize { PEmlClock(reminder: r, dim: !r.enabled) }
                        VStack(alignment: .leading, spacing: 2) {
                            if typeSize.isAccessibilitySize { PEmlClock(reminder: r, dim: !r.enabled) }
                            Text(r.title).font(PCFont.bodyStrong).foregroundStyle(r.enabled ? PC.ink : PC.ink3)
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            Text(when).font(PCFont.footnote).foregroundStyle(PC.ink3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 4)
                        PEmlStrengthMark(reminder: r).opacity(r.enabled ? 1 : 0.45)
                    }
                    .frame(minHeight: 48).fixedSize(horizontal: false, vertical: true)   // as the today row
                    .contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(clockLabel(hour: r.hour, minute: r.minute)), \(r.title), \(when), \(PEml.spoken(r.strength))")
                .accessibilityHint("Megnyitja az emlékeztetőt")
                Toggle("", isOn: Binding(get: { r.enabled }, set: onSwitch))
                    .labelsHidden().tint(PC.action)
                    .accessibilityLabel("\(r.title) be- és kikapcsolva")
                    .sensoryFeedback(.selection, trigger: r.enabled)
            }
            if r.enabled { PEmlArmLine(state: arm, reminder: r) }
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
    }
}

/// The line under a row when its arming is not what he asked for, with the way to the system's settings.
struct PEmlArmLine: View {
    let state: ArmState?
    let reminder: Reminder
    @Environment(\.openURL) private var openURL

    var body: some View {
        if let text, let state {
            // the sentence, then the way to the system's settings under it (a side-by-side fit gave a wrong height)
            VStack(alignment: .leading, spacing: 6) { line(text); settings(state) }
        }
    }

    private func line(_ text: String) -> some View {
        Text(text).font(PCFont.footnote).foregroundStyle(PC.worseText).fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func settings(_ s: ArmState) -> some View {
        if opensSettings(s) {
            Button { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } } label: {
                Text("Beállítások").font(PCFont.label).foregroundStyle(PC.actionText)
                    .padding(.horizontal, 12).frame(minHeight: 32)
                    .background { PCRaised(radius: 16) }
                    .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(PCPress())
        }
    }

    private var text: String? {
        switch state {
        case .fellBackToNotification:
            reminder.strength == .alarm ? "Ébresztő helyett értesítés lesz. Engedélyezd a Beállításokban." : nil
        case .notificationsDenied: "Az értesítések ki vannak kapcsolva. Engedélyezd a Beállításokban."
        case .failed(let why): why
        default: nil
        }
    }

    private func opensSettings(_ s: ArmState) -> Bool {
        switch s {
        case .fellBackToNotification, .notificationsDenied: true
        default: false
        }
    }
}
