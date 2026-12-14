import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Ma

/// Ma: what today says (the weigh-in and the trend), the three numbers, the curve against the plan, this week's
/// weigh-ins, the goal's row, and the rule in words.
struct SulyMa: View {
    let store: SulyStore?
    let openInfo: (SulyInfo) -> Void
    let openEvad: () -> Void
    let capture: () -> Void
    let ask: () -> Void
    private let hue = sulyGold
    private let calendar = sulyCalendar()

    var body: some View {
        if let store, let s = store.snapshot {
            let today = sulyTodayString(calendar)
            let week = sulyThisWeek(s.logs, today: today, calendar: calendar)
            highlight(s, week: week, store: store)
            VKStatRow(stats(s), hue: hue)
            curveBlock(s)
            if week.isEmpty {
                VKCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("A hét mérései").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        sulyQuietLine("Ezen a héten még nincs mérés. A trend a múlt hét méréseiből él tovább.")
                    }
                }
            } else {
                VKList(title: "A hét mérései", trailing: "\(week.count) mérés", rows: week.map { sulyLogRow($0, calendar: calendar) }, hue: hue)
            }
            VKList(title: "A cél", rows: [goalRow(s.season)], hue: hue)
            VKList(rows: [VKListRow(id: "rule", icon: "info.circle", title: sulyRuleInfo.title) { openInfo(sulyRuleInfo) }], hue: hue)
        } else if let store, let problem = store.problem {
            VKBlockState(title: "Ma", failed: problem == .offline ? "Nincs net, és még nincs elmentett adatom." : "A szerver most nem válaszolt.",
                         retry: { Task { await store.load(force: true) } })
        } else {
            VKBlockState(title: "Ma")
        }
        VKAskRow("Kérdezd meg Boopot a súlyodról") { ask() }
    }

    private func highlight(_ s: SulySnapshot, week: [SulyLog], store: SulyStore) -> some View {
        let today = sulyTodayString(calendar)
        let trend = s.trend?.latestTrendKg ?? s.season?.weight.trendKg
        let rate = s.trend?.last4wRateKgPerWeek
        let direction = rate.map { $0 < -0.05 ? "a trend tovább csúszik lefelé" : ($0 > 0.05 ? "a trend felfelé megy" : "a trend áll") } ?? "a trendhez még kevés a mérés"
        let text: String
        let sub: String
        if let todays = sulyToday(s.logs, today: today) {
            text = trend.map { "Ma \(sulyKg(todays.kg)) kg — a trend \(sulyKg($0))." } ?? "Ma \(sulyKg(todays.kg)) kg."
            sub = "\(week.count) mérés a héten; \(direction)."
        } else if week.isEmpty {
            text = "A héten még nem mértél"
            sub = trend.map { "A trended \(sulyKg($0)) kg; \(direction)." } ?? "Lépj a mérlegre: a trend a mérésekből él."
        } else {
            text = "Ma még nem mértél"
            sub = "\(week.count) mérés a héten; \(direction)."
        }
        return VKTintCard(hue: sulyGold) {
            VStack(alignment: .leading, spacing: 10) {
                VKGlossCardHead(symbol: "scalemass.fill", art: "ikon-weight", hue: sulyGold, title: "Ami ma számít", trailing: store.ageText.map { "\($0) frissítve" }, arrow: false)
                Text(text).font(.title3.weight(.semibold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                Text(sub).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                if store.offline, let age = store.ageText {
                    Text("Nincs net — a \(age) elmentett adatot látod.").font(.footnote).foregroundStyle(VK.worse)
                }
                VKButton("Súly rögzítése") { capture() }.padding(.top, 4)
            }
        }
    }

    private func stats(_ s: SulySnapshot) -> [VKStat] {
        let trend = s.trend?.latestTrendKg ?? s.season?.weight.trendKg
        let rate = s.trend?.last4wRateKgPerWeek
        let course = SulyCourse(trajectory: s.season?.head.trajectory)
        var out = [VKStat(value: trend.map(sulyKg), unit: "kg", label: "most (trend)",
                          trend: rate.map { $0 < -0.05 ? -1 : ($0 > 0.05 ? 1 : 0) } ?? 0, hot: true)]
        if let season = s.season {
            if course == .maintain, let band = season.weight.band ?? season.pillars.weight.band {
                out.append(VKStat(value: "\(sulyKg(band.lowKg))–\(sulyKg(band.highKg))", unit: "kg", label: "a sáv"))
            } else if let target = season.weight.targetKg {
                out.append(VKStat(value: sulyKg(target), unit: "kg",
                                  label: sulyDateText(season.pillars.weight.targetDate).map { "a cél · \($0)" } ?? "a cél"))
            }
            // The word follows the trend's own direction; a plan going the other way says where it points.
            let what = rate.map { $0 > 0 ? "heti hízás" : "heti fogyás" } ?? (course == .bulk ? "heti hízás" : "heti fogyás")
            let planned = season.weight.kgPerWeek.map { p in
                let wrongWay = rate.map { ($0 > 0) != (p > 0) } ?? false
                return "terv \(sulyKg(abs(p)))" + (wrongWay ? (p > 0 ? " felfelé" : " lefelé") : "")
            }
            out.append(VKStat(value: rate.map { sulyKg(abs($0)) }, unit: "kg",
                              label: [what, planned].compactMap { $0 }.joined(separator: " · ")))
        } else {
            out.append(VKStat(value: rate.map { sulyKg(abs($0)) }, unit: "kg",
                              label: rate.map { $0 < 0 ? "heti fogyás" : "heti hízás" } ?? "heti változás"))
            out.append(VKStat(value: s.logs.isEmpty ? nil : "\(s.logs.count)", unit: "", label: "mérés eddig"))
        }
        return out
    }

    @ViewBuilder private func curveBlock(_ s: SulySnapshot) -> some View {
        if let c = sulyCurve(s.season, trend: s.trend) {
            VKTintCard(hue: sulyGold) {
              VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("A súlyod").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    Spacer()
                    Text(sulyCurveTrailing(s.season)).font(.footnote).foregroundStyle(VK.ink3)
                }
                VKPlanCurve(values: c.values, labels: c.labels, hue: hue, target: c.target, now: c.now, planAfterNow: s.season != nil)
                    .frame(height: 160)
                if let season = s.season, let target = season.weight.targetKg,
                   let trend = s.trend?.latestTrendKg ?? season.weight.trendKg, let start = season.weight.series.first?.kg {
                    let done = start - trend, left = trend - target
                    let rate = s.trend?.last4wRateKgPerWeek ?? 0
                    let weeks = abs(rate) > 0.01 && (left * rate) < 0 ? Int((abs(left) / abs(rate)).rounded(.up)) : nil
                    VKStatRow([
                        VKStat(value: sulyKg(abs(done)), unit: "kg", label: done < 0 ? "eddig feljött" : "eddig lement", hot: true),
                        VKStat(value: sulyKg(abs(left)), unit: "kg", label: "van még hátra"),
                        VKStat(value: weeks.map { "\($0)" }, unit: "hét", label: "ennyi kell még ezen az ütemen"),
                    ], hue: hue)
                }
              }
            }
        } else {
            VKCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("A súlyod").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                    sulyQuietLine("Két mérés után megjelenik a trended vonala.")
                }
            }
        }
    }

    private var openEvadAction: @MainActor @Sendable () -> Void { { [openEvad] in openEvad() } }

    /// The goal as one row: the target and its date (or the band), the planned pace, and where it is changed.
    private func goalRow(_ season: EvadOverview?) -> VKListRow {
        // Évad is hidden (`mezo-r36n9.288.3`): the row shows the goal but points nowhere
        let evadShown = !HiddenAreas.isHidden(HiddenArea.evad)
        guard let season else {
            if !evadShown { return VKListRow(id: "goal", icon: "star.fill", title: "Nincs Rutin") }
            return VKListRow(id: "goal", icon: "star.fill", title: "Nincs Rutin", sub: "a súlycélt a Rutinban állítod") { openEvad() }
        }
        let course = SulyCourse(trajectory: season.head.trajectory)
        if course == .maintain, let band = season.weight.band ?? season.pillars.weight.band {
            return VKListRow(id: "goal", icon: "star.fill", title: "Tartás · \(sulyKg(band.lowKg))–\(sulyKg(band.highKg)) kg",
                             sub: evadShown ? "a Rutin súlyának tartása · a Rutinban módosítod" : "a Rutin súlyának tartása",
                             action: evadShown ? openEvadAction : nil)
        }
        let title = [season.weight.targetKg.map { "\(sulyKg($0)) kg" }, sulyDateText(season.pillars.weight.targetDate)]
            .compactMap { $0 }.joined(separator: " · ")
        let sub = [season.weight.kgPerWeek.map { "heti \(sulyKg(abs($0))) kg" }, evadShown ? "a Rutinban módosítod" : nil].compactMap { $0 }.joined(separator: " · ")
        return VKListRow(id: "goal", icon: "star.fill", title: title.isEmpty ? season.head.title : title, sub: sub,
                         action: evadShown ? openEvadAction : nil)
    }
}

