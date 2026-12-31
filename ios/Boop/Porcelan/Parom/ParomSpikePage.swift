#if DEBUG
import SwiftUI
import BoopDesign

// ATLAS · Párom — THROWAWAY look spike (mezo-r36n9.607.1): the Párom page, its states, its sheets and door pages.

private enum PSAnswer { case worked, missed }

private enum PSSheet: String, Identifiable {
    case info, settings, when
    var id: String { rawValue }
}

/// **The Párom page** (spec §3b): today's idea leads, the cycle is one card, everything else is behind a door.
struct ParomSpikePage: View {
    let state: PSState
    let open: String?
    let onBack: () -> Void
    let go: (PSRoute) -> Void
    @State private var sheet: PSSheet?
    @State private var answer: PSAnswer?
    @State private var another = false
    @State private var askingDelete = false
    @Environment(\.dynamicTypeSize) private var typeSize

    private var tip: PSTip {
        if state == .rendszertelen || state == .nincs || state == .nemtudom { return PSTips.noCycle }
        return another ? PSTips.another : PSTips.today
    }

    var body: some View {
        PCPage(tab: .ma, lean: nil) {
            PSHead(title: "Párom", onBack: onBack) {
                PCRoundButton("info", label: "Hogyan becsülök?", size: 40) { sheet = .info }
                PCRoundButton("gearshape", label: "Beállítások", size: 40) { sheet = .settings }
            }
        } content: {
            switch state {
            case .betolt: loading
            case .hiba:
                PCAtlasNote(title: "Most nem érem el \(PSFix.name) adatait", text: "Próbáld újra egy kicsit később.",
                            door: "Újra", onOpen: {})
            default:
                if state == .offline { offlineLine }
                PSIdeaCard(tip: tip, answer: $answer) { another.toggle(); answer = nil }
                if state != .rendszertelen { PSCycleCard(state: state) { sheet = .when } }
                doors
            }
        }
        .sheet(item: $sheet) { s in
            Group {
                switch s {
                case .info: PSInfoSheet { sheet = nil }
                case .settings: PSSettingsSheet(askingDelete: $askingDelete) { sheet = nil }
                case .when: PSWhenSheet { sheet = nil }
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)   // above it the sheet's long words break mid-word
            .pcSheetStyle(s == .when ? [.medium] : [.medium, .large])
        }
        .onAppear {
            switch open {
            case "info": sheet = .info
            case "settings": sheet = .settings
            case "delete": sheet = .settings; askingDelete = true
            case "when": sheet = .when
            case "answered": answer = .worked
            default: break
            }
        }
    }

    private var offlineLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "wifi.slash").accessibilityHidden(true)
            Text("Nincs internet. Amit most jelölsz, később küldöm el.").fixedSize(horizontal: false, vertical: true)
        }
        .font(PCFont.footnote).foregroundStyle(PC.ink3)
    }

    private var loading: some View {
        VStack(alignment: .leading, spacing: PC.groupGap) {
            PCWell(padding: 18, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 12) {
                    PCBone(width: 110, height: 14); PCBone(height: 22); PCBone(width: 220, height: 22)
                    PCBone(width: 150, height: 44, radius: 22)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            PCWell(padding: 18, radius: PC.tileRadius) {
                HStack(spacing: 16) {
                    PCBone(width: 104, height: 104, radius: 52)
                    VStack(alignment: .leading, spacing: 10) { PCBone(width: 150, height: 16); PCBone(height: 14); PCBone(width: 120, height: 14) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Betöltés")
    }

    /// What is behind a door: names only (owner, 2026-12-22: „elég a cím").
    private var doors: some View {
        PCTray {
            Button { go(.worked(empty: false)) } label: {
                PCShelfRow(symbol: "star.fill", hue: .recovery, title: "Ami eddig bejött", opens: true)
            }
            .buttonStyle(PCPress())
            PCRule()
            Button { go(.known) } label: {
                PCShelfRow(symbol: "brain", hue: .recovery, title: "Amit Atlas tud \(PSFix.name)ról", opens: true)
            }
            .buttonStyle(PCPress())
            if state != .rendszertelen && state != .nincs {
                PCRule()
                Button { go(.startDays) } label: {
                    PCShelfRow(symbol: "clock.arrow.circlepath", hue: .recovery, title: "Korábbi kezdőnapok", opens: true)
                }
                .buttonStyle(PCPress())
            }
        }
    }
}

// MARK: - The lead: today's idea

/// The page's one coloured card: one sentence he can do today, and the two answers it learns from.
private struct PSIdeaCard: View {
    let tip: PSTip
    @Binding var answer: PSAnswer?
    let onAnother: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        PCTile(padding: PCCalm.padding, tint: .recovery, lead: true) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    PCSymbol(tip.kind.symbol, size: 18).accessibilityHidden(true)
                    Text("Mai ötlet").font(PCCalm.state).foregroundStyle(PCHue.recovery.text)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Mai ötlet, \(tip.kind.name.lowercased())")
                .accessibilityAddTraits(.isHeader)
                Text(tip.text).font(PCFont.display(22, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility3)   // above it a long word would break
                if let answer { stamp(answer) } else { answers }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var answers: some View {
        let big = typeSize.isAccessibilitySize
        let row = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return row {
            PCPrimaryButton("Bejött", symbol: "checkmark", compact: true) { answer = .worked }
            PCSecondaryButton("Nem jött be") { answer = .missed }
            if !big { Spacer(minLength: 0) }
            PCRoundButton("arrow.triangle.2.circlepath", label: "Másik ötlet", action: onAnother)
        }
        .padding(.top, 2)
    }

    /// A given answer sinks into a well, with its way back (`kanon.md` §10, answer stamp).
    private func stamp(_ a: PSAnswer) -> some View {
        PCWell(padding: 12) {
            HStack(spacing: 10) {
                Image(systemName: a == .worked ? "checkmark" : "xmark").font(.system(size: 12, weight: .bold))
                    .foregroundStyle(PC.onAction).frame(width: 26, height: 26)
                    .background(Circle().fill(a == .worked ? PC.action : PC.ink3))
                    .accessibilityHidden(true)
                Text(a == .worked ? "Bejött. Ilyenkor máskor is ajánlom." : "Nem jött be. Ilyet ritkábban ajánlok.")
                    .font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                PCRoundButton("arrow.uturn.backward", label: "Visszavonom", size: 36) { answer = nil }
            }
        }
    }
}

// MARK: - The cycle

/// The cycle as one card: the stage in words in the head, the ring with today on it, the next period as a range, and
/// the one thing he can enter.
private struct PSCycleCard: View {
    let state: PSState
    let onStart: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var known: Bool { state == .full || state == .keves || state == .offline }
    private var status: String {
        switch state {
        case .nincs: "Még nem tudom, hol tart"
        case .nemtudom: "Most nem tudom, hol tart"
        default: "Valószínűleg \(PSStage.before.words.prefix(1).lowercased() + PSStage.before.words.dropFirst())"
        }
    }
    private var sentence: String {
        switch state {
        case .nincs: "Írd be, mikor jött meg neki legutóbb, és megbecsülöm, hol tart."
        case .nemtudom: "Ha megjött neki, írd be, és újra megbecsülöm."
        case .keves: "A következő menstruáció várhatóan \(PSFix.nextRangeWide) között."
        default: "A következő menstruáció várhatóan \(PSFix.nextRange) között."
        }
    }

    var body: some View {
        let big = typeSize.isAccessibilitySize
        let row = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14)) : AnyLayout(HStackLayout(spacing: 18))
        PCTile(padding: PCCalm.padding) {
            VStack(alignment: .leading, spacing: 16) {
                PCCardHead(fallback: "calendar", hue: .recovery, name: "\(PSFix.name) ciklusa", status: status,
                           quiet: !known, end: .none)
                    .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                row {
                    if state != .nincs {
                        PSCycleRing(current: known ? .before : nil, today: known ? 19.5 / 28 : nil,
                                    spread: state == .keves ? 3.0 / 28 : 2.0 / 28)
                            .frame(width: 112, height: 112)
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        Text(sentence).font(PCCalm.says).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                        if state == .keves {
                            PCWaitLine([PCWaitCount(have: 1, need: 2, unit: "kezdőnap")],
                                       sentence: "A második után \(PSFix.name) saját ciklushosszával számolok.", hue: .recovery)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                PCQuietButton(title: "Ma jött meg neki", symbol: "plus", action: onStart)
                    .accessibilityHint("Megnyitja a kezdőnap beírását, korábbi napot is választhatsz")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// The cycle as a ring: four stages from 12 o'clock, the one she is probably in lit, the rest quiet; outside it a short
/// arc for „about here today" (an estimate, so a stretch and not a point). No day number anywhere.
struct PSCycleRing: View {
    let current: PSStage?
    let today: Double?
    var spread: Double = 2.0 / 28

    private var bands: [PCWovenBand] {
        PSStage.allCases.map { s in
            PCWovenBand(from: s.span.lowerBound, to: s.span.upperBound,
                        color: current == s ? PCHue.recovery.strong : PCHue.recovery.strong.mix(with: PC.ground, by: 0.80))
        }
    }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let line = max(10, side * 0.16)
            ZStack {
                PCWovenRing(bands: bands, shown: 1, line: line)
                if let today {
                    // on the band itself, along its middle: a stretch, not a point
                    Circle().trim(from: max(0, today - spread), to: min(1, today + spread))
                        .stroke(Color.white, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(line / 2)
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                }
            }
            .frame(width: side, height: side)
        }
    }
}

// MARK: - Sheets

/// „Hogyan becsülök?" — what the estimate is, and what it is not good for (spec principle 5).
private struct PSInfoSheet: View {
    let onClose: () -> Void
    var body: some View {
        PCSheetPage("Hogyan becsülök?", onClose: onClose) {
            PCWell(padding: 0, radius: PC.tileRadius) {
                VStack(alignment: .leading, spacing: 0) {
                    line("calendar", "A beírt kezdőnapokból számolok: a legutóbbi hat ciklus szokásos hosszából.")
                    PCRule()
                    line("scope", "Mindig sávot mondok, nem napot. Ha a sáv elmúlt, és nincs új kezdőnap, azt mondom: most nem tudom.")
                    PCRule()
                    line("heart.fill", "Az ötletek nem \(PSFix.name) hangulatáról szólnak. Azt tanulom meg, ami nála bejött.")
                    PCRule()
                    line("thermometer", "Ez becslés. Nem orvosi tanács, és fogamzásgátlásra nem alkalmas.")
                }
            }
        }
    }
    private func line(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            PCGlyphSeat(symbol, hue: .recovery, size: 34)
            Text(text).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 7)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
    }
}

/// The settings behind the gear: the notification, the regular-cycle switch, turning off, deleting everything.
private struct PSSettingsSheet: View {
    @Binding var askingDelete: Bool
    let onClose: () -> Void
    @State private var notify = true
    @State private var regular = true
    @State private var shown = true

    var body: some View {
        PCSheetPage("Beállítások", onClose: onClose) {
            PCTray {
                PCSwitchRow("Értesítés, ha új szakasz kezdődik",
                            line: "Szakaszonként legfeljebb egy. A zárolt képernyőn csak ennyi áll: „Van egy ötletem mára.”",
                            isOn: $notify)
                PCRule()
                PCSwitchRow("Rendszeres a ciklusa",
                            line: "Ha nem, szakasz és becslés nélkül adok ötleteket.", isOn: $regular)
                PCRule()
                PCSwitchRow("Kártya a Ma oldalon",
                            line: "Kikapcsolva a kártya és az értesítés eltűnik, az adatok megmaradnak.",
                            isOn: $shown)
            }
            HStack {
                Spacer()
                PCSecondaryButton("Mindent törlök", destructive: true) { askingDelete = true }
                Spacer()
            }
            .padding(.top, 6)
        }
        .confirmationDialog("Mindent törölsz?", isPresented: $askingDelete, titleVisibility: .visible) {
            PCSystemButton("Mindent törlök", role: .destructive) { onClose() }
            PCSystemButton("Mégse", role: .cancel) {}
        } message: {
            Text("Végleg törlöm a kezdőnapokat, a visszajelzéseidet és a beütemezett értesítéseket. Ezt nem lehet visszahozni. Amit Atlas \(PSFix.name)ról tud, az megmarad.")
        }
    }
}

/// „Mikor jött meg?" — today by default, an earlier day can be picked; nothing is saved before the tick.
private struct PSWhenSheet: View {
    let onClose: () -> Void
    @State private var pick = 0
    @State private var day = Date()
    @State private var calendar = false

    var body: some View {
        PCSheetPage("Mikor jött meg?", onClose: onClose) {
            HStack(spacing: 8) {
                PCChip("Ma", selected: pick == 0) { pick = 0; calendar = false }
                PCChip("Tegnap", selected: pick == 1) { pick = 1; calendar = false }
                PCRoundButton("calendar", label: "Másik nap", size: 40) { pick = 2; calendar.toggle() }
                Spacer(minLength: 0)
            }
            if calendar {
                PCWell(padding: 8) {
                    DatePicker("Kezdőnap", selection: $day.haptic(), in: ...Date(), displayedComponents: .date)
                        .datePickerStyle(.graphical).tint(PC.action).labelsHidden()
                }
            }
        } foot: {
            PCSheetFoot("Beírom", action: onClose)
        }
    }
}

// MARK: - Door pages

/// „Ami eddig bejött": the ideas he marked, by stage. Read only, so the cards are pressed in.
struct PSWorkedPage: View {
    let empty: Bool
    let onBack: () -> Void
    private let groups: [(PSStage, [PSTip])] = [
        (.menstruation, [PSTips.all[1]]),
        (.after, [PSTips.all[2]]),
        (.before, [PSTips.all[6], PSTips.all[8]]),
    ]
    var body: some View {
        PCPage(tab: .ma, lean: nil) { PSHead(title: "Ami eddig bejött", onBack: onBack) } content: {
            if empty {
                PCWell(padding: 18, radius: PC.tileRadius) {
                    HStack(alignment: .top, spacing: 12) {
                        PCGlyphSeat("star.fill", hue: .recovery, size: 40).opacity(0.6)
                        Text("Ha egy ötletre azt mondod, bejött, itt gyűjtöm össze, szakaszonként.")
                            .font(PCCalm.says).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            } else {
                ForEach(groups, id: \.0) { stage, tips in
                    PCCalmCard(stage.words, icon: "calendar", hue: .recovery, pressed: true) {
                        ForEach(Array(tips.enumerated()), id: \.offset) { i, tip in
                            if i > 0 { PCRule(inset: 16) }
                            HStack(alignment: .top, spacing: 12) {
                                PCGlyphSeat(tip.kind.symbol, hue: .recovery, size: 34)
                                Text(tip.text).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 7)
                            }
                            .padding(.horizontal, 16).padding(.vertical, 8)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(tip.kind.name): \(tip.text)")
                        }
                    }
                }
            }
        }
    }
}

/// „Korábbi kezdőnapok": dates only; a row opens the day to fix or delete it, the „+" adds one.
struct PSStartDaysPage: View {
    let onBack: () -> Void
    @State private var editing: String?
    private let days = ["2026. december 12.", "2026. november 14.", "2026. október 17.", "2026. szeptember 18."]
    var body: some View {
        PCPage(tab: .ma, lean: nil) {
            PSHead(title: "Korábbi kezdőnapok", onBack: onBack) {
                PCRoundButton("plus", label: "Kezdőnap beírása", size: 40) { editing = "" }
            }
        } content: {
            PCTray {
                ForEach(Array(days.enumerated()), id: \.offset) { i, day in
                    if i > 0 { PCRule() }
                    Button { editing = day } label: { PCShelfRow(title: day, opens: true) }
                        .buttonStyle(PCPress())
                        .accessibilityHint("Megnyitja a nap módosítását vagy törlését")
                }
            }
        }
        .sheet(item: Binding(get: { editing.map(PSDay.init) }, set: { editing = $0?.id })) { d in
            PSDaySheet(day: d.id) { editing = nil }.dynamicTypeSize(...DynamicTypeSize.accessibility3).pcSheetStyle([.large])
        }
    }
}

private struct PSDay: Identifiable { let id: String }

private struct PSDaySheet: View {
    let day: String
    let onClose: () -> Void
    @State private var date = Date()
    var body: some View {
        PCSheetPage(day.isEmpty ? "Új kezdőnap" : day, onClose: onClose) {
            PCWell(padding: 8) {
                DatePicker("Kezdőnap", selection: $date.haptic(), in: ...Date(), displayedComponents: .date)
                    .datePickerStyle(.graphical).tint(PC.action).labelsHidden()
            }
            if !day.isEmpty {
                HStack { Spacer(); PCSecondaryButton("Törlöm ezt a napot", destructive: true, action: onClose); Spacer() }
            }
        } foot: {
            PCSheetFoot("Mentem", action: onClose)
        }
    }
}

/// „Amit Atlas tud Panniról": in the build this door opens the existing person page of „Mit tud rólam Atlas" (same edit
/// and forget). The spike only stands in for it.
struct PSKnownPage: View {
    let onBack: () -> Void
    private let facts = ["Szereti a thai levest.", "Kedden későn ér haza.", "Nem szereti a váratlan vendéget."]
    var body: some View {
        PCPage(tab: .ma, lean: nil) { PSHead(title: "Amit Atlas tud \(PSFix.name)ról", onBack: onBack) } content: {
            PCTray {
                ForEach(Array(facts.enumerated()), id: \.offset) { i, fact in
                    if i > 0 { PCRule() }
                    Button {} label: { PCShelfRow(title: fact, opens: true) }.buttonStyle(PCPress())
                        .accessibilityHint("Megnyitja, itt módosíthatod vagy elfelejtetheted")
                }
            }
        }
    }
}

/// Not a product screen: the sample tips, so the owner can judge the tone.
struct PSTipsGallery: View {
    let onBack: () -> Void
    var body: some View {
        PCPage(tab: .ma, lean: nil) { PSHead(title: "Mintatippek", onBack: onBack) } content: {
            ForEach(PSTips.all) { tip in
                PCTile(padding: PCCalm.padding) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            PCSymbol(tip.kind.symbol, size: 18).accessibilityHidden(true)
                            Text([tip.stage?.words ?? "Rendszeres ciklus nélkül", tip.kind.name, tip.learned ? "tanult" : nil]
                                .compactMap { $0 }.joined(separator: " · "))
                                .font(PCCalm.state).foregroundStyle(PCHue.recovery.text).fixedSize(horizontal: false, vertical: true)
                        }
                        Text(tip.text).font(PCCalm.says).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}
#endif
