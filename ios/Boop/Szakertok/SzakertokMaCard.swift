import SwiftUI
import BoopCore
import BoopDesign

/// What the compact card reads out of today's cards (mezo-r36n9.400): the one card that leads, the running experiment,
/// the latest prediction record and how many more cards wait in the sheet. Pure, so the order is testable.
struct SzMaDigest {
    let lead: SzCardData?
    let experiment: SzCardData?
    let record: [Bool]?
    let more: Int
    /// Every card that asks for an answer has one (the lead is then a piece of news, or nothing).
    let allAnswered: Bool

    /// The cards that ask him something, in the order they lead: the daily tick first (it is yesterday's evening),
    /// then a finished experiment's decision, an opinion to confirm, a new trial to start.
    static let actionable: [SzKind] = [.tick, .experimentResult, .confirm, .experimentOffer]
    /// What leads when nothing is open: news first, the quiet record card last.
    static let news: [SzKind] = [.predictionResult, .predictionNew, .waiting, .record]

    init(_ cards: [SzCardData]) {
        func isOpen(_ c: SzCardData) -> Bool { !c.answered || (c.kind == .tick && c.ask != nil) }
        let open = Self.actionable.lazy.compactMap { k in cards.first { $0.kind == k && isOpen($0) } }.first
        let news = Self.news.lazy.compactMap { k in cards.first { $0.kind == k } }.first
        lead = open ?? news
        experiment = cards.first { $0.kind == .tick }
        record = cards.lazy.compactMap(\.recent).first { !$0.isEmpty }
        let leadID = lead?.id
        more = cards.filter { $0.id != leadID && $0.kind != .record }.count
        let asks = cards.filter { Self.actionable.contains($0.kind) }
        allAnswered = !asks.isEmpty && !asks.contains(where: isOpen)
    }
}

/// Ma's Szakértők card (mezo-r36n9.400, owner 2026-12-11): a painted card (`MaPaintedCard`) in the leading expert's
/// sky with its glossy object in the corner, the day's one card as a big headline with its mini graphic (the experiment's 14 days, or the
/// prediction record, or the council) and its button. The arrow opens the experts' page; „+N további ma” opens all of
/// today's cards.
struct SzakertokMaCard: View {
    let cards: [SzCardData]
    let errorLine: String?
    let onOpenPage: () -> Void
    let onOpenToday: () -> Void
    let onTick: (Bool) -> Void
    var onCheckin: (() -> Void)? = nil
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The final composition at the accessibility text sizes: the chips stand under each other, the quote grows
    /// with the text and takes the card's full width — nothing is shortened.
    private var big: Bool { MaLayout.isFinal && typeSize.isAccessibilitySize }

    var body: some View {
        let d = SzMaDigest(cards)
        let e = (d.lead ?? d.experiment)?.expert ?? .boop
        if VKLook.current.grafit {
            // Graphite: no card — the same content open on the canvas, the expert's engraved motif beside the words
            VStack(alignment: .leading, spacing: 14) { content(d, e) }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(alignment: .topTrailing) {
                    if !big { GRArt(e.grArt, alignment: .topTrailing).frame(width: 128, height: 128).offset(x: 6, y: 52) }
                }
        } else if MaLayout.form(.szakertok) == .open {
            // the open canvas (mezo-r36n9.415): the same card's content in a deep ocean band that runs off both
            // edges and dissolves into the page — the second pool of the canvas, after Boop's
            MaBand(top: AT.rgb(0x2A7099), bottom: AT.rgb(0x143E56), trail: [AT.glacier, AT.seaGlass], seed: 2.3,
                   art: { MaPlate.szakertok(e) }) {
                VStack(alignment: .leading, spacing: 16) { content(d, e) }
                    .padding(.horizontal, 22).padding(.top, 36).padding(.bottom, 42)
            }
        } else {
            MaPaintedCard(art: e.art, glow: e.hue, ink: "mesh", surface: VKLook.current.rich ? .deepOcean : .deepPetrol,
                          plate: MaPlate.szakertok(e), veil: MaLayout.isFinal, ground: { sky(e) }) { content(d, e) }
        }
    }