// MARK: - Test

/// Test: the body as the Feelfit scale sees it — fat %, lean mass, the BMI — and the 90-day lines behind them.
struct SulyTest: View {
    let store: SulyStore?
    let openInfo: (SulyInfo) -> Void
    let ask: () -> Void
    private let hue = sulyGold

    var body: some View {
        if let store, let s = store.snapshot {
            let now = Date()
            let fat = sulyLatest(s.fatPct, now: now), lean = sulyLatest(s.leanKg, now: now)
            VKStatRow([
                VKStat(value: fat.map { sulyKg($0) }, unit: "%", label: "testzsír", trend: trendOf(s.fatPct), hot: true),
                VKStat(value: lean.map { sulyKg($0) }, unit: "kg", label: "izomtömeg", trend: trendOf(s.leanKg)),
                VKStat(value: store.bmi.map { sulyKg($0) }, unit: "", label: s.heightCm == nil ? "BMI · nincs magasság" : "BMI"),
            ], hue: hue)
            if let age = store.ageText {
                Text(store.offline ? "Nincs net — a \(age) elmentett adatot látod." : "Frissítve: \(age)")
                    .font(.footnote).foregroundStyle(store.offline ? VK.worse : VK.ink3)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
            }
            line("Testzsír", samples: s.fatPct, unit: "%")
            line("Izomtömeg", samples: s.leanKg, unit: "kg")
            if s.fatPct.isEmpty && s.leanKg.isEmpty {
                VKNote(icon: "scalemass", title: "A Feelfit mérleg",
                       line: "A testzsír és az izomtömeg a Feelfit mérlegről, az Apple Egészségen át jön ide. Még nincs mérés az elmúlt 90 napból.")
            }
            VKList(rows: [VKListRow(id: "body", icon: "info.circle", title: sulyBodyInfo.title) { openInfo(sulyBodyInfo) }], hue: hue)
        } else if let store, let problem = store.problem {
            VKBlockState(title: "Test", failed: problem == .offline ? "Nincs net, és még nincs elmentett adatom." : "A szerver most nem válaszolt.",
                         retry: { Task { await store.load(force: true) } })
        } else {
            VKBlockState(title: "Test")
        }
        VKAskRow("Kérdezd meg Boopot a testedről") { ask() }
    }

