import SwiftUI

/// The capture sheets' inputs in the new look (S6, `mezo-r36n9.288.10`): the „Mikor?" row, a small stepper and a
/// quiet note card. Same behaviour as their `NK` twins, §11 dress.

/// The „Mikor" row (`NKWhenRow`'s behaviour): day form Ma · Tegnap · Más nap, time form Most · Tegnap · Más időpont;
/// the resolved day printed at the right edge; „Más…" opens the compact picker bounded to `range`.
public struct VKWhenRow: View {
    public typealias Pick = NKWhenRow.Pick

    let title: String
    let hue: Color
    let withTime: Bool
    let label: String
    let pick: Pick
    @Binding var picked: Date
    let range: ClosedRange<Date>
    let onNow: () -> Void
    let onYesterday: () -> Void
    let onOther: () -> Void
    @State private var picking = false

    public init(title: String, hue: Color, withTime: Bool = false, label: String, pick: Pick, picked: Binding<Date>,
                range: ClosedRange<Date>, onNow: @escaping () -> Void, onYesterday: @escaping () -> Void,
                onOther: @escaping () -> Void) {
        self.title = title; self.hue = hue; self.withTime = withTime; self.label = label; self.pick = pick
        self._picked = picked; self.range = range; self.onNow = onNow; self.onYesterday = onYesterday; self.onOther = onOther
    }

    public var body: some View {
        VKTintCard(hue: hue, strength: 0.12, padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 7) {
                    Image(systemName: "clock").font(.subheadline.weight(.medium)).foregroundStyle(VK.ink3).accessibilityHidden(true)
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    Spacer(minLength: 8)
                    Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(hue)
                }
                HStack(spacing: 8) {
                    VKChip(withTime ? "Most" : "Ma", on: pick == .now && !picking) { picking = false; onNow() }
                    VKChip("Tegnap", on: pick == .yesterday && !picking) { picking = withTime; onYesterday() }
                    VKChip(withTime ? "Más időpont" : "Más nap", on: picking) {
                        picking.toggle()
                        if picking { onOther() }
                    }
                }
                if picking {
                    DatePicker("Mikor", selection: $picked, in: range,
                               displayedComponents: withTime ? [.date, .hourAndMinute] : [.date])
                        .datePickerStyle(.compact).labelsHidden().colorScheme(.dark).tint(hue)
                        .environment(\.locale, Locale(identifier: "hu_HU"))
                    Text("Egy hétre visszamenőleg tudsz rögzíteni.").font(.footnote).foregroundStyle(VK.ink3)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(title): \(label)")
    }
}

/// A label with a value and − / + on its right (`NKInlineStepper`'s behaviour).
public struct VKStepper: View {
    let label: String
    let value: String
    let onDown: () -> Void
    let onUp: () -> Void
    public init(label: String, value: String, onDown: @escaping () -> Void, onUp: @escaping () -> Void) {
        self.label = label; self.value = value; self.onDown = onDown; self.onUp = onUp
    }
    public var body: some View {
        VKCard(padding: 14) {
            HStack(spacing: 10) {
                Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                button("minus", "Kevesebb", onDown)
                Text(value).font(.system(.title2, design: .rounded).weight(.semibold)).monospacedDigit()
                    .foregroundStyle(VK.ink).frame(minWidth: 36)
                button("plus", "Több", onUp)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value)")
        .accessibilityAdjustableAction { d in
            switch d {
            case .increment: onUp()
            case .decrement: onDown()
            default: break
            }
        }
    }
    private func button(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 15, weight: .bold)).foregroundStyle(VK.ink)
                .frame(width: 44, height: 44).background(Circle().fill(.white.opacity(0.10)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// A quiet card for „nothing here yet": a glyph, a title, one line.
public struct VKNote: View {
    let icon: String
    let title: String
    let line: String
    public init(icon: String = "info.circle", title: String, line: String) {
        self.icon = icon; self.title = title; self.line = line
    }
    public var body: some View {
        VKCard {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icon).font(.title3).foregroundStyle(VK.ink3).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline).foregroundStyle(VK.ink)
                    Text(line).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The one button of a capture sheet, riding above the keyboard, with the sheet's problem line over it.
public struct VKSheetFoot: View {
    let title: String
    let busy: Bool
    let disabled: Bool
    let error: String?
    let action: () -> Void
    public init(title: String, busy: Bool = false, disabled: Bool = false, error: String? = nil, action: @escaping () -> Void) {
        self.title = title; self.busy = busy; self.disabled = disabled; self.error = error; self.action = action
    }
    public var body: some View {
        VStack(spacing: 6) {
            if let error {
                Text(error).font(.footnote).foregroundStyle(VK.worse).frame(maxWidth: .infinity, alignment: .leading)
            }
            VKButton(busy ? "Rögzítem…" : title, action: action)
                .disabled(busy || disabled)
        }
        .padding(.horizontal, 16).padding(.top, 22).padding(.bottom, 10)
        // §12.3: the action bar floats over the content, a fade clear → ground 90 % under it
        .background(LinearGradient(stops: [.init(color: VK.ground.opacity(0), location: 0),
                                           .init(color: VK.ground.opacity(0.9), location: 0.35)],
                                   startPoint: .top, endPoint: .bottom).allowsHitTesting(false))
    }
}
