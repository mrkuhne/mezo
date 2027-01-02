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
        PCPage(tab: .ma, lean: nil, shelfAfter: 14) {   // the sky is behind the header, as on Ma
            PSHead(title: "Párom", onBack: onBack) {
                PCRoundButton("info", label: "Hogyan becsülök?", size: 40) { sheet = .info }
                PCRoundButton("gearshape", label: "Beállítások", size: 40) { sheet = .settings }
            }
        } content: {
            switch state {
            case .betolt: loading
            case .hiba:
                Color.clear.frame(height: 96).pcLandscape(.rose)   // the page keeps its sky when it cannot be read
                PCAtlasNote(title: "Most nem érem el \(PSFix.name) adatait", text: "Próbáld újra egy kicsit később.",
                            door: "Újra", onOpen: {})
            default:
                let unknown = state == .nincs || state == .nemtudom
                PSHero(state: state)
                // nothing to estimate from: the one thing to do stands right under the words that ask for it
                if unknown { PCPrimaryButton("Beírom a napot", symbol: "plus") { sheet = .when } }
                if state == .offline { offlineLine }
                PSIdeaCard(tip: tip, answer: $answer, quiet: unknown) { another.toggle(); answer = nil }
                if state == .full || state == .keves || state == .offline { PSCycleBoard(state: state) { sheet = .when } }
                PSBoardTiles(state: state, go: go)
            }
        }
        .sheet(item: $sheet) { s in
            Group {
                switch s {
                case .info: PSInfoSheet { sheet = nil }
                case .settings: PSSettingsSheet(noCycle: state == .rendszertelen, askingDelete: $askingDelete) { sheet = nil }
                case .when: PSWhenSheet(preset: state != .nincs && state != .nemtudom) { sheet = nil }
                }
            }
            .environment(\.pcSkin, .parom)
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)   // above it the sheet's long words break mid-word
            .pcSheetStyle(s == .when && !typeSize.isAccessibilitySize ? [.medium] : [.medium, .large])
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
            VStack(alignment: .leading, spacing: 12) {
                PCBone(width: 120, height: 16); PCBone(width: 230, height: 28); PCBone(width: 180, height: 28); PCBone(width: 200, height: 14)
            }
            .padding(.leading, PC.tilePadding).padding(.top, 14).padding(.bottom, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .pcLandscape(.rose)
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
}

// MARK: - The lead: today's idea

