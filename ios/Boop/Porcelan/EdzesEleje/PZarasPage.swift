import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the workout's closing on ONE page (Átépítés 19, `mezo-r36n9.421.42`).
//
// The owner, 2026-12-22: „vonjuk össze a két oldalt … csillagok, medálok, ismétlés és súly mozgatva, alatta a gyakorlat
// lista, alatta muscle map … tagoltan, egységesen, legyen strukturált, minden legyen helye." So there is no
// „Részletek" step: `WorkoutCeremony` shows this page from the first frame. Every part is the same `PZarasSection`: a
// title, and one white card under it with the same edge, padding and hairlines. A part with nothing to say is left out.
//
// An extension of `WorkoutCeremonyDetails`: the same frozen facts, block choice (`pick`), day read (`movement`) and
// note; the pass (`CeremonyPass`: the clock, the single haptic, a tap finishes it) comes from the ceremony.

extension WorkoutCeremonyDetails {
    var porcelainFace: some View {
        let records = PZarasFacts.records(facts.records, block: block)
        return ScrollView {
            VStack(alignment: .leading, spacing: PC.groupGap) {
                pLead
                if !records.isEmpty {
                    PZarasSection("Ez a tiéd mostantól", icon: "trophy.fill") { PZarasRecords(records: records) }
                        .modifier(PZarasArrival(pass: pass, from: CeremonyClock.record, length: 0.35))
                }
                pBody
                    .modifier(PZarasArrival(pass: pass, from: CeremonyClock.cards, length: 0.45))
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.4), value: day)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.4), value: energy)
            .padding(.horizontal, PC.margin).padding(.top, 14).padding(.bottom, 22)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .pcWidePage()
        .scrollDisabled(!(pass?.settled ?? true))
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PKozbenButton(title: review ? "Vissza" : "Vissza a mai napra", action: onDone)
                .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                .frameProbe("cer.done")
                .padding(.horizontal, PC.margin).padding(.top, 14).padding(.bottom, 8)
                .background { PElejeFootFade() }
                .modifier(PZarasArrival(pass: pass, from: CeremonyClock.workoutTotal - 0.3, length: 0.3))
        }
        .overlay {
            // Up from the first frame. A tap anywhere during the pass only finishes it.
            if let pass, !pass.settled {
                Color.clear.contentShape(Rectangle()).ignoresSafeArea()
                    .pcTap { onSkip() }
                    .accessibilityHidden(true)
            }
        }
        .environment(\.pcSkin, .edzes)
        #if DEBUG
        .task {
            if PZaras.opensNote, !review, notes != nil {
                try? await Task.sleep(for: .seconds(1))
                onNote()
            }
        }
        #endif
    }

    /// The one rose card: the stars, the verdict and the sentence, beside the `kesz` scene.
    private var pLead: some View {
        PCSceneCard(hue: PEleje.hue, scene: "kesz", object: "pc-obj-edzes", fallback: "dumbbell.fill", height: 206) {
            VStack(alignment: .leading, spacing: 12) {
                // 28: the largest row that fits beside the figure on the smallest iPhone without widening the page.
                if let stars = facts.result.stars { PZarasStars(stars: stars, pass: pass, size: 28) }
                VStack(alignment: .leading, spacing: 6) {
                    Text(facts.result.verdict)
                        .font(PCFont.display(32, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        .fixedSize(horizontal: false, vertical: true)
                    if let subtitle = facts.subtitle {
                        Text(subtitle).font(PCFont.body).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(facts.eyebrow).font(PCFont.footnote).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .modifier(PZarasArrival(pass: pass, from: CeremonyClock.verdict, length: 0.45))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel([facts.result.stars.map(starsSpoken), facts.result.verdict, facts.subtitle, facts.eyebrow]
                .compactMap { $0 }.joined(separator: ", "))
            .accessibilityAddTraits(.isHeader)
            .accessibilityFocused($recapFocused)
        }
    }

    /// Everything under the records, in the owner's order: the numbers, the exercises, the muscles; then what the
    /// server adds (the last time, the load, the heart), and the note.
    private var pBody: some View {
        let numbers = PZarasFacts.numbers(totals: facts.totals,
                                          sentenceSaysSets: facts.subtitle != nil && session.progress.total > 0, block: block)
        return VStack(alignment: .leading, spacing: PC.groupGap) {
            PZarasSection("Az edzés számokban", icon: "chart.bar.fill") { PZarasCells(cells: numbers, pass: pass) }
            if !block.exercises.isEmpty {
                PZarasSection("Gyakorlatok", icon: "dumbbell.fill", line: [block.title, movementSpan(block)].compactMap { $0 }.joined(separator: " · ")) {
                    PZarasExercises(exercises: block.exercises)
                }
            }
            pMuscles
            if let c = block.comparison {
                PZarasSection("A legutóbbihoz képest", icon: "clock.fill",
                              line: "\((block.title ?? "Edzés")), \(pShortDate(c.date))") {
                    PZarasCells(cells: PZarasFacts.comparison(c), columns: 3)
                }
            }
            pLoads
            if let heart = block.heart {
                PZarasSection("Pulzus", icon: "heart.fill") {
                    PZarasHeart(heart: heart, start: block.startAt, end: block.endAt).padding(.vertical, PC.tilePadding)
                }
            } else if day != nil, block.id != localID {
                PZarasSection("Pulzus", icon: "heart.fill") {
                    Text(MovementCopy.heartMissing(block.device)).font(PCFont.body).foregroundStyle(PC.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 16)
                }
            }
            if !review, let notes { pNote(notes.saved) }
            if facts.result.stars != nil {
                Text("A csillagok a tervezett szettekből, ismétlésekből és súlyból számolnak.")
                    .font(PCFont.footnote).foregroundStyle(PC.ink2)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity).padding(.horizontal, 18)
            }
        }
    }

    private func pShortDate(_ ymd: String) -> String {
        EdzesFulBuild.dateLine(ymd).split(separator: ",").first.map(String.init) ?? ymd
    }

    /// The day answer, once it holds this workout. The read starts together with the finish, so an earlier answer (or a
    /// cached one) can hold only the morning's run, and that must not stand here as what this workout did.
    private var pDay: DayMovement? { block.id == localID ? nil : day }

    /// The day's muscles once the day answer is there (sport counts too), this workout's until then.
    @ViewBuilder private var pMuscles: some View {
        if let day = pDay, Self.showsSummary(day), !day.muscles.isEmpty {
            PZarasSection("Amit ma megdolgoztattál", icon: "figure.stand") {
                PZarasMuscles(heat: day.muscles.map { NKBodyHeat(muscle: $0.muscle, level: $0.level) },
                              rows: NapiMozgasSummaryCard.lines(day.muscles).prefix(5).map {
                                  .init(name: $0.name, value: $0.sets == 0 ? "sport" : "\($0.sets) szett", level: $0.level)
                              })
            }
        } else if !facts.muscleRows.isEmpty {
            PZarasSection("Amit ma megdolgoztattál", icon: "figure.stand") {
                PZarasMuscles(heat: facts.heat, rows: facts.muscleRows.map {
                    .init(name: $0.name.capitalizedFirst, value: "\($0.sets) szett", level: $0.level)
                })
            }
        }
    }

    /// How hard the workout was and what the whole day loaded: one kind of row, one card.
    @ViewBuilder private var pLoads: some View {
        let shown = pDay.flatMap { Self.showsSummary($0) ? $0 : nil }
        let rows: [PZarasBarRow] = {
            var out: [PZarasBarRow] = []
            if let e = block.effort {
                out.append(.init(name: "Mennyire volt kemény", value: "\(e.score) / 10", level: Double(e.score) / 10,
                                 line: PZarasFacts.effortLine(e)))
            }
            if let d = shown {
                if NapiMozgasPage.showsLoadBar(d), let ratio = d.muscular.ratio, let level = d.muscular.level {
                    out.append(.init(name: "Mai izomterhelés", value: MovementCopy.loadWord(ratio: ratio), level: level))
                } else if d.muscular.volumeKg > 0 {
                    out.append(.init(name: "Ma megmozgatva", value: NapiMozgasPage.weight(d.muscular.volumeKg), level: nil))
                }
                if let c = d.cardio {
                    out.append(.init(name: "Mai szívterhelés", value: MovementCopy.cardioWord(trimp: c.trimp), level: c.level))
                }
            }
            return out
        }()
        if !rows.isEmpty { PZarasSection("Terhelés", icon: "bolt.fill") { PZarasBars(rows: rows) } }
    }

    private func pNote(_ saved: String) -> some View {
        PZarasSection("Hogy ment?", icon: "star.fill") {
            Button(action: onNote) {
                HStack(spacing: 14) {
                    PCSymbol("book.fill", size: 26).frame(width: 36)
                    Text(saved.isEmpty ? "Írd ide, ha van mit." : saved)
                        .font(PCFont.body).foregroundStyle(saved.isEmpty ? PC.ink2 : PC.ink)
                        .lineLimit(3).multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    PCSymbol("chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(PC.ink3)
                        .accessibilityHidden(true)
                }
                .padding(.vertical, 16).frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(PCPress())
            .accessibilityLabel("Hogy ment?, " + (saved.isEmpty ? "Írd ide, ha van mit." : saved))
            .frameProbe("cer.note")
        }
    }
}
