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

/// Ma's Szakértők card (mezo-r36n9.400), built like the Szokások card: the head and a two-half summary (the running
/// experiment's ring · the prediction record) open the experts' page; one „Most jön” row carries the day's most
/// important card with its button; „+N további ma” opens all of today's cards.
struct SzakertokMaCard: View {
    let cards: [SzCardData]
    let errorLine: String?
    let onOpenPage: () -> Void
    let onOpenToday: () -> Void
    let onTick: (Bool) -> Void
    var onCheckin: (() -> Void)? = nil

    var body: some View {
        let d = SzMaDigest(cards)
        let hue = (d.lead ?? d.experiment)?.expert ?? .boop
        VStack(alignment: .leading, spacing: 14) {
            Button(action: onOpenPage) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("Szakértők").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2)
                        Spacer()
                        Image(systemName: "chevron.right").font(.subheadline).foregroundStyle(VK.ink3)
                    }
                    summary(d)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Megnyitja Boop szakértőinek oldalát")

            if let lead = d.lead { leadRow(lead, allAnswered: d.allAnswered) }
            if d.more > 0 {
                Button(action: onOpenToday) {
                    HStack(spacing: 6) {
                        Text("+\(d.more) további ma").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(VK.ink3)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 4).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Megnyitja a szakértők mai kártyáit")
            }
            if let errorLine { Text(errorLine).font(.footnote).foregroundStyle(VK.ink2) }
        }
        .padding(16).background { VKGlass() }.vkTint(hue.hue, strength: 0.12)
    }

    // MARK: Summary

    @ViewBuilder private func summary(_ d: SzMaDigest) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                experimentHalf(d.experiment)
                if let r = d.record {
                    Rectangle().fill(VK.hairline).frame(width: 1, height: 60)
                    recordHalf(r, expert: d.lead?.expert ?? .boop)
                }
            }
            VStack(alignment: .leading, spacing: 12) {
                experimentHalf(d.experiment)
                if let r = d.record { recordHalf(r, expert: d.lead?.expert ?? .boop) }
            }
        }
    }

    @ViewBuilder private func experimentHalf(_ c: SzCardData?) -> some View {
        HStack(spacing: 10) {
            if let c, let n = c.dayIndex {
                let total = c.totalDays ?? 14
                let done = c.days?.filter { $0 == .done }.count ?? max(n - 1, 0)
                SzRing(total: total, done: min(done, total), hue: c.expert.light, size: 52, line: 6, label: "\(n)")
                VStack(alignment: .leading, spacing: 3) {
                    Text(c.title ?? "Kísérlet").font(.subheadline.weight(.bold)).foregroundStyle(VK.ink)
                        .lineLimit(2).minimumScaleFactor(0.8)
                    Text("Kísérlet · \(n). nap a \(szBol(total))").font(.caption).foregroundStyle(VK.ink2)
                }
            } else {
                HStack(spacing: -10) {
                    ForEach(SzExpertKey.council.prefix(4)) { SzExpertOrb(expert: $0, size: 28) }
                }
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Hét szakértő figyel").font(.subheadline.weight(.bold)).foregroundStyle(VK.ink)
                    Text("Most nincs futó kísérlet").font(.caption).foregroundStyle(VK.ink2)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func recordHalf(_ recent: [Bool], expert: SzExpertKey) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Jóslatok").font(.subheadline.weight(.bold)).foregroundStyle(VK.ink)
            SzHitDots(recent: recent, expert: expert, size: 11)
            Text(szRecordLine(recent) + " bejött").font(.caption).foregroundStyle(VK.ink2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Jóslatok: \(szRecordLabel(recent))")
    }

    // MARK: Most jön

    private func leadRow(_ c: SzCardData, allAnswered: Bool) -> some View {
        let t = Self.copy(c, allAnswered: allAnswered)
        return HStack(spacing: 12) {
            Button(action: onOpenToday) {
                HStack(spacing: 12) {
                    SzExpertOrb(expert: c.expert, size: 38).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(t.label).font(.caption.weight(.semibold)).foregroundStyle(c.expert.light)
                        Text(t.text).font(.headline).foregroundStyle(VK.ink)
                            .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Megnyitja a szakértők mai kártyáit")
            actions(c)
        }
        .padding(12).background(RoundedRectangle(cornerRadius: 18).fill(VK.track))
    }

    @ViewBuilder private func actions(_ c: SzCardData) -> some View {
        switch c.kind {
        case .tick where !c.answered:
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { tickPills }
                VStack(spacing: 8) { tickPills }
            }
        case .tick: pill("Rögzítem", hue: c.expert, action: onOpenToday)        // the missing measurement
        case .experimentResult where !c.answered: pill("Döntök", hue: c.expert, action: onOpenToday)
        case .confirm where !c.answered: pill("Válaszolok", hue: c.expert, action: onOpenToday)
        case .experimentOffer where !c.answered: pill("Megnézem", hue: c.expert, action: onOpenToday)
        case .waiting where !c.ready: if let onCheckin { pill("Kitöltöm", hue: c.expert, action: onCheckin) }
        default: EmptyView()
        }
    }

    @ViewBuilder private var tickPills: some View {
        pill("Igen", hue: SzMaDigest(cards).lead?.expert ?? .boop) { onTick(true) }
            .accessibilityHint("A tegnap estét késznek jelöli")
        Button { onTick(false) } label: {
            Text("Nem").font(.subheadline.weight(.bold)).foregroundStyle(VK.ink)
                .padding(.horizontal, 14).padding(.vertical, 10).background(Capsule().fill(Color.black.opacity(0.22)))
        }
        .buttonStyle(.plain)
        .accessibilityHint("A tegnap estét kihagyottnak jelöli")
    }

    private func pill(_ title: String, hue: SzExpertKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.bold)).foregroundStyle(VK.ground)
                .padding(.horizontal, 14).padding(.vertical, 10).background(Capsule().fill(hue.light))
        }
        .buttonStyle(.plain)
    }

    /// The small label and the one sentence of the „Most jön” row, per card kind.
    static func copy(_ c: SzCardData, allAnswered: Bool) -> (label: String, text: String) {
        let e = c.expert
        let yours = e.yours.prefix(1).uppercased() + e.yours.dropFirst()
        switch c.kind {
        case .tick where c.answered:
            return ("Kísérlet · \(e.name)", c.ask?.label ?? "Még egy mérés hiányzik")
        case .tick:
            return ("Most jön · \(e.name)", c.body ?? c.title ?? "Megcsináltad tegnap este?")
        case .experimentResult:
            return ("Kísérlet kész · \(e.name)", c.answered ? "Rögzítve" : (c.title ?? c.body ?? "Megvan az eredmény"))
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