/// The page's one coloured card: one sentence he can do today, and the two answers it learns from.
private struct PSIdeaCard: View {
    let tip: PSTip
    @Binding var answer: PSAnswer?
    /// Another action leads the page (a start day is needed): the answers step back.
    var quiet = false
    let onAnother: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        PCTile(padding: PCCalm.padding, tint: .blush, lead: true) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    PCSymbol(tip.kind.symbol, size: 30).accessibilityHidden(true)
                    Text("Mai ötlet").font(PCCalm.state).foregroundStyle(PCHue.blush.text)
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
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)   // the label never outgrows the idea
        }
    }

    private var answers: some View {
        let big = typeSize.isAccessibilitySize
        let row = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return row {
            if quiet { PCSecondaryButton("Bejött") { answer = .worked } }
            else { PCPrimaryButton("Bejött", symbol: "checkmark", compact: true) { answer = .worked } }
            PCSecondaryButton("Nem jött be") { answer = .missed }
            if !big { Spacer(minLength: 0) }
            PCRoundButton("arrow.triangle.2.circlepath", label: "Másik ötlet", action: onAnother)
        }
        .padding(.top, 2)
    }

    /// A given answer sinks into a well, with its way back (`kanon.md` §10, answer stamp).
    private func stamp(_ a: PSAnswer) -> some View {
        let big = typeSize.isAccessibilitySize
        let row = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return PCWell(padding: 12) {
            row {
                HStack(spacing: 10) {
                    Image(systemName: a == .worked ? "checkmark" : "xmark").font(.system(size: 12, weight: .bold))
                        .foregroundStyle(PC.onAction).frame(width: 26, height: 26)
                        .background(Circle().fill(a == .worked ? PC.action : PC.ink3))
                        .accessibilityHidden(true)
                    Text(a == .worked ? "Bejött. Ilyenkor máskor is ajánlom." : "Nem jött be. Ilyet ritkábban ajánlok.")
                        .font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
                if !big { Spacer(minLength: 4) }
                PCRoundButton("arrow.uturn.backward", label: "Visszavonom", size: 36) { answer = nil }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - The cycle

/// **The hero**, as on Ma: the drawn evening in pink behind the header, the couple on the hill, and where she is now.
private struct PSHero: View {
    let state: PSState
    @Environment(\.dynamicTypeSize) private var typeSize

    private var headline: String {
        switch state {
        case .nincs: "Még nem tudom, hol tart \(PSFix.name)"
        case .nemtudom: "Most nem tudom, hol tart \(PSFix.name)"
        case .rendszertelen: "Naponta egy ötlet \(PSFix.name)nak"
        default: PSStage.before.words.replacingOccurrences(of: "A ", with: "A\u{00A0}")   // the article never stands alone in a line
        }
    }
    private var second: String {
        switch state {
        case .nincs: "Írd be, mikor jött meg neki legutóbb, és megbecsülöm."
        case .nemtudom: "Ha megjött neki, írd be, és újra megbecsülöm."
        case .rendszertelen: "Nem rendszeres a ciklusa, ezért nem becsülök."
        default: "Becslés, néhány nap eltérés lehet."
        }
    }

    var body: some View {
        let big = typeSize.isAccessibilitySize
        let narrow = UIScreen.main.bounds.width < 390   // the smallest phones: a smaller couple, so the words keep their room
        HStack(alignment: .bottom, spacing: narrow ? 0 : 8) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    PCSymbol("heart.circle.fill", size: 26).accessibilityHidden(true)
                    Text(state == .rendszertelen ? PSFix.name : "\(PSFix.name) ciklusa").font(PCCalm.state).foregroundStyle(PCHue.blush.text)
                }
                Text(headline).font(PCFont.display(28, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(second).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, narrow ? 8 : PC.tilePadding).padding(.trailing, big ? PC.tilePadding : 0)
            .padding(.bottom, 18)
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
            if !big {
                Image("pc-fig-udvozles-p", bundle: .main).resizable().scaledToFit()
                    .frame(width: narrow ? 122 : 150, height: narrow ? 150 : 176, alignment: .bottom)
                    // the two melt into the hill instead of ending on a line
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0.8), .init(color: .clear, location: 1)],
                                         startPoint: .top, endPoint: .bottom))
                    .accessibilityHidden(true)
            }
        }
        .padding(.top, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pcLandscape(.rose)
    }
}

/// **The cycle's board**: the ring says where she is in the round, the three weeks say when the next period is due,
/// and the one thing he can enter sits under them.
private struct PSCycleBoard: View {
    let state: PSState
    let onStart: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var known: Bool { state == .full || state == .keves || state == .offline }
    private var days: ClosedRange<Int> { state == .keves ? PSFix.nextWide : PSFix.next }

