#if DEBUG
import SwiftUI
import BoopDesign

/// DEBUG only (`-kvGallery YES`): the Kavics design system on one page — surfaces, controls, gauges, tiles,
/// states, the still lifes — inside the real page frame, so the header, the week strip and the folding bar can be
/// reviewed on their own. Every figure here is a placeholder of the gallery, never product data.
struct KVGallery: View {
    @State private var day: String? = nil
    @State private var calendar = false
    @State private var open = false
    @State private var count = 2

    private var today: String { KVDates.ymd(.now) }
    private var selected: String { day ?? today }

    var body: some View {
        let date = KVDates.date(selected) ?? .now
        KVPage(head: KVHead(tab: .ma, dateTitle: KVDates.title(date), dateShort: KVDates.short(date),
                            isToday: day == nil,
                            week: KVDates.week(selected: selected, today: today,
                                               mark: { ymd in ymd < today ? (ymd.hasSuffix("1") ? .missed : .done) : .none },
                                               word: { _, m in m == .done ? "kész" : (m == .missed ? "kimaradt" : "") })),
               onPickDay: { pick($0) },
               onWeek: { pick(KVDates.shift(selected, weeks: $0, today: today)) },
               onCalendar: { calendar = true },
               onToday: { pick(today) }) {
            VStack(alignment: .leading, spacing: KV.s28) {
                hero.kvArrive(0)
                surfaces.kvArrive(1)
                controls.kvArrive(2)
                gauges.kvArrive(3)
                tiles.kvArrive(4)
                states.kvArrive(5)
                art
            }
            .padding(.horizontal, KV.margin)
            .padding(.top, KV.s8)
        }
        .sheet(isPresented: $calendar) {
            KVCalendarSheet(selected: KVDates.date(selected) ?? .now, hue: .sage, latest: .now) { d in
                pick(KVDates.ymd(d)); calendar = false
            }
            .kvSheetStyle()
        }
    }

    private func pick(_ ymd: String) { day = ymd >= today ? nil : ymd }

    private var hero: some View {
        HStack(alignment: .top, spacing: KV.s12) {
            VStack(alignment: .leading, spacing: KV.s8) {
                HStack(spacing: 6) { KVAtlasMark(size: 18); Text("ATLAS · DESIGN RENDSZER").kvLabel(KV.ink2) }
                Text("Kavics").font(KVType.display).foregroundStyle(KV.ink)
                Text("Elefántcsont alap, zsályazöld cselekvés, lágy dombormű. Ami kiemelkedik, megnyomható.")
                    .font(KVType.body).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
                KVPillButton(title: "Elsődleges gomb", kind: .primary, action: {}).padding(.top, KV.s4)
            }
            Spacer(minLength: 0)
            KVHeroArt(name: "kv-hero-ma", hue: .sage, height: 110).frame(maxWidth: 110)
        }
        .padding(KV.s20)
        .kvRaised(tint: KVHue.sage.tint)
    }

    private var surfaces: some View {
        VStack(alignment: .leading, spacing: KV.s12) {
            KVSectionLabel(index: 1, title: "Felületek").padding(.horizontal, -KV.margin)
            HStack(spacing: KV.s12) {
                Text("Kiemelt\nnyomható").font(KVType.callout).foregroundStyle(KV.ink)
                    .frame(maxWidth: .infinity, minHeight: 84).kvRaised(radius: KV.rTile)
                Text("Lapos\nolvasható").font(KVType.callout).foregroundStyle(KV.ink)
                    .frame(maxWidth: .infinity, minHeight: 84).kvFlat(tint: KVHue.mist.tint)
                Text("Mélyedés\nértéket tart").font(KVType.callout).foregroundStyle(KV.ink)
                    .frame(maxWidth: .infinity, minHeight: 84).kvWell(radius: KV.rTile)
            }
            .multilineTextAlignment(.center)
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: KV.s12) {
            KVSectionLabel(index: 2, title: "Vezérlők") { KVLink(title: "Mind", action: {}) }.padding(.horizontal, -KV.margin)
            HStack(spacing: KV.s8) {
                KVPillButton(title: "Mentés", kind: .primary, action: {})
                KVPillButton(title: "Később", kind: .secondary, action: {})
                KVPillButton(title: "Mégse", kind: .quiet, action: {})
            }
            HStack(spacing: KV.s8) {
                KVRoundButton(symbol: "minus", label: "Kevesebb") { count = max(0, count - 1) }
                Text("\(count)").font(KVType.numM).foregroundStyle(KV.ink).contentTransition(.numericText())
                    .frame(width: 64, height: 44).kvWell()
                    .animation(KVMotion.micro, value: count)
                KVRoundButton(symbol: "plus", label: "Több") { count += 1 }
                Spacer()
                KVChip(text: "Normál", hue: .sage)
                KVChip(text: "Szűrő", symbol: "line.3.horizontal.decrease", action: {})
            }
            KVExpander(closedTitle: "Részletek", openTitle: "Kevesebb", open: $open) {
                Text("A részletek csak kérésre nyílnak: előbb a lényeg, aztán a magyarázat, végül a mélység.")
                    .font(KVType.body).foregroundStyle(KV.ink2)
            }
        }
    }

