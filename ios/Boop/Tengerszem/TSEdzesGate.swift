import SwiftUI
import BoopCore
import BoopDesign

/// **The Edzés tab before the morning brief, in the Tengerszem look** (`mezo-r36n9.432`). The tab is gated by the
/// brief (`NapView.napScreen`): until it arrives `EdzesRoom` does not exist and `NapView` shows its own state page.
/// With the look on, that page is drawn here — the shared header and day (a day picked here is the one the room opens
/// on), the same words and the same one action: loading = Atlas's sentence over the fog skeleton; a failed brief,
/// a failed sync or no network = `TSProblem` with the retry; not connected, syncing, learning, no calendar, ready =
/// `TSEmpty` (syncing and learning keep their filling tarn). The Health row and the calendar note stay under it.
struct TSEdzesGate: View {
    let state: NapEmptyState
    let copy: NapCopy
    let offline: Bool
    let link: HealthLink?
    let onAction: () -> Void
    let onConnect: () -> Void
    @State private var calendarOpen = false
    @State private var shown = false

    private var isLoading: Bool { copy == loadingCopy }
    /// The failed brief and the failed sync share their caps word; no network is the offline copy.
    private var isProblem: Bool { offline || copy.caps == MaiText.problemCaps }

    /// The shared copy still names the companion Boop; on this look it is Atlas.
    private func atlas(_ text: String) -> String { text.replacingOccurrences(of: "Boop", with: "Atlas") }

    var body: some View {
        let day = TSDay.shared
        TSPage(weather: .edzes, title: TSTab.edzes.title, compactDate: day.compact,
               onCompactDate: { calendarOpen = true }, hour: day.plateHour) {
            TSMainHeader(tab: .edzes, onCalendar: { calendarOpen = true })
        } content: {
            VStack(alignment: .leading, spacing: TS.gapL) {
                glance.tsRise(0, shown: shown)
                below.tsRise(1, shown: shown)
            }
            .padding(.horizontal, TS.margin)
            .padding(.top, TS.gap)
        }
        .onAppear { shown = true }
        .sheet(isPresented: $calendarOpen) {
            VKCalendarSheet(selected: day.shown, hue: .terheles, latest: Date()) { picked in
                calendarOpen = false
                day.select(picked)
            }
            .vkSheetStyle()
        }
    }

    @ViewBuilder private var glance: some View {
        if isLoading {
            TSMistPane {
                VStack(alignment: .leading, spacing: 16) {
                    TSAtlasNote(atlas(copy.title), large: true)
                    Text(copy.sentence).font(TSType.label).foregroundStyle(TS.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    TSSkeleton("A mai edzésed") {
                        VStack(alignment: .leading, spacing: 14) {
                            TSBone(200, height: 24)
                            TSBone(140)
                            TSBone(height: 50, radius: 16)
                        }
                    }
                }
            }
        } else if isProblem {
            TSProblem(atlas(copy.title), line: copy.sentence, retryTitle: copy.action ?? "Újra", retry: onAction)
        } else {
            TSMistPane {
                VStack(spacing: 12) {
                    Text(copy.caps).tsEyebrow(TS.ink2)
                    if let fraction = state.syncFraction {
                        TSDepthGauge(value: fraction, tint: TS.stone, size: 120) {
                            VStack(spacing: 0) {
                                Text(copy.orb).font(TSType.numberS).foregroundStyle(TS.ink)
                                    .contentTransition(.numericText())
                                if let caption = copy.orbCaption {
                                    Text(caption).font(TSType.small).foregroundStyle(TS.ink2)
                                }
                            }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel([copy.orb, copy.orbCaption].compactMap { $0 }.joined(separator: " "))
                        Text(atlas(copy.title)).font(TSType.section).foregroundStyle(TS.ink)
                            .multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
                        Text(copy.sentence).font(TSType.label).foregroundStyle(TS.ink2)
                            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        if let action = copy.action {
                            TSButton(action, kind: .secondary, wide: false, action: onAction)
                                .accessibilityHint("Az Egészség-adatok kapcsolatát vagy frissítését indítja")
                        }
                    } else {
                        TSEmpty(atlas(copy.title), line: copy.sentence, actionTitle: copy.action, action: onAction)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    @ViewBuilder private var below: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let link { ConnectCard(link: link, onConnect: onConnect) }
            if state == .noCalendar {
                VKNote(icon: "calendar", title: "A naptárad még üres nálam",
                       line: "Add hozzá a Google-fiókod az iPhone-on: Beállítások › Naptár › Fiókok, és onnan én is látom.")
            }
        }
    }
}
