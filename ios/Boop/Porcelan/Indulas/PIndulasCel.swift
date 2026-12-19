import SwiftUI
import BoopCore
import BoopDesign

// MARK: - 2. A célod: goal, tempo, lifestyle, sleep, and the base plan they add up to

/// 8 · „Merre tartasz?" The three directions of today's setup, and where to for the two that move.
struct PICelPage: View {
    @Bindable var m: IndulasModel
    var body: some View {
        PCStepPage("Merre tartasz?", scene: "cel", mark: m.mark, onBack: m.backAction) {
            VStack(spacing: 12) {
                ForEach(TDTrajectory.allCases) { t in
                    PIChoiceRow(symbol: t.symbol, title: t.title, line: t.line, picked: m.trajectory == t) { m.pick(trajectory: t) }
                }
            }
            .sensoryFeedback(.selection, trigger: m.trajectory)
            if m.trajectory != .maintain {
                VStack(spacing: 6) {
                    PCScale(label: "Célsúly", value: m.targetKg, step: 0.5, range: 35...200, hue: .action,
                            format: { tdKg($0) },
                            onChange: { m.targetKg = $0 },
                            onSet: { typed in
                                if let v = Double(typed.replacingOccurrences(of: ",", with: ".")) { m.targetKg = min(200, max(35, v)) }
                            })
                    Text(m.hasWeight ? "kiló a célod · most \(tdKg(m.weightKg))" : "kiló a célod").font(PCFont.body).foregroundStyle(PC.ink3)
                        .frame(maxWidth: .infinity)
                }
            }
        } foot: {
            PCStepFoot("Tovább") { m.next() }
        }
    }
}

/// 9 · „Milyen tempóban?" The server's three offers; one that would be too fast is shown but cannot be chosen.
struct PITempoPage: View {
    @Bindable var m: IndulasModel
    var body: some View {
        PCStepPage("Milyen tempóban?", why: "A Közepes a legtöbbeknek jól tartható.", scene: "futas", mark: m.mark, onBack: m.backAction) {
            VStack(spacing: 12) {
                if m.offers.isEmpty {
                    ForEach(TDTempo.allCases, id: \.self) { t in
                        PIChoiceRow(pace: Self.pace(t), title: t.name, line: m.hasWeight ? "Számolom…" : nil, picked: m.tempo == t) { m.tempo = t }
                    }
                } else {
                    ForEach(m.offers) { o in
                        PIChoiceRow(pace: Self.pace(o.tempo), title: o.tempo.name, line: Self.line(o), picked: m.tempo == o.tempo,
                                    enabled: o.ok) { m.tempo = o.tempo }
                    }
                }
            }
            .sensoryFeedback(.selection, trigger: m.tempo)
        } foot: {
            PCStepFoot("Tovább") { m.next() }
        }
    }

    static func pace(_ t: TDTempo) -> Int { switch t { case .kimelet: 1; case .kozepes: 2; case .gyors: 3 } }
    /// „0,4 kg hetente · 2 050 kcal · 2027. márc. 14."
    static func line(_ o: IndulasTempoOffer) -> String {
        guard o.ok else { return "Ez most túl gyors lenne." }
        return [o.kgPerWeek.map { "\(tdKg($0, digits: $0 < 0.2 ? 2 : 1)) kg hetente" }, o.kcal.map { "\(piThousands($0)) kcal" }, o.arrives]
            .compactMap { $0 }.joined(separator: " · ")
    }
}

/// 2350 → „2 350": thousands with a space that never breaks the line.
func piThousands(_ n: Int) -> String {
    let digits = String(abs(n))
    var out = ""
    for (i, ch) in digits.enumerated() {
        if i > 0, (digits.count - i) % 3 == 0 { out.append("\u{00A0}") }
        out.append(ch)
    }
    return n < 0 ? "−" + out : out
}

/// 10 · „Milyen egy napod?" Leaving it forward writes the lifestyle.
struct PIEletmodPage: View {
    @Bindable var m: IndulasModel
    var body: some View {
        PCStepPage("Milyen egy napod?", why: "Az edzéseken kívül.", scene: "eletmod", mark: m.mark, onBack: m.backAction) {
            VStack(spacing: 12) {
                ForEach(TDActivity.allCases) { a in
                    PIChoiceRow(symbol: Self.symbol(a), title: a.title, line: a.line, picked: m.activity == a) { m.activity = a }
                }
            }
            .sensoryFeedback(.selection, trigger: m.activity)
        } foot: {
            PCStepFoot("Tovább", busy: m.busy, problem: m.problem) { Task { await m.saveLifestyle() } }
        }
    }
}

extension PIEletmodPage {
    /// Drawn icons only: a desk day has no drawing of its own yet, the paper stands for it.
    static func symbol(_ a: TDActivity) -> String {
        switch a { case .desk: "doc.text.fill"; case .mixed: "figure.walk"; case .physical: "figure.strengthtraining.traditional" }
    }
}

