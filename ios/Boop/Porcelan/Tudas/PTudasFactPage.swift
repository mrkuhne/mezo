import SwiftUI
import BoopCore
import BoopDesign

/// **A group's facts, one page each** (row 6, `mezo-r36n9.421.35`): `TudasDeck` in Porcelán. Paged sideways, the
/// same order and the same start fact; a forget steps to a neighbour first, the deck closes when the group empties.
struct PTudasDeck: View {
    @Environment(TudasStore.self) private var store: TudasStore?
    let target: TudasDeckTarget
    let onClose: () -> Void
    let onForget: (TudasForgotten) -> Void
    /// Called with whether he had told Atlas not to use it: that stays so.
    let onReopened: (Bool) -> Void
    @State private var page: String?

    private var group: TudasGroup? { store?.page?.group(target.groupID) }

    var body: some View {
        ZStack(alignment: .top) {
            PCGround(lean: .pale).ignoresSafeArea()
            if let group, !group.facts.isEmpty {
                let hue = PTudasLook.groupHue(store?.page, group.id)
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 0) {
                        ForEach(Array(group.facts.enumerated()), id: \.element.id) { i, f in
                            PTudasFactPage(fact: f, groupName: f.personName ?? group.name, symbol: PTudasLook.groupSymbol(group), hue: hue,
                                           index: i, count: group.facts.count, onForget: { forget(f) },
                                           onForgetEarlier: { forgetEarlier(f, $0) }, onReopen: { await reopen(f) })
                                .containerRelativeFrame(.horizontal)
                                .id(f.id)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $page.hapticPage())
                .scrollIndicators(.hidden)
                .safeAreaInset(edge: .top, spacing: 0) { topBar(group).hidden().accessibilityHidden(true) }
                topBar(group)
            }
        }
        .onAppear { page = target.startFactID ?? group?.facts.first?.id }
        .onChange(of: group?.facts.isEmpty ?? true) { _, empty in if empty { onClose() } }
    }

    private func topBar(_ group: TudasGroup) -> some View {
        let index = group.facts.firstIndex { $0.id == page } ?? 0
        return HStack {
            PCRoundButton("chevron.down", label: "Bezárom", size: 40, weight: .regular, action: onClose)
            Spacer()
            Group {
                switch TudasShelves.deckIndicator(count: group.facts.count, index: index) {
                case .dots(let count, let i): PCDots(count: count, index: i)
                case .text(let s):
                    Text(s).font(.system(.subheadline, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(PC.ink2)
                }
            }
            .padding(.horizontal, 12).frame(minHeight: 36)
            .background { PCPressed(radius: 18) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(index + 1). a \(group.facts.count)-ből")
        }
        .padding(.horizontal, PC.margin - 4).frame(height: 52)
    }

    private func forget(_ f: TudasFact) {
        guard let store, store.canWrite else { return }
        // Step to a neighbour first, so the deck does not jump to the start.
        if let facts = group?.facts, let i = facts.firstIndex(where: { $0.id == f.id }), facts.count > 1 {
            page = facts[i + 1 < facts.count ? i + 1 : i - 1].id
        }
        store.forget(factID: f.id, personID: f.personID)
        onForget(.fact(f.id))
    }

    /// „Megint igaz”: once the server has it, the fact leaves this group for its own, so the deck steps to a neighbour.
    private func reopen(_ f: TudasFact) async -> String? {
        guard let store else { return TudasStore.offlineLine }
        let facts = group?.facts ?? []
        if let error = await store.reopen(factID: f.id, personID: f.personID) { return error }
        if let i = facts.firstIndex(where: { $0.id == f.id }), facts.count > 1 {
            page = facts[i + 1 < facts.count ? i + 1 : i - 1].id
        }
        onReopened(f.muted)
        return nil
    }

    private func forgetEarlier(_ f: TudasFact, _ e: TudasEarlier) {
        guard let store, store.canWrite else { return }
        store.forgetWording(factID: f.id, text: e.text)
        onForget(.wording(factID: f.id, text: e.text))
    }
}

/// One fact: its group as a coloured overline, the fact big, the group's clay icon beside it; where and when it came
/// from (read, so pressed in); how sure Atlas is with „Igaz, megerősítem"; where it was used; „Honnan tudom"; and the
/// three round actions. A person's fact has no certainty, use or evidence, and no pause, as before.
struct PTudasFactPage: View {
    @Environment(TudasStore.self) private var store: TudasStore?
    @Environment(\.dynamicTypeSize) private var typeSize
    let fact: TudasFact
    let groupName: String
    let symbol: String
    let hue: PCHue
    let index: Int
    let count: Int
    let onForget: () -> Void
    let onForgetEarlier: (TudasEarlier) -> Void
    /// Returns a Hungarian error line, or nil when the fact is current again.
    let onReopen: () async -> String?
    @State private var editing = false
    @State private var busy = false
    @State private var note: String?

    private var isPerson: Bool { fact.personID != nil }
    private var canWrite: Bool { store?.canWrite ?? false }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PC.gap + 4) {
                head
                origin
                if let line = fact.endedLine { endedNote(line) }
                else if fact.muted { mutedLine }
                if !isPerson, !fact.ended { certainty }
                if !fact.earlier.isEmpty { earlier }
                if !isPerson, !fact.ended, store?.page?.hasUsage == true { usage }
                if !isPerson { PTudasEvidence(factID: fact.id, hue: hue) }
                if let note {
                    Text(note).font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.worseText)
                }
                actions.padding(.top, 4)
            }
            .padding(.horizontal, PC.margin).padding(.top, 8).padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .pcWidePage()
        .sheet(isPresented: $editing) { PTudasEditSheet(fact: fact).pcSheetStyle() }
        #if DEBUG
        .task { if index == 0, UserDefaults.standard.string(forKey: "pTudasSheet") == "edit" { editing = true } }
        #endif
    }

