import SwiftUI
import BoopCore
import BoopDesign

/// Sport → Hét (`mezo-r36n9.204`, spec §5.3, spike `SportHet` + `SportBeosztas`): the week's totals and its two lanes
/// (filled = done, outlined = planned, today in the sport's blue), the six-week load, then the weekly rhythm — the
/// recurring slots, the one-off events and the eleven kinds he can enter. The week comes from `SportStore`, the rest
/// from its `schedule`; every sheet is presented by the room (page level).
struct SportHet: View {
    let week: SportOverview
    let schedule: SportScheduleStore
    let open: (SportHetSheet) -> Void
    let restore: () -> Void

    var body: some View {
        hero
        SportGlassCard("Terhelés · 6 hét", trailing: "megterhelés × perc") { loadCard }
        VStack(alignment: .leading, spacing: 4) {
            Text("A heti rend").font(.title3.weight(.bold)).foregroundStyle(VK.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Itt állítod, mikor sportolsz. A kondi napjait az Évadban, a sportot itt — a kettő együtt adja a hetet.")
                .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4).padding(.top, 10)
        .accessibilityElement(children: .combine)
        SportGlassCard("Rendszeres alkalmak", trailing: schedule.slots.map { "\($0.count)" }) { slotsCard }
        SportGlassCard("Egyszeri események", trailing: schedule.events.map { "\($0.count)" }) { eventsCard }
        SportGlassCard("Milyen sportot írhatsz be") {
            let used = Set((schedule.slots ?? []).map(\.sportKind))
            NKFlowRow {
                ForEach(SportKind.chips, id: \.self) { k in
                    SportChipView(text: k == .other ? "Egyéb" : k.name, on: used.contains(k))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Beírható sportok: " + SportKind.chips.map { $0 == .other ? "egyéb" : $0.name.lowercased() }.joined(separator: ", "))
        }
    }

    // MARK: - Hero

    private var hero: some View {
        VKTintCard(hue: sportBlue, padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 22) { figures }
                    VStack(alignment: .leading, spacing: 10) { figures }
                }
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(sportLanes(week)) { d in
                        VStack(spacing: 5) {
                            lane(d.gymShare, color: sportGymColor, done: d.gymDone)
                            lane(d.sportShare, color: sportBlue, done: d.sportDone)
                            Text(d.name).font(.caption.weight(d.today ? .bold : .regular))
                                .foregroundStyle(d.today ? sportBlueLight : VK.ink2)
                                .lineLimit(1).minimumScaleFactor(0.5)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(d.label)
                    }
                }
                .frame(minHeight: 130)
                NKFlowRow(spacing: 16) {
                    legend(Circle().fill(sportGymColor), "kondi")
                    legend(Circle().fill(sportBlue), "sport")
                    legend(RoundedRectangle(cornerRadius: 2).stroke(VK.ink2, lineWidth: 1), "tervben")
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Jelmagyarázat: kitöltött sáv kész, körvonalas tervben; felül kondi, alul sport.")
            }
        }
    }

    @ViewBuilder private var figures: some View {
        ForEach(Array(sportWeekFigures(week).enumerated()), id: \.offset) { _, f in SportBigNumber(f) }
    }

    private func lane(_ share: Double, color: Color, done: Bool) -> some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 6).fill(VK.track).frame(height: 52)
            if share > 0 {
                RoundedRectangle(cornerRadius: 6).fill(done ? color : color.opacity(0.18))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(color, lineWidth: done ? 0 : 1.2))
                    .frame(height: max(8, CGFloat(share) * 52))
            }
        }
    }

    private func legend<S: View>(_ swatch: S, _ text: String) -> some View {
        HStack(spacing: 6) {
            swatch.frame(width: 9, height: 8)
            Text(text).font(.footnote).foregroundStyle(VK.ink2)
        }
    }

    // MARK: - Terhelés · 6 hét

    @ViewBuilder private var loadCard: some View {
        if let load = schedule.weeksLoad, !load.weeks.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(sportLoadBars(load)) { w in
                        VStack(spacing: 4) {
                            VStack(spacing: 2) {
                                if w.sport > 0 { RoundedRectangle(cornerRadius: 4).fill(sportBlue).frame(height: max(3, CGFloat(w.sportShare) * 110)) }
                                if w.gym > 0 { RoundedRectangle(cornerRadius: 4).fill(sportGymColor).frame(height: max(3, CGFloat(w.gymShare) * 110)) }
                            }
                            .frame(height: 114, alignment: .bottom)
                            Text(w.label).font(.caption2.weight(w.current ? .bold : .regular))
                                .foregroundStyle(w.current ? VK.ink : VK.ink3).lineLimit(1).minimumScaleFactor(0.5)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(sportLoadSummary(load))
                if let note = sportLoadUnknownNote(load) {
                    Text(note).font(.footnote).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                }
            }
        } else if schedule.weeksLoad != nil {
            SportQuiet("Még nincs terhelési adat — az első rögzített alkalom után itt lesz.")
        } else if schedule.problem != nil || schedule.offline {
            SportQuiet(schedule.offline ? "Nincs net — a terhelést később mutatom." : "A terhelést most nem érem el.")
        } else {
            SportSkeleton(height: 130)
        }
    }

    // MARK: - Rendszeres alkalmak

    @ViewBuilder private var slotsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let slots = schedule.slots {
                if slots.isEmpty {
                    SportQuiet("Még nincs rendszeres alkalmad. Vedd fel, mikor sportolsz, és mellé teszem a kondit.")
                        .padding(.vertical, 6)
                }
                ForEach(Array(slots.enumerated()), id: \.element.listID) { k, sl in
                    if k > 0 { Rectangle().fill(VK.hairline).frame(height: 1) }
                    Button { open(.slot(sl)) } label: {
                        row(title: sportSlotTitle(sl), line: sportSlotLine(sl))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(sportSlotTitle(sl)), \(sportSlotLine(sl))")
                    .accessibilityHint("Megnyitja a szerkesztést")
                }
            } else if schedule.problem != nil {
                SportQuiet(schedule.problem == .offline ? "Nincs net, és még nincs elmentett heti rended." : "A heti rendedet most nem érem el.")
                    .padding(.vertical, 6)
            } else {
                SportSkeleton().padding(.vertical, 6)
            }
            if let gone = schedule.removed {
                HStack(alignment: .firstTextBaseline) {
                    Text("Kitöröltem: \(sportSlotTitle(gone))").font(.footnote).foregroundStyle(VK.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Button(action: restore) { Text("Visszavonás").font(.subheadline.weight(.semibold)).foregroundStyle(sportBlueLight) }
                        .buttonStyle(.plain)
                        .frame(minHeight: 44)
                }
                .padding(.top, 4)
            }
            VKButton("Új rendszeres alkalom", primary: false) { open(.newSlot) }
                .padding(.top, 8)
                .disabled(schedule.slots == nil)
        }
    }

    // MARK: - Egyszeri események

    @ViewBuilder private var eventsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let events = schedule.events {
                if events.isEmpty {
                    SportQuiet("Nincs előtted egyszeri esemény. Ide jön például egy torna vagy egy hétvégi túra.")
                }
                ForEach(events) { e in
                    Button { open(.event(e)) } label: { eventRow(e) }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(sportEventDateLabel(e.date)) \(sportEventTitle(e)), \(sportEventLine(e))")
                        .accessibilityHint("Megnyitja, itt törölheted")
                }
            } else if schedule.problem != nil {
                SportQuiet("Az eseményeidet most nem érem el.")
            } else {
                SportSkeleton()
            }
            VKButton("Új esemény", primary: false) { open(.newEvent) }
        }
    }

    private func eventRow(_ e: SportEvent) -> some View {
        let tile = sportEventTile(e.date)
        return HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Text(vkSentence(tile.month)).font(.caption.weight(.semibold)).foregroundStyle(sportBlueLight)
                Text(tile.day).font(.system(.title2, design: .rounded).weight(.semibold)).monospacedDigit()
                    .foregroundStyle(VK.ink).lineLimit(1).minimumScaleFactor(0.6)
            }
            .frame(width: 54, height: 58).background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white.opacity(0.08)))
            VStack(alignment: .leading, spacing: 2) {
                Text(sportEventTitle(e)).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                Text(sportEventLine(e)).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                Text(sportEventEffect).font(.footnote).foregroundStyle(sportBlueLight).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(VK.ink3).padding(.top, 4)
        }
        .contentShape(Rectangle())
    }

    // MARK: - Bits

    private func row(title: String, line: String) -> some View {
        HStack(spacing: 12) {
            VKGlyphDisc(icon: "sportscourt.fill", hue: sportBlue, size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
                Text(line).font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(VK.ink3)
        }
        .padding(.vertical, 10).frame(minHeight: 44).contentShape(Rectangle())
    }
}

/// The Hét tab's sheets, presented by the room.
enum SportHetSheet: Identifiable {
    case slot(SportSlot), newSlot, event(SportEvent), newEvent
    var id: String {
        switch self {
        case .slot(let s): "slot-\(s.listID)"
        case .newSlot: "slot-new"
        case .event(let e): "event-\(e.id)"
        case .newEvent: "event-new"
        }
    }
}

extension SportSlot {
    /// A stable list identity (a slot read from the server always has its id).
    var listID: String { id ?? "\(dayOfWeek)-\(time)-\(sport)" }
}