/// 11 · „Mikor kelsz?" / „Mikor fekszel le?" One anchor; the need is counted, the hour is theirs.
struct PIAlvasPage: View {
    @Bindable var m: IndulasModel
    var body: some View {
        PCStepPage(m.wake ? "Mikor kelsz?" : "Mikor fekszel le?", why: "Az alvásigényt én számolom, az időpontot te adod.",
                   scene: m.wake ? "ebredes" : "alvas", mark: m.mark, onBack: m.backAction) {
            HStack(spacing: 10) {
                PCChip("Ébredés", selected: m.wake) { setWake(true) }
                PCChip("Lefekvés", selected: !m.wake) { setWake(false) }
                Spacer(minLength: 0)
            }
            DatePicker(m.wake ? "Ébredés" : "Lefekvés", selection: $m.anchor, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel).labelsHidden()
                .environment(\.locale, Locale(identifier: "hu_HU"))
                .frame(maxWidth: .infinity)
                .background { PCPressed(radius: PC.tileRadius) }
        } foot: {
            PCStepFoot("Tovább") { m.next() }
        }
    }

    private func setWake(_ on: Bool) {
        guard on != m.wake else { return }
        m.wake = on
        m.anchor = Calendar.current.date(from: DateComponents(hour: on ? 6 : 22, minute: on ? 30 : 45)) ?? m.anchor
    }
}

/// 12 · „Elkészült az alapterved": the proposal, read; every answer behind it one tap away.
struct PITervPage: View {
    @Bindable var m: IndulasModel
    var body: some View {
        PCStepPage(m.hasWeight ? "Elkészült az alapterved" : "Majdnem kész az alapterved", scene: "siker", mark: m.mark, onBack: m.backAction) {
            budget
            sleep
            PIShelf {
                row("Cél", m.trajectory == .maintain ? "Tartás" : "\(m.trajectory.title) · \(tdKg(m.targetKg)) kg", .cel)
                if m.trajectory != .maintain {
                    PCRule(inset: 18)
                    row("Tempó", m.tempo.name, .tempo)
                }
                PCRule(inset: 18)
                row("Életmód", m.activity.title, .eletmod)
                PCRule(inset: 18)
                row(m.wake ? "Ébredés" : "Lefekvés", tdTime(m.anchor), .alvas)
            }
        } foot: {
            // with a weigh-in the goal is saved only with its numbers in view
            PCStepFoot("Így jó", busy: m.busy, disabled: m.hasWeight && m.plan == nil,
                       problem: m.plan == nil && !m.planLoading && m.hasWeight ? nil : m.problem) {
                Task { await m.acceptPlan() }
            }
        }
    }

    @ViewBuilder private var budget: some View {
        PCWell(padding: 20, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Napi keret").pcLabel()
                if let p = m.plan {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(piThousands(p.trainDayKcal)).font(PCFont.number(46, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                        Text("kcal").font(PCFont.body).foregroundStyle(PC.ink2)
                        Spacer(minLength: 0)
                    }
                    Text(p.restDayKcal.map { "edzésnapon · pihenőnapon \(piThousands($0))" } ?? "minden nap")
                        .font(PCFont.body).foregroundStyle(PC.ink2)
                } else if m.planLoading {
                    PCBone(width: 150, height: 40, radius: 12)
                    PCBone(width: 210, height: 14)
                } else if !m.hasWeight {
                    Text("Az első mérlegelés után számolom.").font(PCFont.tile).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("A válaszaidat megjegyeztem, nem kérdezem újra.").font(PCFont.body).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(m.problem ?? "Most nem tudom kiszámolni.").font(PCFont.tile).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    PCSecondaryButton("Újra próbálom") { m.retryPlan() }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var sleep: some View {
        if let p = m.plan, let need = p.sleepNeedMin {
            PCWell(padding: 18, radius: PC.tileRadius) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Alvásigény").pcLabel()
                        Text(tdNeedText(need)).font(PCFont.number(26, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                    }
                    Spacer(minLength: 12)
                    if let bed = p.bedtime, let wake = p.wake {
                        Text("\(bed) – \(wake)").font(PCFont.number(17, .medium, relativeTo: .body)).foregroundStyle(PC.ink2)
                            .accessibilityLabel("Lefekvés \(bed), ébredés \(wake)")
                    }
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func row(_ label: String, _ value: String, _ page: IndulasPage) -> some View {
        Button { m.edit(page) } label: {
            HStack(spacing: 12) {
                Text(label).font(PCFont.body).foregroundStyle(PC.ink2)
                Spacer(minLength: 8)
                Text(value).font(PCFont.bodyStrong).foregroundStyle(PC.ink).multilineTextAlignment(.trailing)
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(PC.ink3).accessibilityHidden(true)
            }
            .padding(.horizontal, 18).frame(minHeight: 52).contentShape(Rectangle())
        }
        .buttonStyle(PCPress(tick: false))
        .accessibilityLabel("\(label): \(value)")
        .accessibilityHint("Megnyitja a kérdést, hogy átírd.")
    }
}
