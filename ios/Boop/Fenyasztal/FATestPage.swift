import SwiftUI
import BoopCore
import BoopDesign

/// ATLAS · Fényasztal (mezo-r36n9.434): **Test** on the light table. The wiring is `TestTab`'s own (stores, loads, the
/// calendar's past day, the guided setup, the connect flow); this is only its second composition: the human figure on
/// the stage with Alvás · Súlytrend · Egészség beside it, the doors to the three rooms, then the body's data as a wall
/// of instruments — the same values, states and tap targets as the old page.
extension TestTab {
    private var faDay: Date { testNoon(pastDay ?? today) ?? Date() }

    var faBody: some View {
        let s = state
        return FAPage(page: "Test", day: faDay,
                      week: faWeek(of: faDay, mark: { weighIns.contains($0) ? .dot : .none }),
                      onPick: { pick($0) },
                      onWeek: { pick(faWeekStep(from: faDay, by: $0)) },
                      onCalendar: { calendarOpen = true },
                      controls: { EmptyView() }) { proxy in
            faStage(s, proxy)
            FADoors(doors: faDoors(s))
            VStack(spacing: FA.gap) {
                faSummary(s.hero).id("summary").faArrive(0, shown: faArrived)
                faSleep(s.sleep).id("sleep").faArrive(1, shown: faArrived)
                faWeight(s.weight).id("weight").faArrive(2, shown: faArrived)
                faBodyData().faArrive(3, shown: faArrived)
                if showNudge {
                    faNudge().transition(.opacity.combined(with: .scale(scale: 0.97)))
                }
                ForEach(Array(s.groups.enumerated()), id: \.element.id) { i, g in
                    faGroup(g, loading: s.hero.loading).id(g.id).faArrive(4 + i, shown: faArrived)
                }
            }
            .padding(.horizontal, FA.margin)
        }
        .task { faArrived = true }
    }

    // MARK: - Stage: the figure, the three readouts

    private func faStage(_ s: TestState, _ proxy: ScrollViewProxy) -> some View {
        let h = s.hero
        let (_, _, bm, hasBody) = testBodyParts(testadatok)
        let sleep = FACallout("alvas", title: "Alvás", value: s.sleep.score.map { "\($0)" } ?? (s.sleep.lastNight == nil ? "–" : nil), caption: s.sleep.lastNight,
                              tone: s.sleep.status.map { faStatus($0).tone } ?? .normal,
                              fraction: s.sleep.score.map { min(Double($0), 100) / 100 },
                              anchor: FAFigurePoint.head.unit, hint: "Megnyitja az éjszaka részleteit",
                              voice: s.sleep.lastNight == nil ? "Nincs éjszaka" : s.sleep.status?.text,
                              zoom: ShellPage.room(RoomEntry(.alvas)), action: onSleep)
        let health = FACallout("egeszseg", title: "Egészség", value: h.dial.map { "\($0.normal)/\($0.checked)" },
                               caption: h.dial != nil ? nil : (h.connect ? "nincs kapcsolat" : (h.headline.hasPrefix("Még tanulom") ? "tanulom" : "nincs mérés")),
                               glyph: h.dial != nil ? nil : (h.connect ? "link" : (h.headline.hasPrefix("Még tanulom") ? "hourglass" : nil)),
                               tone: h.dial == nil ? .nodata : (h.off.isEmpty ? .ok : .warm),
                               fraction: h.dial.map { Double($0.normal) / Double(max($0.checked, 1)) },
                               anchor: FAFigurePoint.heart.unit, hint: "Az Egészségfigyelőhöz görget",
                               voice: h.dial.map { "\($0.normal) a \($0.checked) értékből normál" },
                               action: { withAnimation(reduceMotion ? nil : FAMotion.nav) { proxy.scrollTo("summary", anchor: .top) } })
        let weight = FACallout("suly", title: "Súly", value: s.weight.kg, unit: s.weight.kg == nil ? nil : "kg",
                               caption: s.weight.kg == nil ? nil : s.weight.pace.map { $0.replacingOccurrences(of: " kg / hét", with: " kg/hét") },
                               glyph: s.weight.kg == nil || s.weight.pace == nil ? nil : (s.weight.paceUp.map { $0 ? "arrow.up.right" : "arrow.down.right" } ?? "arrow.right"),
                               tone: s.weight.pace == nil ? .normal : faPaceTone(s.weight),
                               anchor: FAFigurePoint.waist.unit, hint: "Megnyitja a Súly részleteit",
                               voice: s.weight.kg == nil ? "Nincs adat" : s.weight.pace.map { "Trend " + $0 },
                               zoom: ShellPage.room(RoomEntry(.suly)), action: onWeight)
        let body = FACallout("testadatok", title: hasBody ? "Napi alap" : "Testadatok", value: hasBody ? bm.base : nil, unit: hasBody ? "kcal" : nil,
                             glyph: hasBody ? nil : "plus",
                             anchor: FAFigurePoint.thigh.unit, hint: "Megnyitja a testadatokat és a célokat", action: onTestadatok)
        return FAHoloStage(left: [sleep, health], right: [weight, body], waiting: h.loading) {
            FAHolo(Image(faFigureAsset(sex: testadatok?.profile?.sex))).faScan(paused: scenePhase != .active)
        }
        .padding(.horizontal, FA.margin)
    }