    var body: some View {
        let big = typeSize.isAccessibilitySize
        let row = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14)) : AnyLayout(HStackLayout(spacing: 18))
        PCTile(padding: PCCalm.padding) {
            VStack(alignment: .leading, spacing: 18) {
                do {
                    row {
                        PSCycleRing(current: .before, today: 19.5 / 28)
                            .frame(width: big ? 176 : 124, height: big ? 176 : 124)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("A következő menstruáció várhatóan").font(PCFont.body).foregroundStyle(PC.ink2)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(PSFix.range(days)).font(PCFont.display(26, .semibold, relativeTo: .title)).foregroundStyle(PCHue.blush.text)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                    }
                    PSThreeWeeks(days: days).accessibilityHidden(true)
                    if state == .keves {
                        PCWaitLine([PCWaitCount(have: 1, need: 3, unit: "kezdőnap")],
                                   sentence: "A harmadik után \(PSFix.name) saját ciklushosszával számolok.", hue: .blush)
                    }
                    PCQuietButton(title: "Ma jött meg neki", symbol: "plus", action: onStart)
                        .accessibilityHint("Megnyitja a kezdőnap beírását, korábbi napot is választhatsz")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Three weeks from this Monday: today is ringed, the days the next period is expected on are one pink band with the
/// drop at its start. A chart, so its numbers stop growing where the cells end.
private struct PSThreeWeeks: View {
    let days: ClosedRange<Int>
    private static let names = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]

    var body: some View {
        let cal = PSFix.calendar
        let lead = (cal.component(.weekday, from: PSFix.day(0)) + 5) % 7   // Monday = 0
        VStack(spacing: 6) {
            HStack(spacing: 0) {
                ForEach(Self.names, id: \.self) { n in
                    Text(n).font(.system(size: 11, weight: .semibold, design: .rounded)).foregroundStyle(PC.ink3).frame(maxWidth: .infinity)
                }
            }
            ForEach(0..<3, id: \.self) { week in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { col in cell(week * 7 + col - lead, col: col) }
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.large)
    }

    private func cell(_ offset: Int, col: Int) -> some View {
        let inBand = days.contains(offset)
        let first = inBand && (offset == days.lowerBound || col == 0), last = inBand && (offset == days.upperBound || col == 6)
        let number = PSFix.calendar.component(.day, from: PSFix.day(offset))
        return Text("\(number)").font(.system(size: 15, weight: offset == 0 || inBand ? .bold : .medium, design: .rounded))
            .foregroundStyle(offset < 0 ? PC.ink3 : PC.ink)
            .frame(maxWidth: .infinity).frame(height: 34)
            .background {
                if inBand {
                    UnevenRoundedRectangle(topLeadingRadius: first ? 17 : 0, bottomLeadingRadius: first ? 17 : 0,
                                           bottomTrailingRadius: last ? 17 : 0, topTrailingRadius: last ? 17 : 0, style: .continuous)
                        .fill(PCHue.blush.strong.opacity(0.42))
                }
                if offset == 0 { Circle().stroke(PC.ink, lineWidth: 1.6).frame(width: 32, height: 32) }
            }
            .overlay(alignment: .top) {
                // a new month says its name, so 31 → 1 is not a riddle
                if number == 1 { Text(PSFix.month(offset)).font(.system(size: 9, weight: .bold, design: .rounded)).foregroundStyle(PCHue.blush.text).offset(y: -5) }
            }
            .overlay(alignment: .topLeading) {
                if offset == days.lowerBound { PCSymbol("drop.circle.fill", size: 16).offset(x: -3, y: -8) }
            }
    }
}

/// **What he has taught it so far**, as three tiles with a small picture each; every tile opens its own page.
private struct PSBoardTiles: View {
    let state: PSState
    let go: (PSRoute) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var hasStarts: Bool { state != .rendszertelen && state != .nincs }

    var body: some View {
        let big = typeSize.isAccessibilitySize
        let row = big ? AnyLayout(VStackLayout(spacing: PC.groupGap)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        VStack(spacing: big ? PC.groupGap : 12) {
            row {
                tile("Ami bejött", value: "7 ötlet", spoken: "Ami eddig bejött, 7 ötlet") { go(.worked(empty: false)) } picture: {
                    ViewThatFits(in: .horizontal) { kinds(32); kinds(24); kinds(18) }
                }
                if hasStarts {
                    tile("Kezdőnapok", value: state == .keves ? "1 beírva" : "4 beírva",
                         spoken: "Korábbi kezdőnapok, \(state == .keves ? 1 : 4) beírva") { go(.startDays) } picture: {
                        ViewThatFits(in: .horizontal) { drops(26); drops(20); drops(15) }
                    }
                }
            }
            Button { go(.known) } label: {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        PCSymbol("brain", size: 30).accessibilityHidden(true)
                        Text("Amit Atlas tud \(PSFix.name)ról").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(PC.ink3)
                    }
                    ForEach(["Szereti a thai levest.", "Kedden későn ér haza."], id: \.self) { fact in
                        Text(fact).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(PCHue.blush.strong.opacity(0.14)))
                    }
                }
                .padding(PCCalm.padding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background { PCRaised(radius: PC.tileRadius) }
            }
            .buttonStyle(PCPress())
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Amit Atlas tud \(PSFix.name)ról, 3 dolog")
            .accessibilityAddTraits(.isButton)
        }
        .padding(.horizontal, 2 - PC.margin)   // as wide as the cards above
    }

    /// The kinds of idea that worked, as their clay icons.
    private func kinds(_ size: CGFloat) -> some View {
        HStack(spacing: -4) {
            ForEach(["fork.knife.circle.fill", "heart.circle.fill", "cup.and.saucer", "bubble.left.circle.fill"], id: \.self) {
                PCSymbol($0, size: size)
            }
        }
        .fixedSize()
    }

    /// The start days as drops on a line; the ones not entered yet are faint.
    private func drops(_ size: CGFloat) -> some View {
        HStack(spacing: size * 0.22) {
            ForEach(0..<4, id: \.self) { i in
                PCSymbol("drop.circle.fill", size: size).opacity(state == .keves && i > 0 ? 0.22 : 1)
                if i < 3 { Capsule().fill(PCHue.blush.strong.opacity(0.4)).frame(width: size * 0.3, height: 3) }
            }
        }
        .fixedSize()
    }

    private func tile<Picture: View>(_ title: String, value: String, spoken: String, action: @escaping () -> Void,
                                     @ViewBuilder picture: () -> Picture) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 4) {
                    Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(PC.ink3)
                }
                // the picture never decides how wide the tile is
                Color.clear.frame(height: 38).overlay(alignment: .leading) { picture() }
                Text(value).font(PCFont.display(22, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { PCRaised(radius: PC.tileRadius) }
        }
        .buttonStyle(PCPress())
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(.isButton)
    }
}

/// The cycle as a ring, read without a legend: four separate stages from 12 o'clock, the drop marks where the period
/// starts, the stage she is probably in is lit, and a dot with the word „ma" stands where today is. No day number.
struct PSCycleRing: View {
    let current: PSStage?
    let today: Double?

    private var bands: [PCWovenBand] {
        PSStage.allCases.map { s in
            PCWovenBand(from: s.span.lowerBound, to: s.span.upperBound,
                        color: current == s ? PCHue.blush.strong : PCHue.blush.strong.mix(with: PC.ground, by: 0.80))
        }
    }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let line = max(10, side * 0.16)
            let mid = side / 2 - line / 2
            ZStack {
                Circle().fill(PCHue.blush.strong.opacity(0.22)).blur(radius: side * 0.16).padding(line * 0.4)
                PCWovenRing(bands: bands, shown: 1, line: line)
                // the four stages stand apart
                ForEach(PSStage.allCases, id: \.self) { s in
                    Capsule().fill(PC.ground).frame(width: 3, height: line - 2)
                        .offset(y: -mid).rotationEffect(.degrees(s.span.lowerBound * 360))
                }
                // where the period starts
                PCSymbol("drop.circle.fill", size: line * 0.95)
                    .offset(x: line * 0.62, y: -mid)
                if let today {
                    let a = Angle.degrees(today * 360 - 90)
                    Circle().fill(Color.white).frame(width: line * 0.62, height: line * 0.62)
                        .overlay(Circle().stroke(Color.black.opacity(0.35), lineWidth: 1))
                        .offset(x: cos(a.radians) * mid, y: sin(a.radians) * mid)
                    Text("ma").font(.system(size: side * 0.115, weight: .semibold)).foregroundStyle(PC.ink)   // a chart mark: it grows with the ring
                        .fixedSize()
                        .offset(x: cos(a.radians) * (mid - line - 8), y: sin(a.radians) * (mid - line - 8))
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
                    line("A beírt kezdőnapokból számolok: a legutóbbi hat ciklus szokásos hosszából.")
                    PCRule()
                    line("Mindig néhány napos időszakot mondok, nem egy napot. Ha az időszak elmúlt, és nincs új kezdőnap, azt mondom: most nem tudom.")
                    PCRule()
                    line("Nem találgatom \(PSFix.name) hangulatát. Azt tanulom meg, mi jött be nála.")
                    PCRule()
                    line("Ez becslés. Nem orvosi tanács, és fogamzásgátlásra nem alkalmas.")
                }
            }
        }
    }
    private func line(_ text: String) -> some View {
        Text(text).font(PCCalm.says).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16).padding(.vertical, 14)
    }
}

