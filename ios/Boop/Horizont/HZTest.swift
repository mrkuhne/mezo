import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Horizont — Test, „Hogyan változik a testem és az állapotom?”
//
// Glance: the Köd with the health summary (how many signals are in their usual range, which ones are off) and the
// figure chosen from the profile's sex — never from a name or a photo. Explore: the sleep and weight scenes, the
// nudge, every body value as a row with its own trend line. Deep dive: Alvás, Súly, Testadatok — unchanged.
// A pure face over `TestState` and `TestPage`'s own closures; nothing is computed here.

extension TestPage {
    private var hzSelected: String? { week.first(where: \.isSelected)?.id }
    private var hzToday: String? { week.first(where: \.isToday)?.id }
    private var hzDateLine: String { hzSelected.flatMap(HZDates.date).map(HZDates.line) ?? dateLine }

    var hzBody: some View {
        HZPageScroll(title: "Test", dateLine: hzDateLine, onCalendar: onCalendar) {
            HZHeader(title: "Test", dateLine: hzDateLine, isToday: hzSelected == nil || hzSelected == hzToday,
                     week: week.isEmpty ? nil : week.map { w in
                         VKWeekDay(date: w.id, letter: w.letter, number: w.number, isToday: w.isToday, isSelected: w.isSelected,
                                   mark: w.hasEntry ? .done : .none,
                                   accessibility: w.accessibility(yes: "Volt mérlegelés.", no: "Nem volt mérlegelés."))
                     },
                     hue: HZ.blue, onPick: hzPick, onShift: onWeek, onToday: { if let t = hzToday { hzPick(t) } },
                     onCalendar: onCalendar, onAccount: { hzOpenAccount() })
            hzHero
            TestSceneCarousel(state: state, testadatok: testadatok, onSleep: onSleep, onSleepLog: onSleepLog,
                              onWeight: onWeight, onWeightLog: onWeightLog, onTestadatok: onTestadatok,
                              onWizard: onWizard)
            if showNudge {
                TDNudgeCard(onStart: onNudgeStart, onLater: onNudgeLater)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }
            ForEach(state.groups) { g in hzGroup(g) }
        }
        .onChange(of: hzDay?.selected) { _, _ in hzAdoptSharedDay() }
        .onAppear(perform: hzAdoptSharedDay)
    }

    private func hzPick(_ ymd: String) {
        onPickDay(ymd)
        hzDay?.set(ymd == hzToday ? nil : ymd)
    }

    private func hzAdoptSharedDay() {
        guard let want = hzDay?.selected ?? hzToday, want != hzSelected, let today = hzToday, want <= today else { return }
        onPickDay(want)
    }

    // MARK: - glance: the nebula, the figure and the health summary

    private var hzFigure: String? {
        // the profile's sex picks the figure; anything else (no profile, no answer) gets the neutral one
        let sex = testadatok?.profile?.sex
        let name = sex == "F" ? "hz-figure-f" : sex == "M" ? "hz-figure-m" : "hz-figure-n"
        return HZAssets.has(name) ? name : (HZAssets.has("hz-figure-n") ? "hz-figure-n" : nil)
    }

    private var hzHero: some View {
        let h = state.hero
        return HZWorldHero(world: .test, height: 380, scroll: hzChrome?.scrollY ?? 0) {
            HStack(alignment: .bottom, spacing: HZSpace.m) {
                VStack(alignment: .leading, spacing: 12) {
                    HZLabel("Egészségfigyelő", color: .white.opacity(0.8))
                    if h.loading {
                        VStack(alignment: .leading, spacing: 10) {
                            HZShimmer(height: 24).frame(width: 200)
                            HZShimmer(height: 12)
                            HZShimmer(height: 12).frame(width: 150)
                        }
                        .accessibilityLabel(h.sentence)
                    } else {
                        HZHeadline(h.headline, font: HZFont.title)
                        Text(h.sentence).font(HZFont.subhead).foregroundStyle(.white.opacity(0.86))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !h.off.isEmpty {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 8) { hzOffChips(h.off) }
                            VStack(alignment: .leading, spacing: 8) { hzOffChips(h.off) }
                        }
                    }
                    if h.connect {
                        HZPrimaryButton("Kapcsold össze", action: onConnect)
                            .accessibilityHint("Megnyitja az Egészség app összekapcsolását")
                    }
                }
                Spacer(minLength: 0)
                if let d = h.dial {
                    VStack(spacing: HZSpace.s) {
                        if let fig = hzFigure {
                            Image(fig).resizable().scaledToFit().frame(height: 150).accessibilityHidden(true)
                        }
                        HZRing(value: Double(d.normal) / Double(max(d.checked, 1)), center: "\(d.normal)/\(d.checked)",
                               caption: "normál", colors: [Color(hex: 0x9DBBFF), HZ.blue], lineWidth: 8)
                            .frame(width: 96, height: 96)
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Egészségfigyelő. " + h.headline + ". " + h.sentence
                            + (h.dial.map { " \($0.normal) a \($0.checked) értékből normál." } ?? ""))
    }

    @ViewBuilder private func hzOffChips(_ names: [String]) -> some View {
        ForEach(names, id: \.self) { name in
            HStack(spacing: 5) {
                Circle().fill(HZ.coral).frame(width: 7, height: 7)
                Text(name).font(.caption.weight(.semibold)).foregroundStyle(.white)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(Capsule().fill(HZ.coral.opacity(0.28)))
        }
    }

    // MARK: - explore: every body value with its own trend

    private func hzGroup(_ g: TestState.Group) -> some View {
        let measured = g.metrics.filter(\.measured)
        return VStack(alignment: .leading, spacing: HZSpace.m) {
            HZSectionHead(g.title)
            if measured.isEmpty {
                Text(g.empty).font(HZFont.subhead).foregroundStyle(HZ.ink2).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(measured.enumerated()), id: \.element.id) { i, m in
                HStack(alignment: .center, spacing: HZSpace.m) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(m.title).font(HZFont.subhead.weight(.semibold)).foregroundStyle(HZ.ink)
                        if let s = m.status {
                            Text(s.text).font(.caption).foregroundStyle(s.color).lineLimit(1).minimumScaleFactor(0.8)
                        }
                    }
                    Spacer(minLength: 4)
                    HZCurve(m.series, range: nil, marker: nil, colors: [m.hue.opacity(0.45), m.hue], showDots: false)
                        .frame(width: 84, height: 34)
                        .accessibilityHidden(true)
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(m.value ?? "–").font(HZFont.numberS).foregroundStyle(HZ.ink)
                        Text(m.unit).font(.caption2).foregroundStyle(HZ.ink3)
                    }
                    .frame(minWidth: 64, alignment: .trailing)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(m.accessibility)
                if i < measured.count - 1 { Rectangle().fill(HZ.hairline).frame(height: 1) }
            }
        }
        .hzPanel(.day)
        .id(g.id)
    }
}