    // MARK: Head

    private var head: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text(groupName.uppercased()).font(PCFont.label).tracking(1.2).foregroundStyle(isPerson ? PC.ink3 : hue.text)
                    .accessibilityHidden(true)
                PAHetedText(fact.text).font(PCFont.display(27, .semibold, relativeTo: .title)).foregroundStyle(fact.muted ? PC.ink2 : PC.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("\(groupName), \(index + 1). a \(count)-ből: \(fact.text)")
                    .accessibilityAddTraits(.isHeader)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !typeSize.isAccessibilitySize {
                PCGlyphSeat(symbol, hue: hue, size: 76, centered: true).opacity(fact.muted ? 0.5 : 1)
            }
        }
        .padding(.top, 6)
    }

    /// Where and when it came from: read only, so pressed in.
    private var origin: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { sourceChip; dateChip }
            VStack(alignment: .leading, spacing: 8) { sourceChip; dateChip }
        }
        .accessibilityElement(children: .combine)
    }

    private var sourceChip: some View { chip(PTudasLook.symbol(art: fact.sourceArt), fact.sourceWord) }

    @ViewBuilder private var dateChip: some View {
        if let d = TudasShelves.shortDate(fact.createdAt) { chip("calendar", d) }
    }

    private func chip(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 6) {
            PCSymbol(symbol, size: 16).foregroundStyle(PC.ink2).accessibilityHidden(true)
            Text(text).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(PC.ink)
        }
        .padding(.horizontal, 12).frame(minHeight: 36)
        .background { PCPressed(radius: 18) }
    }

    private var mutedLine: some View {
        PCWell {
            HStack(spacing: 10) {
                PCSymbol("pause.fill", size: 16).foregroundStyle(PC.ink2).accessibilityHidden(true)
                Text("Most nem használom. Megvan, de egyik üzenetemben sem veszem elő.")
                    .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: History (Atlas 3.3)

    /// A fact whose validity is over: a read-only well in place of the certainty tile.
    private func endedNote(_ line: String) -> some View {
        PCWell {
            HStack(alignment: .top, spacing: 10) {
                PCSymbol("clock.arrow.circlepath", size: 16).foregroundStyle(PC.ink2).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(TudasShelves.endedName).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    Text("\(line). Megőrzöm, de nem használom úgy, mintha most is igaz volna.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                    if let now = fact.replacedByText {
                        Text("Most ezt tudom: \(now)").font(PCFont.body).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true).padding(.top, 6)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// The earlier versions: the dated caption and the old wording under it, rows split by hairlines; a row's bin
    /// forgets that wording alone (mezo-r36n9.485.32), the fact stays.
    private var earlier: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Korábban").font(PCFont.tile).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
            PCWell {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(fact.earlier.enumerated()), id: \.element.id) { i, e in
                        if i > 0 { PCRule(inset: 0) }
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(e.whenText).font(PCFont.label).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                                Text(e.text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(e.spoken)
                            forgetEarlierButton(e)
                        }
                    }
                }
            }
        }
    }

    private func forgetEarlierButton(_ e: TudasEarlier) -> some View {
        Button { onForgetEarlier(e) } label: {
            PCSymbol("trash").font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundStyle(PC.worseText)
                .frame(width: 36, height: 36)
                .background { PCRaised(radius: 18) }
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(PCPress())
        .disabled(!canWrite).opacity(canWrite ? 1 : 0.5)
        .accessibilityLabel("Felejtsd el ezt a korábbi mondatot: \(e.text)")
    }

    // MARK: Certainty

    private var certainty: some View {
        let c = fact.certainty
        let mine = fact.ownerConfirmed
        return PCTile {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    HStack(spacing: 4) {
                        ForEach(0..<3, id: \.self) { i in
                            Capsule().fill(i < c.bars ? PC.action : PC.well).frame(width: 22, height: 10)
                        }
                    }
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(PTudasLook.capitalized(c.word)).font(PCFont.tile).foregroundStyle(PC.ink)
                        Text(PTudasLook.confirmations(fact)).font(PCFont.footnote).foregroundStyle(PC.ink2)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Bizonyosság: \(c.word). \(fact.confirmations) megerősítés.")
                if mine {
                    PCWell(padding: 0) {
                        HStack(spacing: 10) {
                            PCSymbol("checkmark", size: 15).font(.subheadline.weight(.heavy)).foregroundStyle(PC.onAction)
                                .frame(width: 30, height: 30).background(Circle().fill(PC.better)).accessibilityHidden(true)
                            Text("Megerősítetted").font(PCFont.tile).foregroundStyle(PC.ink)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12).frame(minHeight: 52)
                    }
                    .accessibilityElement(children: .combine)
                } else {
                    PCPrimaryButton("Igaz, megerősítem", symbol: "checkmark") { confirm() }
                        .disabled(busy || !canWrite)
                        .opacity(canWrite ? 1 : 0.5)
                }
            }
        }
    }

    private func confirm() {
        busy = true; note = nil
        Task {
            if await store?.confirm(factID: fact.id) == false { note = "Nem sikerült megerősíteni, próbáld újra." }
            busy = false
        }
    }

    // MARK: Use

    private var usage: some View {
        let use = fact.use
        let total = use?.total ?? 0
        return PCTile {
            VStack(alignment: .leading, spacing: 12) {
                // the word joiner keeps „14-szer" whole on the smallest iPhone
                Text(PTudasLook.useTitle(total).replacingOccurrences(of: "-", with: "-\u{2060}"))
                    .font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                if let use, total > 0 {
                    ForEach(use.rows) { u in useRow(u, total: total) }
                    if !use.recent.isEmpty { recent(use.recent) }
                    if let last = TudasShelves.relativeDay(use.lastUsedAt, now: Date()) {
                        Text("utoljára: \(last)").font(PCFont.label).foregroundStyle(PC.ink3)
                    }
                } else {
                    Text(fact.muted ? "Most nem használom, mert szüneteltetted."
                                    : "Megvan, de még egyik üzenetemhez sem kellett. Ha már nem igaz, nyugodtan felejtsd el.")
                        .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func useRow(_ u: TudasUseRow, total: Int) -> some View {
        HStack(spacing: 10) {
            PCGlyphSeat(PTudasLook.symbol(art: u.art), hue: .neutral, size: 32)
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(u.label).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    Spacer()
                    Text("\(u.count)").font(.system(.subheadline, design: .rounded).weight(.bold)).monospacedDigit().foregroundStyle(PC.ink)
                }
                PCBar(fraction: Double(u.count) / Double(max(total, 1)), hue: hue)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(u.label): \(u.count)-\(PTudasLook.timesEnding(u.count))")
    }

    private func recent(_ lines: [TudasRecentLine]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Legutóbb ehhez kellett").font(PCFont.bodyStrong).foregroundStyle(PC.ink).padding(.top, 4)
                .accessibilityAddTraits(.isHeader)
            PCWell {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(lines.enumerated()), id: \.element.id) { i, r in
                        if i > 0 { PCRule(inset: 0) }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(r.dateText) · \(r.label)").font(PCFont.label).foregroundStyle(PC.ink3)
                            if let q = r.question {
                                Text("„\(q)”").font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    // MARK: Actions

    private var actions: some View {
        // at the accessibility sizes three columns break the words in the middle, so the answers go under each other
        let under = typeSize.isAccessibilitySize
        let row = under ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return row {
            if !(isPerson && fact.ended) {   // a let-go fact about a person comes back or goes, it is not rewritten
                action("pencil", "Javítom", "Javítom") { editing = true }
            }
            if !isPerson, !fact.ended {
                if fact.muted {
                    action("play.fill", "Használd\nújra", "Használd újra") { setUse(true) }
                } else {
                    action("pause.fill", "Most ne\nhasználd", "Most ne használd") { setUse(false) }
                }
            }
            if fact.canReopen {
                action("checkmark", "Megint igaz", "Megint igaz") { reopen() }
            }
            action("trash", "Felejtsd el", "Felejtsd el", destructive: true, run: onForget)
        }
        .disabled(!canWrite || busy)
        .opacity(canWrite ? 1 : 0.5)
    }

    private func reopen() {
        busy = true; note = nil
        Task { note = await onReopen(); busy = false }
    }

    private func setUse(_ use: Bool) {
        busy = true; note = nil
        Task {
            if await store?.setUse(factID: fact.id, use) == false { note = "Nem sikerült, próbáld újra." }
            busy = false
        }
    }

    /// A round action with its word under it; the whole column is one button (the old three tiles' targets).
    private func action(_ symbol: String, _ title: String, _ a11y: String, destructive: Bool = false,
                        run: @escaping () -> Void) -> some View {
        let under = typeSize.isAccessibilitySize
        let column = under ? AnyLayout(HStackLayout(spacing: 14)) : AnyLayout(VStackLayout(spacing: 8))
        return Button(action: run) {
            column {
                PCSymbol(symbol).font(.system(size: 19, weight: .semibold, design: .rounded))
                    .foregroundStyle(destructive ? PC.worseText : PC.ink)
                    .frame(width: 52, height: 52)
                    .background { PCRaised(radius: 26) }
                Text(under ? a11y : title).font(PCFont.label).foregroundStyle(destructive ? PC.worseText : PC.ink2)
                    .multilineTextAlignment(under ? .leading : .center).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: under ? .leading : .center).padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y)
        .accessibilityAddTraits(.isButton)
    }
}
