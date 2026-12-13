import SwiftUI
import BoopDesign
import BoopCore

/// The Edzés tab before the morning brief exists (not connected, syncing, learning, offline, loading, a failed read):
/// the Nap states' own words inside the Kavics frame — the one-line header, a quiet still ring or the still life, the
/// words, the one action. Same copy and actions as the old page (`NapView.page`); `extra` is the Health row and notes.
struct KVEdzesEmptyPage<Extra: View>: View {
    let copy: NapCopy
    /// How far the still ring is filled (syncing, learning); nil = no ring.
    let fraction: Double?
    let offline: Bool
    let onAction: () -> Void
    @ViewBuilder var extra: () -> Extra

    @Environment(KVShell.self) private var kvShell: KVShell?
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var calendar = false

    private var today: String { KVDates.ymd(Date()) }
    private var day: String { kvShell?.day ?? today }
    private var hasOrb: Bool { !copy.orb.isEmpty && copy.orb != "–" }
    private var loading: Bool { copy.orb.isEmpty }

    var body: some View {
        let date = KVDates.date(day) ?? Date()
        KVPage(head: KVHead(tab: .edzes, dateTitle: KVDates.title(date), dateShort: KVDates.short(date),
                            isToday: day == today, week: []),
               onPickDay: { _ in },
               onCalendar: { calendar = true },
               onToday: { kvShell?.day = nil }) {
            VStack(alignment: .leading, spacing: KV.s16) {
                card.kvArrive(0)
                extra()
            }
            .padding(.horizontal, KV.margin)
            .padding(.top, KV.s16)
        }
        .sheet(isPresented: $calendar) {
            KVCalendarSheet(selected: date, hue: .clay, latest: Date()) { picked in
                let ymd = KVDates.ymd(picked)
                kvShell?.day = ymd == today ? nil : ymd
                calendar = false
            }
            .kvSheetStyle()
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: KV.s16) {
            HStack(alignment: .center, spacing: KV.s16) {
                if let fraction, hasOrb {
                    KVRing(value: fraction, hue: .clay, size: 92) {
                        VStack(spacing: 0) {
                            Text(copy.orb).font(KVType.numM).foregroundStyle(KV.ink).lineLimit(1).minimumScaleFactor(0.6)
                            if let c = copy.orbCaption { Text(c).font(KVType.caption).foregroundStyle(KV.ink2) }
                        }
                        .frame(maxWidth: 62)
                    }
                    .opacity(offline ? 0.6 : 1)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel([copy.orb, copy.orbCaption].compactMap { $0 }.joined(separator: " "))
                }
                Spacer(minLength: 0)
                if !typeSize.isAccessibilitySize {
                    KVHeroArt(name: "kv-hero-edzes", hue: .clay, height: 104).frame(maxWidth: 112, alignment: .trailing)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(copy.caps).kvLabel(KVHue.clay.ink)
                Text(copy.title).font(KVType.title).foregroundStyle(KV.ink).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(copy.sentence).font(KVType.body).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
            }
            if loading {
                VStack(alignment: .leading, spacing: 10) {
                    KVBone(width: 200); KVBone(width: 140)
                }
                .accessibilityHidden(true)
            }
            if let action = copy.action {
                KVPillButton(title: action, kind: .primary, wide: true, action: onAction)
            }
        }
        .padding(KV.s20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .kvFlat(radius: KV.rCard, tint: KVHue.clay.tint)
    }
}
