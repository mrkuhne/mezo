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

    var body: some View {
        let d = SzMaDigest(cards)
        let e = (d.lead ?? d.experiment)?.expert ?? .boop
        MaPaintedCard(art: e.art, glow: e.hue, ground: { Color.clear }) {
            Button(action: onOpenPage) {
                HStack(spacing: 10) {
                    Text("SZAKÉRTŐK").rzLabel(RZ.copperText, tracking: 2)
                    if e != .boop { RZTag(e.name, color: RZ.copperText) }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(RZ.copperText)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Color.vk(.white.opacity(0.05), light: .white.opacity(0.35))))
                        .overlay(Circle().strokeBorder(RZ.copper.opacity(0.35), lineWidth: 1))
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(RZPress(scale: 0.99))
            .accessibilityLabel("Szakértők" + (e == .boop ? "" : ", \(e.name)"))
            .accessibilityHint("Megnyitja Boop szakértőinek oldalát")
            if let lead = d.lead {
                let t = Self.copy(lead, allAnswered: d.allAnswered)
                Button(action: onOpenToday) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(t.label).rzLabel(RZ.ink3, tracking: 1.4)
                        // words someone said are set in the italic serif; a plain statement in the upright one
                        Text(t.text).font(t.text.hasPrefix("„") ? RZType.quote : RZType.title).foregroundStyle(RZ.ink)
                            .lineSpacing(3).fixedSize(horizontal: false, vertical: true).minimumScaleFactor(0.7)
                    }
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
                        Text("+\(d.more)").font(RZType.display(15, .semibold, relativeTo: .subheadline)).foregroundStyle(RZ.copperText)
                        Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(RZ.copperText)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(d.more) további ma")
                .accessibilityHint("Megnyitja a szakértők mai kártyáit")
            }
            if let errorLine { Text(errorLine).font(.footnote).foregroundStyle(RZ.ink2) }
        }
    }

    /// The scene's mini graphic: the running experiment's days, else the prediction record, else the council.
    @ViewBuilder private func graphic(_ d: SzMaDigest, expert: SzExpertKey) -> some View {
        if let c = d.experiment, let days = c.days, let n = c.dayIndex {
            VStack(alignment: .leading, spacing: 8) {
                SzDayDots(days: days, expert: c.expert, size: 13)
                HStack(spacing: 6) {
                    Text(c.title ?? "Kísérlet").lineLimit(1)
                    Spacer(minLength: 4)
                    Text("\(n)/\(c.totalDays ?? days.count)").monospacedDigit()
                }
                .font(.footnote.weight(.medium)).foregroundStyle(RZ.ink2)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(c.title ?? "Kísérlet") · \(n). nap a \(szBol(c.totalDays ?? days.count))")
        } else if let r = d.record {
            HStack(spacing: 12) {
                SzHitDots(recent: r, expert: expert, size: 13)
                Label("\(r.filter { $0 }.count)/\(r.count)", systemImage: "sparkles").monospacedDigit()
                    .font(.footnote.weight(.semibold)).foregroundStyle(RZ.ink2)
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
        case .tick: wide("Rögzítem", spoken: "Rögzítem a mérést", primary: true, action: onOpenToday)
        case .experimentResult where !c.answered: wide("Döntök", primary: true, action: onOpenToday)
        case .confirm where !c.answered: wide("Válaszolok", primary: true, action: onOpenToday)
        case .experimentOffer where !c.answered: wide("Megnézem", spoken: "Megnézem a próbát", primary: true, action: onOpenToday)
        case .waiting where !c.ready: if let onCheckin { wide("Kitöltöm", spoken: "Reggeli kérdés kitöltése", primary: true, action: onCheckin) }
        default: EmptyView()
        }
    }

    /// Rosé: Ma's one copper pill is Atlas's „Beszéljük meg", so the experts answer with pearl pills.
    private func wide(_ title: String, spoken: String? = nil, primary: Bool, action: @escaping () -> Void) -> some View {
        RZPillButton(title, style: primary ? .secondary : .quiet, action: action)
            .accessibilityLabel(spoken ?? title)
    }

    /// The small label and the one sentence of the „Most jön” row, per card kind.
    static func copy(_ c: SzCardData, allAnswered: Bool) -> (label: String, text: String) {
        let e = c.expert
        let yours = e.yours.prefix(1).uppercased() + e.yours.dropFirst()
        switch c.kind {
        case .tick where c.answered:
            return ("Kísérlet", c.ask?.label ?? "Még egy mérés hiányzik")
        case .tick:
            return ("Kísérlet", c.body ?? c.title ?? "Megcsináltad tegnap este?")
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