    /// The card's content — the same in every form.
    @ViewBuilder private func content(_ d: SzMaDigest, _ e: SzExpertKey) -> some View {
            Button(action: onOpenPage) {
                // the final composition: shaded pills on the deep surface, the expert's tint lifted toward chalk
                let name = MaChip(text: "Szakértők", deep: MaLayout.isFinal)
                let expert = MaChip(text: e.name, tint: MaLayout.isFinal ? e.light.mix(with: .white, by: 0.45) : e.light, deep: MaLayout.isFinal)
                let arrow = Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(VK.ink2)
                Group {
                    if VKLook.current.grafit {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text("Atlas – Szakértők").font(.grTitle(23)).foregroundStyle(GR.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 6)
                            if e != .boop { Text(e.name).font(.subheadline).foregroundStyle(GR.ink2).lineLimit(1) }
                            GRRowChevron()
                        }
                    } else if big {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) { name; arrow; Spacer(minLength: 0) }
                            if e != .boop { expert }
                        }
                    } else {
                        HStack(spacing: 8) {
                            name
                            if e != .boop { expert }
                            arrow
                            Spacer(minLength: 0)
                        }
                    }
                }
                .atTouch(vertical: 8)   // a row of chips: its touch area is 44 pt
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Szakértők" + (e == .boop ? "" : ", \(e.name)"))
            .accessibilityHint("Megnyitja Atlas szakértőinek oldalát")
            if let lead = d.lead {
                let t = Self.copy(lead, allAnswered: d.allAnswered)
                Button(action: onOpenToday) {
                    VStack(alignment: .leading, spacing: 8) {
                        // the final composition: small type on a deep surface is chalk, not the muted ink
                        Text(t.label).font(.subheadline.weight(.semibold)).foregroundStyle(MaLayout.isFinal ? VK.ink : VK.ink2)
                        Text(t.text).font(big ? .vkDisplay(.title, size: 30) : .vkDisplay(fixed: 30)).foregroundStyle(VK.ink)
                            .fixedSize(horizontal: false, vertical: true).minimumScaleFactor(0.7)
                    }
                    .padding(.trailing, big ? 0 : 92)   // clear of the glossy object
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                .accessibilityHint("Megnyitja a szakértők mai kártyáit")
            }
            graphic(d, expert: e)
            if let lead = d.lead { actions(lead) }
            if d.more > 0 {
                Button(action: onOpenToday) {
                    HStack(spacing: 6) {
                        Text("+\(d.more) további ma").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(VK.ink3)
                        Spacer(minLength: 0)
                    }
                    .atTouch(vertical: 12)   // one line of type: its touch area is 44 pt
                }
                .buttonStyle(.plain)
                .accessibilityHint("Megnyitja a szakértők mai kártyáit")
            }
            if let errorLine { Text(errorLine).font(.footnote).foregroundStyle(VK.ink2) }
    }

    /// The expert's painted mesh sky with a glow under the glossy object.
    private func sky(_ e: SzExpertKey) -> some View {
        ZStack(alignment: .topTrailing) {
            MeshGradient(width: 3, height: 3, points: [
                [0, 0], [0.5, 0], [1, 0], [0, 0.5], [0.55, 0.45], [1, 0.5], [0, 1], [0.5, 1], [1, 1],
            ], colors: e.sky)
            Circle().fill(e.hue.opacity(0.35)).frame(width: 220).blur(radius: 60).offset(x: 60, y: -20)
        }
    }

    /// The scene's mini graphic: the running experiment's days, else the prediction record, else the council.
    @ViewBuilder private func graphic(_ d: SzMaDigest, expert: SzExpertKey) -> some View {
        if let c = d.experiment, let days = c.days, let n = c.dayIndex {
            VStack(alignment: .leading, spacing: 8) {
                SzDayDots(days: days, expert: c.expert, size: 13)
                Text("\(c.title ?? "Kísérlet") · \(n). nap a \(szBol(c.totalDays ?? days.count))")
                    .font(.footnote.weight(.medium)).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
            }
        } else if let r = d.record {
            HStack(spacing: 12) {
                SzHitDots(recent: r, expert: expert, size: 13)
                Text("Jóslatok: \(szRecordLine(r)) bejött").font(.footnote.weight(.medium)).foregroundStyle(VK.ink2)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Jóslatok: \(szRecordLabel(r))")
        } else {
            HStack(spacing: -8) {
                ForEach(SzExpertKey.council) { SzExpertOrb(expert: $0, size: 32).shadow(color: $0.hue.opacity(0.5), radius: 6) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Hét szakértő figyel rád")
        }
    }

    @ViewBuilder private func actions(_ c: SzCardData) -> some View {
        switch c.kind {
        case .tick where !c.answered:
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { wide("Igen", primary: true) { onTick(true) }; wide("Nem", primary: false) { onTick(false) } }
                VStack(spacing: 10) { wide("Igen", primary: true) { onTick(true) }; wide("Nem", primary: false) { onTick(false) } }
            }
        case .tick: wide("Rögzítem a mérést", primary: true, action: onOpenToday)
        case .experimentResult where !c.answered: wide("Döntök", primary: true, action: onOpenToday)
        case .confirm where !c.answered: wide("Válaszolok", primary: true, action: onOpenToday)
        case .experimentOffer where !c.answered: wide("Megnézem a próbát", primary: true, action: onOpenToday)
        case .waiting where !c.ready: if let onCheckin { wide("Reggeli kérdés kitöltése", primary: true, action: onCheckin) }
        default: EmptyView()
        }
    }

    @ViewBuilder private func wide(_ title: String, primary: Bool, action: @escaping () -> Void) -> some View {
        if VKLook.current.grafit {
            Button(action: action) { GRCapsuleLabel(title, kind: primary ? .go : .outline, wide: true) }
                .buttonStyle(GRPress())
                .accessibilityLabel(title)
        } else {
            wideClassic(title, primary: primary, action: action)
        }
    }

    private func wideClassic(_ title: String, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(primary ? VK.ground : VK.ink)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Capsule().fill(primary ? AnyShapeStyle(VK.fg) : AnyShapeStyle(VKLook.current.atlas ? VK.fg.opacity(0.12) : Color.black.opacity(0.25))))
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    /// The small label and the one sentence of the „Most jön” row, per card kind.
    static func copy(_ c: SzCardData, allAnswered: Bool) -> (label: String, text: String) {
        let e = c.expert
        let yours = e.yours.prefix(1).uppercased() + e.yours.dropFirst()
        switch c.kind {
        case .tick where c.answered:
            return ("Kísérlet · egy mérés hiányzik", c.ask?.label ?? "Még egy mérés hiányzik")
        case .tick:
            return ("Most jön · kísérlet", c.body ?? c.title ?? "Megcsináltad tegnap este?")
        case .experimentResult:
            return ("Kísérlet kész", c.answered ? "Rögzítve" : (c.title ?? c.body ?? "Megvan az eredmény"))
        case .confirm:
            return ("\(yours) szerint", c.answered ? "Rögzítve" : "„\(c.body ?? "")”")
        case .experimentOffer:
            return ("\(yours) javasolja", c.title ?? "Egy kéthetes próba")
        case .predictionNew:
            return (c.title ?? "\(yours) jósol", c.body.map { "„\($0)”" } ?? (c.value ?? ""))
        case .predictionResult:
            return (c.title ?? "\(yours) jóslata", [c.value, c.body].compactMap { $0 }.joined(separator: " · "))
        case .waiting:
            return (c.ready ? "Holnap reggel érkezik" : "Adatra vár",
                    c.ready ? (c.value ?? "Az első kísérlet és jóslat úton van") : (c.body ?? "Kell még pár nap adat"))
        case .record:
            return (allAnswered ? "Mára mindent megválaszoltál" : "Ma nincs új hír",
                    c.recent.map { "\(e.name) mérlege: \(szRecordLabel($0))" } ?? (c.title ?? "Hét szakértő figyel rád"))
        }
    }
}