/// The settings behind the gear: the notification, the regular-cycle switch, turning off, deleting everything.
private struct PSSettingsSheet: View {
    /// No regular cycle: its switch is off, and there is no stage to notify about.
    let noCycle: Bool
    @Binding var askingDelete: Bool
    let onClose: () -> Void
    @State private var notify = true
    @State private var regular = true
    @State private var shown = true

    var body: some View {
        PCSheetPage("Beállítások", onClose: onClose) {
            PCTray {
                if regular {
                    PCSwitchRow("Értesítés, ha új szakasz kezdődik",
                                line: "Szakaszonként legfeljebb egy. A zárolt képernyőn csak ennyi áll: „Van egy ötletem mára.”",
                                isOn: $notify)
                    PCRule()
                }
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
        .onAppear { if noCycle { regular = false } }
        .alert("Mindent törölsz?", isPresented: $askingDelete) {
            Button("Mindent törlök", role: .destructive) { onClose() }
            Button("Mégse", role: .cancel) {}
        } message: {
            Text("Végleg törlöm a kezdőnapokat, a visszajelzéseidet és a tervezett értesítéseket. Ezt nem lehet visszahozni. Amit Atlas \(PSFix.name)ról tud, az megmarad.")
        }
    }
}

/// „Mikor jött meg?" — today by default, an earlier day can be picked; nothing is saved before the tick.
private struct PSWhenSheet: View {
    /// „Ma jött meg neki" opens it with today picked; „Beírom, mikor jött meg" with nothing picked.
    let preset: Bool
    let onClose: () -> Void
    @State private var pick: Int? = nil
    @State private var day = Date()
    @State private var calendar = false

    var body: some View {
        PCSheetPage("Mikor jött meg?", onClose: onClose) {
            PSDayChips(pick: $pick)
                .onChange(of: pick) { _, new in calendar = new == 2 }
            if calendar {
                PCWell(padding: 8) {
                    DatePicker("Kezdőnap", selection: $day.haptic(), in: ...Date(), displayedComponents: .date)
                        .datePickerStyle(.graphical).tint(PC.action).labelsHidden()
                }
            }
        } foot: {
            PCSheetFoot("Beírom", disabled: pick == nil, action: onClose)
        }
        .onAppear { if preset { pick = 0 } }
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
                        PCGlyphSeat("star.circle.fill", hue: .blush, size: 40).opacity(0.6)
                        Text("Ha egy ötletre azt mondod, bejött, itt gyűjtöm össze, szakaszonként.")
                            .font(PCCalm.says).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            } else {
                ForEach(groups, id: \.0) { stage, tips in
                    PCCalmCard(stage.words, icon: "calendar.circle.fill", hue: .blush, pressed: true) {
                        ForEach(Array(tips.enumerated()), id: \.offset) { i, tip in
                            if i > 0 { PCRule(inset: 16) }
                            HStack(alignment: .top, spacing: 12) {
                                PCGlyphSeat(tip.kind.symbol, hue: .blush, size: 34)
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
    private let days = PSFix.starts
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
                            Text([tip.stage?.words ?? "Rendszeres ciklus nélkül", tip.kind.name, tip.learned ? "\(PSFix.name)nál bevált" : nil]
                                .compactMap { $0 }.joined(separator: " · "))
                                .font(PCCalm.state).foregroundStyle(PCHue.blush.text).fixedSize(horizontal: false, vertical: true)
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
/// The three ways to name a start day: side by side, under each other when the text is large.
struct PSDayChips: View {
    @Binding var pick: Int?
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let row = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        HStack(spacing: 0) {
            row {
                PCChip("Ma", selected: pick == 0) { pick = 0 }
                PCChip("Tegnap", selected: pick == 1) { pick = 1 }
                PCChip("Másik nap", selected: pick == 2) { pick = 2 }
            }
            Spacer(minLength: 0)
        }
    }
}
#endif