    private var gauges: some View {
        VStack(alignment: .leading, spacing: KV.s12) {
            KVSectionLabel(index: 3, title: "Mérők").padding(.horizontal, -KV.margin)
            HStack(spacing: 0) {
                ForEach(Array([KVHue.sage, .honey, .mist, .clay, .lavender].enumerated()), id: \.offset) { i, h in
                    KVRing(value: [0.72, 0.55, 0.4, 0.86, 0.63][i], hue: h, size: 58, line: 7) {
                        Text("\([72, 55, 40, 86, 63][i])").font(KVType.numS).foregroundStyle(KV.ink)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            VStack(alignment: .leading, spacing: KV.s12) {
                KVTrack(value: 0.62, hue: .honey, second: 0.8)
                KVPills(count: 10, first: 4, second: 2)
                HStack(spacing: KV.s16) {
                    KVSparkline(values: [3, 4, 3.6, 5, 4.4, 5.2, 4.8], band: 3.8...5, hue: .lavender)
                        .frame(height: 56)
                    KVMiniBars(values: [3, 5, 4, 6, 2, 5, 4], highlight: 3, hue: .clay, dashed: [4])
                        .frame(height: 56)
                }
            }
            .padding(KV.s16)
            .kvFlat(tint: KV.surfaceLo)
        }
    }

    private var tiles: some View {
        VStack(alignment: .leading, spacing: KV.s12) {
            KVSectionLabel(index: 4, title: "Csempék").padding(.horizontal, -KV.margin)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: KV.s12), GridItem(.flexible())], spacing: KV.s12) {
                ForEach(VKTab.allCases) { t in
                    KVTile(title: t.title, value: "—", sub: "minta", hue: t.kvHue, action: {}) {
                        KVIcon(glyph: t.kvGlyph, size: 22)
                    }
                }
            }
        }
    }

    private var states: some View {
        VStack(alignment: .leading, spacing: KV.s12) {
            KVSectionLabel(index: 5, title: "Állapotok").padding(.horizontal, -KV.margin)
            KVNotice(text: "Nem frissült — nincs net.", actionTitle: "Újra", action: {})
            KVSkeletonCard(lines: 3)
            KVEmpty(title: "Még nincs itt semmi", text: "Az első bejegyzésed után itt jelenik meg.",
                    actionTitle: "Rögzítem", action: {})
        }
    }

    private var art: some View {
        VStack(alignment: .leading, spacing: KV.s12) {
            KVSectionLabel(index: 6, title: "Csendéletek").padding(.horizontal, -KV.margin)
            ScrollView(.horizontal) {
                HStack(spacing: KV.s16) {
                    ForEach(["kv-hero-ma", "kv-hero-etel", "kv-hero-naplo", "kv-hero-edzes", "kv-hero-test",
                             "kv-hero-alvas", "kv-ures"], id: \.self) { KVHeroArt(name: $0, height: 92) }
                }
                .padding(.vertical, KV.s8)
            }
            .scrollIndicators(.hidden)
        }
    }
}
#endif
