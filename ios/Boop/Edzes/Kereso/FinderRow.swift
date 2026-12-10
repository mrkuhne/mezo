import SwiftUI
import BoopCore
import BoopDesign

// The shared exercise finder's pieces (mezo-r36n9.372, approved spike `spike/boop-gyakorlatkereso`): the row picture,
// a list row, an Ajánlom card, the add mode's check mark, the last-set line.

/// The catalogue photo; without one the drawn body map with the worked muscle lit, on a dark tile.
struct FinderThumb: View {
    let item: FinderItem
    let size: CGFloat

    var body: some View {
        Group {
            if let url = BoopConfig.mediaURL(item.imageStart) {
                NKRemoteThumb(url, size: size, corner: size * 0.28)
            } else {
                VKMuscleMark(muscles: [item.muscle], level: 1, first: VK.terheles, second: VK.terheles2, firstShare: 1,
                             crop: true)
                    .padding(size * 0.08)
                    .frame(width: size, height: size)
                    .background(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous).fill(Color.black.opacity(0.35)))
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            }
        }
        .accessibilityHidden(true)
    }
}

/// „Hát · középső · rúd".
func finderRole(_ item: FinderItem) -> String {
    [SubMuscles.name(item.muscle), finderGearWord(item.gear)].compactMap { $0 }.joined(separator: " · ")
}

/// „Legutóbb 80 kg × 8" in the training gold, or a quiet „Még nem csináltad".
struct FinderLastLine: View {
    let record: FinderRecord?
    var body: some View {
        if let last = record?.last {
            Text("Legutóbb \(finderSetText(last))").font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(VK.terheles2)
        } else {
            Text("Még nem csináltad").font(.caption).foregroundStyle(VK.ink3)
        }
    }
}

struct FinderCheck: View {
    let on: Bool
    var body: some View {
        ZStack {
            Circle().strokeBorder(on ? .clear : VK.fg.opacity(0.35), lineWidth: 1.5)
            if on {
                Circle().fill(VK.terheles2)
                Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(VK.ground)
            }
        }
        .frame(width: 28, height: 28)
        .accessibilityHidden(true)
    }
}

/// One list row. The body opens the detail; the trailing control picks (single modes) or ticks (add mode).
struct FinderRowView: View {
    let item: FinderItem
    let record: FinderRecord?
    let mode: FinderMode
    let selected: Bool
    /// „nincs hozzá eszközöd" — shown dimmed, still pickable.
    let quiet: String?
    let disabled: Bool
    let open: () -> Void
    let pick: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: open) {
                HStack(spacing: 12) {
                    FinderThumb(item: item, size: 56).opacity(quiet == nil ? 1 : 0.55)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.name).font(.body.weight(.medium)).foregroundStyle(VK.fg.opacity(quiet == nil ? 1 : 0.6))
                            .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                        Text(finderRole(item)).font(.caption).foregroundStyle(VK.ink2).lineLimit(2)
                        if let quiet {
                            Text(quiet).font(.caption2.weight(.medium)).foregroundStyle(VK.ink2)
                                .padding(.horizontal, 7).padding(.vertical, 2)
                                .background(Capsule().fill(VK.fg.opacity(0.08)))
                        } else {
                            FinderLastLine(record: record)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityValue(mode.isMulti && selected ? "kijelölve" : "")
            .accessibilityHint("Megnyitja az adatlapot")

            Button(action: pick) {
                if mode.isMulti {
                    FinderCheck(on: selected).frame(width: 44, height: 44)
                } else {
                    Text("Ezt").font(.footnote.weight(.semibold)).foregroundStyle(VK.ground)
                        .padding(.horizontal, 14).frame(minHeight: 44).background(Capsule().fill(VK.fg))
                }
            }
            .buttonStyle(.plain)
            .disabled(disabled)
            .accessibilityLabel(mode.isMulti ? (selected ? "\(item.name), kijelölés törlése" : "\(item.name), kijelölöm")
                                             : "\(item.name), ezt választom")
            .accessibilityAddTraits(selected ? .isSelected : [])
        }
        .padding(.leading, 10).padding(.trailing, 6).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(VK.fg.opacity(selected ? 0.12 : 0.05)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(selected ? VK.terheles2.opacity(0.6) : .clear, lineWidth: 1))
    }
}

/// An Ajánlom card: the picture, the name and role, the server's reason, the last set.
struct FinderSuggestionCard: View {
    let item: FinderItem
    let suggestion: FinderSuggestion?
    let record: FinderRecord?
    let mode: FinderMode
    let selected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
                FinderThumb(item: item, size: 60)
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.name).font(.headline).foregroundStyle(VK.ink).lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(finderRole(item)).font(.caption).foregroundStyle(VK.ink2).lineLimit(1)
                }
                Spacer(minLength: 0)
                if mode.isMulti { FinderCheck(on: selected) }
            }
            if let reason = suggestion?.reason, !reason.isEmpty {
                Text(reason).font(.subheadline).foregroundStyle(VK.ink).lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                FinderLastLine(record: record)
                if let label = suggestion?.label {
                    Text(label).font(.caption2.weight(.medium)).foregroundStyle(VK.ink2)
                        .padding(.horizontal, 7).padding(.vertical, 2).background(Capsule().fill(VK.fg.opacity(0.08)))
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(VK.fg.opacity(selected ? 0.14 : 0.08)))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
            .strokeBorder(selected ? VK.terheles2.opacity(0.7) : VK.fg.opacity(0.12), lineWidth: selected ? 1.2 : 0.5))
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