    // MARK: - Doors

    private func faDoors(_ s: TestState) -> [FADoor] {
        [FADoor(id: "alvas", title: "Alvás", icon: "moon.zzz", image: "fa-tile-alvas", hint: "Megnyitja az Alvás oldalt", action: onSleep),
         FADoor(id: "suly", title: "Súly", icon: "scalemass", image: "fa-tile-suly", hint: "Megnyitja a Súly szobát", action: onWeight),
         FADoor(id: "testadatok", title: "Testadatok", icon: "target", image: "fa-tile-testadatok",
                hint: "Megnyitja a Testadatok és célok oldalt", action: onTestadatok)]
    }

    // MARK: - Egészségfigyelő

    @ViewBuilder private func faSummary(_ h: TestState.Hero) -> some View {
        if h.loading {
            FASkeletonPanel("Egészségfigyelő", icon: "shield.lefthalf.filled", lines: 3)
        } else {
            FAPanel("Egészségfigyelő", icon: "shield.lefthalf.filled", style: h.off.isEmpty ? .standard : .active) {
                VStack(alignment: .leading, spacing: 12) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .center, spacing: 14) { faRing(h); faSummaryText(h) }
                        VStack(alignment: .leading, spacing: 12) { faRing(h); faSummaryText(h) }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Egészségfigyelő. " + h.headline + ". " + h.sentence
                                        + (h.dial.map { " \($0.normal) a \($0.checked) értékből normál." } ?? ""))
                    if let d = h.dial, d.checked > 0 {
                        FASegments(total: d.checked, done: d.normal, tone: .ok).accessibilityHidden(true)
                    }
                    if !h.off.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(h.off, id: \.self) { FACheckRow($0, mark: .warn) }
                        }
                    }
                    if h.connect {
                        Button { FAHaptics.tap(); connecting = true } label: { Label("Kapcsold össze", systemImage: "link") }
                            .buttonStyle(.fa(.primary, wide: true))
                            .accessibilityHint("Megnyitja az Egészség app összekapcsolását")
                    }
                }
            }
        }
    }

    private func faRing(_ h: TestState.Hero) -> some View {
        FARing(value: h.dial.map { Double($0.normal) / Double(max($0.checked, 1)) },
               tone: h.dial == nil ? .nodata : (h.off.isEmpty ? .ok : .warm)) {
            if let d = h.dial {
                VStack(spacing: -2) {
                    Text("\(d.normal)/\(d.checked)").font(FAFont.num(21, .regular, relativeTo: .title3))
                        .monospacedDigit().foregroundStyle(FA.ink).lineLimit(1).minimumScaleFactor(0.6)
                }
            } else {
                Image(systemName: "shield").font(.system(size: 24, weight: .ultraLight)).foregroundStyle(FA.ink3)
            }
        }
        .frame(width: 84, height: 84)
    }

    /// Everything normal: the ring and segments speak (VoiceOver keeps the sentences). Something off: the names of the
    /// off values follow below; connect / learning states keep their one headline.
    @ViewBuilder private func faSummaryText(_ h: TestState.Hero) -> some View {
        if h.dial == nil {
            Text(h.headline).font(FAFont.headline).foregroundStyle(FA.ink).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Alvás

    private func faSleep(_ s: TestState.Sleep) -> some View {
        FAPanel("Alvás", icon: "moon.zzz", trailing: s.score.map { "\($0)" }) {
            VStack(alignment: .leading, spacing: 12) {
                Button { FAHaptics.tap(); onSleep() } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        if let n = s.lastNight { FAReadout(n, size: 36) } else {
                            FAReadout("–", size: 36, tone: .nodata).accessibilityLabel("Nincs éjszaka")
                        }
                        if let t = s.times { Text(t).font(FAFont.body).foregroundStyle(FA.ink2) }
                        if let st = s.status { faStatusLine(st) }
                        if !s.nights.compactMap({ $0 }).isEmpty {
                            FATestNights(nights: s.nights, band: s.band).frame(height: 84).padding(.top, 4)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(FAPressStyle())
                .accessibilityElement(children: .combine)
                .accessibilityHint("Megnyitja az éjszaka részleteit")
                faActions(primary: "Részletek", onPrimary: onSleep, secondary: "Rögzítés", onSecondary: { openPick(.quick(.sleep)) })
            }
        }
    }

    // MARK: - Súly

    private func faWeight(_ w: TestState.Weight) -> some View {
        FAPanel("Súly", icon: "scalemass", trailing: w.lastWeighIn) {
            VStack(alignment: .leading, spacing: 12) {
                Button { FAHaptics.tap(); onWeight() } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        if let g = w.goal { Text(g).font(FAFont.bodyStrong).foregroundStyle(FA.ink).fixedSize(horizontal: false, vertical: true) }
                        if let kg = w.kg { FAReadout(kg, unit: "kg", size: 36) } else { FAReadout("–", size: 36, tone: .nodata) }
                        if let p = w.pace {
                            HStack(spacing: 6) {
                                if let up = w.paceUp {
                                    Image(systemName: up ? "arrow.up.right" : "arrow.down.right")
                                        .font(.system(size: 13, weight: .semibold)).accessibilityHidden(true)
                                }
                                Text(p).font(FAFont.bodyStrong).fixedSize(horizontal: false, vertical: true)
                                    .accessibilityLabel("Trend " + p)
                            }
                            .foregroundStyle(faPaceTone(w).color)
                        }
                        if let when = w.latestWhen, let kg = w.latestKg {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(when): \(kg) kg").font(FAFont.bodyStrong).foregroundStyle(FA.ink)
                                if let d = w.latestDelta { Text(d).font(FAFont.body).foregroundStyle(FA.ink2) }
                            }
                            .fixedSize(horizontal: false, vertical: true)
                        }
                        if let t = w.toGoal {
                            HStack(spacing: 7) {
                                Image(systemName: "flag.checkered").font(.system(size: 14, weight: .light)).foregroundStyle(FA.light)
                                    .accessibilityHidden(true)
                                Text(t).font(FAFont.bodyStrong).foregroundStyle(FA.ink).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        if let n = w.note { Text(n).font(FAFont.caption).foregroundStyle(FA.ink3).fixedSize(horizontal: false, vertical: true) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(FAPressStyle())
                .accessibilityElement(children: .combine)
                .accessibilityHint("Megnyitja a Súly részleteit")
                faActions(primary: "Részletek", onPrimary: onWeight, secondary: "Mérés", onSecondary: { openPick(.quick(.weight)) })
            }
        }
    }

    private func faPaceTone(_ w: TestState.Weight) -> FATone {
        if w.paceColor == VK.better { return .ok }
        if w.paceColor == VK.worse { return .warm }
        return .normal
    }

    // MARK: - Testadatok és célok

    private func faBodyData() -> some View {
        let (goal, series, m, hasData) = testBodyParts(testadatok)
        return FAPanel("Testadatok", icon: "target") {
            VStack(alignment: .leading, spacing: 12) {
                Button { FAHaptics.tap(); onTestadatok() } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        if hasData {
                            Text("Napi alap").font(FAFont.caption).foregroundStyle(FA.ink2)
                            FAReadout(m.base, unit: "kcal", size: 36)
                            if let goal { FAChip(goal.pill, icon: goal.trajectory.symbol) }
                            if let line = m.sourceLine {
                                Text(line).font(FAFont.body).foregroundStyle(FA.ink2).fixedSize(horizontal: false, vertical: true)
                            }
                            if series.count > 1 { FASpark(series).frame(height: 56) }
                            if let f = m.footnote {
                                Text(f).font(FAFont.caption).foregroundStyle(FA.ink2).fixedSize(horizontal: false, vertical: true)
                            }
                        } else if testadatok?.loading ?? false {
                            FABone(140, height: 30).faShimmer().accessibilityLabel("Betöltés")
                        } else {
                            Label("Add meg az adataidat", systemImage: "plus")
                                .font(FAFont.body).foregroundStyle(FA.ink)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(FAPressStyle())
                .accessibilityElement(children: .combine)
                .accessibilityHint("Megnyitja a testadatokat és a célokat")
                Button { FAHaptics.tap(); if m.wizard { wizard = true } else { onTestadatok() } } label: {
                    Label(m.primaryLabel, systemImage: "arrow.right")
                }
                .buttonStyle(.fa(.primary, wide: true))
                .accessibilityHint(m.wizard ? "Elindítja a vezetett beállítást" : "Megnyitja a testadatokat és a célokat")
            }
        }
    }

    private func faNudge() -> some View {
        FAPanel("Pontosabb keret", icon: "sparkle", style: .active) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Hiányzik a célod vagy az életmódod.")
                    .font(FAFont.body).foregroundStyle(FA.ink2).fixedSize(horizontal: false, vertical: true)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { nudgeButtons }
                    VStack(spacing: 10) { nudgeButtons }
                }
            }
        }
    }

    @ViewBuilder private var nudgeButtons: some View {
        Button { FAHaptics.tap(); answerNudge(); wizard = true } label: { Text("Beállítom") }
            .buttonStyle(.fa(.primary, wide: true))
            .accessibilityHint("Elindítja a vezetett beállítást")
        FAIconButton("xmark", label: "Most nem") { FAHaptics.tap(); answerNudge() }
            .accessibilityHint("Elrejti ezt a kártyát. A Testadatok oldalon később is beállíthatod.")
    }

    // MARK: - The measured groups

    @ViewBuilder private func faGroup(_ g: TestState.Group, loading: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            FASectionLabel(g.title)
            if g.metrics.contains(where: \.measured) {
                let rows = stride(from: 0, to: g.metrics.count, by: 2).map { Array(g.metrics[$0..<min($0 + 2, g.metrics.count)]) }
                ForEach(rows, id: \.first?.id) { row in
                    if row.count == 2 {
                        FAPair { FATestMetric(metric: row[0]) } right: { FATestMetric(metric: row[1]) }
                    } else {
                        FATestMetric(metric: row[0])
                    }
                }
            } else if loading {
                FAPair { FASkeletonPanel(lines: 3) } right: { FASkeletonPanel(lines: 3) }
            } else {
                FAPanel(style: .quiet) {
                    Text(g.empty).font(FAFont.body).foregroundStyle(FA.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: - Pieces

    private func faStatusLine(_ st: TestStatus) -> some View {
        let t = faStatus(st)
        return HStack(spacing: 6) {
            Image(systemName: st.icon).font(.system(size: 13, weight: .regular)).accessibilityHidden(true)
            Text(st.text).font(FAFont.bodyStrong).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(t.tone == .normal ? FA.ink2 : t.tone.color)
    }

    private func faActions(primary: String, onPrimary: @escaping () -> Void, secondary: String, onSecondary: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Spacer(minLength: 0)
            FAIconButton("plus", label: secondary) { FAHaptics.tap(); onSecondary() }
            FAIconButton("chevron.right", label: primary, lit: true) { FAHaptics.tap(); onPrimary() }
        }
    }
}

// MARK: - The figure

/// The stage figure by the profile's sex field ("M" / "F"); anything else, unknown or not loaded is the neutral figure.
func faFigureAsset(sex: String?) -> String {
    switch sex?.uppercased() {
    case "M": "fa-holo-figure-m"
    case "F": "fa-holo-figure-f"
    default: "fa-holo-figure-n"
    }
}

// MARK: - Status mapping

/// The old status line's colour as the wall's signal: green-ish normal, warm out of range, quiet otherwise.
private func faStatus(_ s: TestStatus) -> (tone: FATone, mark: FACheckRow.Mark) {
    if s.text == TestStatus.normal.text || s.text == TestStatus.better.text { return (.ok, .ok) }
    if s.icon == "exclamationmark.circle.fill" { return (.warm, .warn) }
    return (.normal, .idle)
}

// MARK: - One measured value

/// A small instrument panel: name and span, the value with its unit, the state word, the trend over the usual band.
/// Not tappable, as today.
private struct FATestMetric: View {
    let metric: TestState.Metric

    var body: some View {
        let m = metric
        let parts = m.title.components(separatedBy: " · ")
        let name = parts.first ?? m.title
        let span = parts.count > 1 ? parts[1] : nil
        let tone = m.status.map { faStatus($0).tone } ?? .normal
        let series = m.series.compactMap { $0 }
        FAPanel(name, icon: m.icon, trailing: span) {
            VStack(alignment: .leading, spacing: 8) {
                FAReadout(m.value ?? "–", unit: m.value == nil ? nil : m.unit, size: 30, tone: m.value == nil ? .nodata : .normal)
                if let st = m.status {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Image(systemName: st.icon).font(.system(size: 11, weight: .regular)).accessibilityHidden(true)
                        Text(st.text).font(FAFont.caption).fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(tone == .normal ? FA.ink2 : tone.color)
                }
                if series.count > 1 {
                    FASpark(series, band: m.band, tone: tone == .warm ? .warm : .normal).frame(height: 44)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.accessibility)
    }
}

// MARK: - Fourteen nights

/// The last fourteen nights as bars over your usual length; the last night lit, a missing night a dotted stub.
private struct FATestNights: View {
    let nights: [Double?]
    let band: ClosedRange<Double>?

    var body: some View {
        Canvas { ctx, size in
            guard !nights.isEmpty else { return }
            let vs = nights.compactMap { $0 } + (band.map { [$0.lowerBound, $0.upperBound] } ?? [])
            let hi = (vs.max() ?? 480) * 1.12
            func y(_ v: Double) -> CGFloat { size.height * CGFloat(1 - v / max(hi, 1)) }
            let slot = size.width / CGFloat(nights.count), w = max(slot * 0.56, 3)
            if let band {
                let top = y(band.upperBound), bottom = y(band.lowerBound)
                ctx.fill(Path(roundedRect: CGRect(x: 0, y: top, width: size.width, height: max(bottom - top, 1)), cornerRadius: 3),
                         with: .color(FA.light.opacity(0.14)))
            }
            for (i, v) in nights.enumerated() {
                let x = slot * CGFloat(i) + (slot - w) / 2
                guard let v else {
                    ctx.stroke(Path { p in p.move(to: CGPoint(x: x + w / 2, y: size.height - 2)); p.addLine(to: CGPoint(x: x + w / 2, y: size.height - 12)) },
                               with: .color(FA.ink3), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1.5, 3]))
                    continue
                }
                let rect = CGRect(x: x, y: y(v), width: w, height: size.height - y(v))
                let path = Path(roundedRect: rect, cornerRadius: w / 2)
                if i == nights.count - 1 {
                    var glow = ctx
                    glow.addFilter(.blur(radius: 5))
                    glow.fill(path, with: .color(FA.light.opacity(0.7)))
                    ctx.fill(path, with: .color(FA.light))
                } else {
                    let inBand = band?.contains(v) ?? true
                    ctx.fill(path, with: .color(inBand ? FA.ink3.opacity(0.55) : FA.warm.opacity(0.8)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