    private func trendOf(_ samples: [SulyBodySample]) -> Int {
        guard samples.count >= 2, let first = samples.first?.value, let last = samples.last?.value else { return 0 }
        return last < first - 0.05 ? -1 : (last > first + 0.05 ? 1 : 0)
    }

    @ViewBuilder private func line(_ label: String, samples: [SulyBodySample], unit: String) -> some View {
        if samples.count >= 2 {
            VKTintCard(hue: sulyGold) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        Spacer()
                        Text("90 nap").font(.footnote).foregroundStyle(VK.ink3)
                    }
                    let values = samples.map(\.value)
                    VKPlanCurve(values: values, labels: lineLabels(samples), hue: hue, now: values.count - 1)
                        .frame(height: 130)
                    Text("\(samples.count) mérés · a Feelfit mérlegről, az Apple Egészségen át.").font(.footnote).foregroundStyle(VK.ink3)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(label), 90 nap: legutóbb \(sulyKg(samples[samples.count - 1].value)) \(unit)")
        }
    }

    /// The first sample's date under the line's start, „ma" under its end.
    private func lineLabels(_ samples: [SulyBodySample]) -> [String] {
        var labels = Array(repeating: "", count: samples.count)
        labels[0] = shortDate(samples[0].date)
        labels[samples.count - 1] = "ma"
        return labels
    }

    private func shortDate(_ d: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = Calendar.current.timeZone
        return sulyShortDate(f.string(from: d))
    }
}

// MARK: - Napló

/// Napló: every weigh-in, by week, this week first, with the week's average.
struct SulyNaplo: View {
    let store: SulyStore?
    let capture: () -> Void
    private let hue = sulyGold
    private let calendar = sulyCalendar()

    var body: some View {
        if let store, let s = store.snapshot {
            let weeks = sulyWeeks(s.logs, today: sulyTodayString(calendar), calendar: calendar)
            if weeks.isEmpty {
                VKNote(icon: "scalemass", title: "Mérések",
                       line: "Még nincs mérés az elmúlt tizenkét hétből. Lépj a mérlegre, vagy rögzíts egyet kézzel.")
                VKButton("Súly rögzítése") { capture() }
            }
            ForEach(weeks, id: \.label) { w in
                VKList(title: vkSentence(w.label), trailing: w.averageKg.map { "átlag \(sulyKg($0)) kg" },
                       rows: w.logs.map { sulyLogRow($0, calendar: calendar) }, hue: hue)
            }
            if !weeks.isEmpty, s.logs.count > weeks.reduce(0) { $0 + $1.logs.count } {
                sulyQuietLine("A régebbi méréseid a trendben élnek tovább.")
            }
        } else if let store, let problem = store.problem {
            VKBlockState(title: "Napló", failed: problem == .offline ? "Nincs net, és még nincs elmentett adatom." : "A szerver most nem válaszolt.",
                         retry: { Task { await store.load(force: true) } })
        } else {
            VKBlockState(title: "Napló")
        }
    }
}
