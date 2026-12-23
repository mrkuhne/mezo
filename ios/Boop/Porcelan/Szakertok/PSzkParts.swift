import SwiftUI
import BoopCore
import BoopDesign

// Row 4 of the Atlas · Porcelán rebuild (`mezo-r36n9.421.30`): the Szakértők page, its hero and its three pages. The prefix is
// `PSzk` (`PSz` belongs to Szokások). Same store, calls and routes as `SzakertokPage` / `SzakertokTodaySheet`.

/// **The Szakértők door**: every caller opens the page through here (Ma's card in both looks), so the switch picks the
/// screen in one place. In the new look the day's cards live in the page's hero; the old sheet stays the old look's.
enum SzakertokDoor {
    @MainActor @ViewBuilder
    static func page(store: SzakertokStore, zoom: String, onClose: @escaping () -> Void) -> some View {
        if PorcelanLook.on {
            PSzakertokPage(store: store, onClose: onClose).vkZoomPage(zoom).vkPage()
        } else {
            SzakertokPage(store: store, onClose: onClose).vkZoomPage(zoom).vkPage()
        }
    }
}

/// The area's colours, faces and words in Porcelán.
enum PSzk {
    /// An expert's own mark: the area it speaks for wears that area's hue (canon §2.4); the rest the action colour.
    /// The same table as Ma's Szakértők card (A2).
    static func hue(_ e: SzExpertKey) -> PCHue {
        switch e {
        case .edzo: .load
        case .szomnologus: .lavender
        case .taplalkozo: .food
        case .doki: .recovery
        case .pszichologus, .drill, .antropologus, .boop: .action
        }
    }

    /// An expert's face: the clay icon of the thing it watches (the old glossy object's meaning: dumbbell, sleep,
    /// plants, journal → mind, heart rate, target, facts). Atlas itself is its mark (`PSzkFace`).
    static func symbol(_ e: SzExpertKey) -> String {
        switch e {
        case .edzo: "dumbbell.fill"
        case .szomnologus: "moon.zzz.fill"
        case .taplalkozo: "leaf.fill"
        case .pszichologus: "brain.head.profile"
        case .doki: "waveform.path.ecg"
        case .drill: "target"
        case .antropologus: "book.pages.fill"
        case .boop: "sparkles"
        }
    }

    /// The expert's name as Atlas says it („Atlas" for its own voice, never the old name).
    static func name(_ e: SzExpertKey) -> String { e == .boop ? "Atlas" : e.name }
    /// „az Edződ" … „Atlas".
    static func yours(_ e: SzExpertKey) -> String { e == .boop ? "Atlas" : e.yours }

    /// A server line in Atlas's voice: the old „Boop · " prefix goes (the face already says who speaks; the rest starts
    /// with a capital), and any other „Boop" reads „Atlas". The server still sends the old name (`mezo-r36n9.421.36`).
    static func voice(_ text: String) -> String {
        var t = text
        for prefix in ["Boop · ", "Boop· ", "Atlas · "] where t.hasPrefix(prefix) { t = String(t.dropFirst(prefix.count)) }
        t = t.replacingOccurrences(of: "Boopot", with: "Atlast").replacingOccurrences(of: "Boop", with: "Atlas")
        return t.prefix(1).uppercased() + t.dropFirst()
    }

    /// „a 14-ből", „az 5-ből": the article before a number read aloud (egy, öt…, ezer… take „az").
    static func aBol(_ n: Int) -> String {
        let az = n == 1 || String(n).hasPrefix("5") || (1000...1999).contains(n)
        return (az ? "az " : "a ") + szBol(n)
    }

    /// „6. nap a 14-ből"; before the first day is counted, „14 napos próba" (never „0. nap").
    static func dayLine(_ n: Int?, of total: Int) -> String {
        guard let n, n >= 1 else { return "\(total) napos próba" }
        return "\(n). nap \(aBol(total))"
    }

    /// What each expert watches, for the „i" sheet: the server's own life areas (`CharacterCoreCatalog`).
    static func area(_ e: SzExpertKey) -> String {
        switch e {
        case .edzo: "Edzés és sport"
        case .szomnologus: "Alvás és regeneráció"
        case .taplalkozo: "Étkezés"
        case .pszichologus: "Hangulat és érzelmek"
        case .doki: "A tested és az egészséged"
        case .drill: "Motiváció és fegyelem"
        case .antropologus: "Élet és kapcsolatok"
        case .boop: "Atlas, aki velük gondolkodik"
        }
    }

    /// A finished experiment's two means in words: „7,4 vs 6,6" + „alvásminőség" → „Alvásminőség: 7,4 az igen-napokon,
    /// 6,6 a többin".
    static func compare(_ value: String?, metric: String?) -> String {
        guard let value, !value.isEmpty else { return "Kevés adat gyűlt össze, hogy mérni lehessen." }
        let parts = value.components(separatedBy: " vs ")
        let head = metric.map { $0.prefix(1).uppercased() + $0.dropFirst() + ": " } ?? ""
        guard parts.count == 2 else { return head + value }
        return "\(head)\(parts[0]) az igen-napokon, \(parts[1]) a többin"
    }
}

/// An expert's face: its clay icon on a seat in its hue; Atlas's own voice is the Atlas mark.
struct PSzkFace: View {
    let expert: SzExpertKey
    var size: CGFloat = 40
    var body: some View {
        if expert == .boop {
            PCAtlasMark(size: size * 0.86).frame(width: size, height: size)
        } else {
            PCGlyphSeat(PSzk.symbol(expert), hue: PSzk.hue(expert), size: size)
        }
    }
}

/// The seven experts' faces in a row, overlapping a little; VoiceOver reads their names once.
struct PSzkCouncil: View {
    var size: CGFloat = 34
    /// What VoiceOver reads for the row; nil hides it (a sentence beside it already says it).
    var label: String? = "A hét szakértő: " + SzExpertKey.council.map(\.name).joined(separator: ", ")
    var body: some View {
        HStack(spacing: size * 0.1) {
            ForEach(SzExpertKey.council) { e in
                PSzkFace(expert: e, size: size)
                    .background(Circle().fill(PC.tile).padding(-2))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label ?? "")
        .accessibilityHidden(label == nil)
    }
}

/// The face, the expert's name and Atlas's small line about it („A Szomnológusod javasolja") — the head of every
/// card of the area.
struct PSzkHead: View {
    let expert: SzExpertKey
    let line: String
    var trailing: String? = nil
    var body: some View {
        HStack(spacing: 12) {
            PSzkFace(expert: expert, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(line).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                if let trailing { Text(trailing).font(PCFont.footnote).foregroundStyle(PC.ink3) }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// A card's big value with its unit („6/14 nap", „< 6 óra alvás", „7,4 vs 6,6").
struct PSzkBig: View {
    let value: String
    var unit: String? = nil
    var hue: PCHue = .recovery
    var spoken: String? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(value).font(PCFont.number(40, .semibold, relativeTo: .largeTitle)).monospacedDigit()
                .foregroundStyle(hue.text).lineLimit(1).minimumScaleFactor(0.6).layoutPriority(1)
            if let unit {
                Text(unit).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken ?? [value, unit].compactMap { $0 }.joined(separator: " "))
    }
}

/// A quiet line with its clay icon in front (what it measures, when it turns out).
struct PSzkNote: View {
    let symbol: String
    let text: String
    var color: Color = PC.ink2
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            PCSymbol(symbol, weight: .regular).foregroundStyle(PC.ink3).accessibilityHidden(true)
            Text(text).font(PCFont.body).foregroundStyle(color).fixedSize(horizontal: false, vertical: true)
        }
        .font(PCFont.body)
        .accessibilityElement(children: .combine)
    }
}

/// The experiment's days as beads: done filled, missed a soft red, waiting a ring, past and unanswered dashed, the
/// rest quiet; two rows of seven at the accessibility sizes. Read as one sentence.
struct PSzkDayBeads: View {
    let days: [SzDayState]
    let hue: PCHue
    var size: CGFloat = 12
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let rows = typeSize.isAccessibilitySize && days.count > 7 ? [Array(days.prefix(7)), Array(days.dropFirst(7))] : [days]
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: size * 0.55) { ForEach(Array(row.enumerated()), id: \.offset) { _, d in bead(d) } }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(szDaysLabel(days))
    }

    @ViewBuilder private func bead(_ d: SzDayState) -> some View {
        switch d {
        case .done: Circle().fill(hue.strong).frame(width: size, height: size)
        case .missed: Circle().fill(PC.worse.opacity(0.55)).frame(width: size, height: size)
        case .pending: Circle().strokeBorder(hue.strong, lineWidth: 2).background(Circle().fill(hue.soft)).frame(width: size, height: size)
        case .open: Circle().strokeBorder(PC.ink3, style: StrokeStyle(lineWidth: 1.5, dash: [2.5, 2.5])).frame(width: size, height: size)
        case .future: Circle().fill(PC.ink3.opacity(0.22)).frame(width: size, height: size)
        }
    }
}

/// An expert's last predictions: filled = came true, a ring = did not.
struct PSzkHitBeads: View {
    let recent: [Bool]
    let hue: PCHue
    var size: CGFloat = 11
    var body: some View {
        HStack(spacing: size * 0.5) {
            ForEach(Array(recent.enumerated()), id: \.offset) { _, hit in
                if hit { Circle().fill(hue.strong).frame(width: size, height: size) }
                else { Circle().strokeBorder(hue.strong, lineWidth: 1.5).frame(width: size, height: size) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(szRecordLabel(recent))
    }
}

/// One value's data: a bar in a well, the count or a tick; label above the bar at the accessibility sizes.
struct PSzkDataBars: View {
    let status: SzDataStatus
    var readyOnly = false
    @Environment(\.dynamicTypeSize) private var typeSize

    private var shown: [SzDataMetric] { readyOnly ? status.metrics.filter { $0.covered >= status.needed } : status.metrics }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(shown) { m in
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                                          : AnyLayout(HStackLayout(spacing: 10))
                layout {
                    Text(m.label).font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.ink)
                        .frame(minWidth: typeSize.isAccessibilitySize ? 0 : 92, alignment: .leading)
                    bar(m)
                    if m.covered >= status.needed {
                        Image(systemName: "checkmark").font(.footnote.weight(.bold)).foregroundStyle(PC.better)
                    } else {
                        Text("\(m.covered)/\(status.needed)").font(PCFont.footnote).monospacedDigit().foregroundStyle(PC.ink2)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(m.spoken(needed: status.needed))
            }
        }
    }

    private func bar(_ m: SzDataMetric) -> some View {
        let fraction = status.needed > 0 ? min(1, Double(m.covered) / Double(status.needed)) : 0
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(PC.well)
                Capsule().fill(LinearGradient(colors: [PC.actionGlow, PC.action], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(fraction > 0 ? 8 : 0, geo.size.width * fraction))
            }
        }
        .frame(height: 8).frame(maxWidth: .infinity)
    }
}

/// Two or three worded answers: the first filled, the rest raised; side by side when they fit, stacked when not.
struct PSzkAnswers: View {
    struct Answer: Identifiable {
        let title: String
        let hint: String
        let action: () -> Void
        var id: String { title }
    }
    let answers: [Answer]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { buttons(answers) }
            VStack(alignment: .leading, spacing: 10) {
                buttons(Array(answers.prefix(1)))
                HStack(spacing: 10) { buttons(Array(answers.dropFirst()), offset: 1) }
            }
            VStack(alignment: .leading, spacing: 10) { buttons(answers) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func buttons(_ list: [Answer], offset: Int = 0) -> some View {
        ForEach(Array(list.enumerated()), id: \.element.id) { i, a in
            if i + offset == 0 {
                PCPrimaryButton(a.title, compact: true, action: a.action).accessibilityHint(a.hint)
            } else {
                PCSecondaryButton(a.title, action: a.action).accessibilityHint(a.hint)
            }
        }
    }
}

/// A given answer sunk into a well, like „A heted"'s stamp: a mark circle and the answer in words.
struct PSzkStamp: View {
    let text: String
    var good: Bool? = true
    var body: some View {
        let mark: Color = good == true ? PC.better : (good == false ? PC.ink3 : PC.action)
        PCWell(padding: 0) {
            HStack(spacing: 12) {
                PCSymbol(good == false ? "xmark" : "checkmark").font(.subheadline.weight(.heavy)).foregroundStyle(PC.onAction)
                    .frame(width: 30, height: 30).background(Circle().fill(mark))
                    .accessibilityHidden(true)
                Text(text).font(PCFont.tile).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12).frame(minHeight: 52)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A resolved prediction's verdict inside a well: a small good / quiet mark, never a coloured card.
struct PSzkVerdict: View {
    let hit: Bool
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: hit ? "checkmark" : "xmark").font(.caption.weight(.bold)).accessibilityHidden(true)
            Text(hit ? "Bejött" : "Nem jött be").font(.system(.subheadline, design: .rounded).weight(.semibold))
        }
        .foregroundStyle(hit ? PC.better : PC.ink2)
        .padding(.horizontal, 10).padding(.vertical, 4)
        .background(Capsule().fill(hit ? PC.better.opacity(0.14) : PC.tile))
        .accessibilityElement(children: .combine)
    }
}

/// „A heted"'s question deck; a single card takes the whole width instead of 90 %.
struct PSzkDeck<Item: Identifiable, Page: View>: View {
    let items: [Item]
    @Binding var current: Item.ID?
    @ViewBuilder let page: (Item) -> Page
    var body: some View {
        if items.count == 1, let only = items.first {
            page(only)
        } else {
            PAHetedDeck(items: items, current: $current, page: page)
        }
    }
}

// MARK: - Round 2 parts (owner round 2026-12-21)

/// A card's small top line: the face and what it is · whose („Kísérlet · Szomnológus").
struct PSzkEyebrow: View {
    let expert: SzExpertKey
    let text: String
    var body: some View {
        HStack(spacing: 10) {
            PSzkFace(expert: expert, size: 32)
            Text(text).font(PCFont.footnote.weight(.semibold)).foregroundStyle(PC.ink2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// One status line with a thin drawn bar: how far it is („Képernyő nélküli esték · 6. nap a 14-ből").
struct PSzkProgress: View {
    let text: String
    let done: Int
    let total: Int
    var hue: PCHue = .recovery
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(PC.shade(0.10))
                    Capsule().fill(hue.strong)
                        .frame(width: g.size.width * min(1, CGFloat(max(0, done)) / CGFloat(max(1, total))))
                }
            }
            .frame(height: 6)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A door to one of the area's own pages: a raised card, its clay icon, the name, one line, a chevron.
struct PSzkDoorCard: View {
    let icon: PSzkIcon.Art
    let title: String
    let line: String
    var hint: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            PCTile {
                HStack(spacing: 14) {
                    PSzkIcon(art: icon, size: 52)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title).font(PCFont.tile).foregroundStyle(PC.ink)
                        Text(line).font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    PCSymbol("arrow.right").font(.subheadline.weight(.bold)).foregroundStyle(PC.actionText)
                        .frame(width: 40, height: 40).background(PCSeatDisc(fill: PC.actionSoft, size: 40)).accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title). \(line)")
        .accessibilityHint(hint)
        .accessibilityAddTraits(.isButton)
    }
}

/// Behind the page's „i": who the seven are and what each watches, and how the area works.
struct PSzkInfoSheet: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        PCSheetPage("Kik a szakértők?", closeLabel: "Kész", onClose: { dismiss() }) {
            Text("Hét szakértő figyeli a napjaidat, mindegyik a maga területét. Atlas velük gondolkodik: amit jósolnak, azt utána meg is mérjük, és kéthetes kísérleteket javasolnak.")
                .font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            PCWell(padding: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(SzExpertKey.council.enumerated()), id: \.element) { i, e in
                        if i > 0 { PCRule() }
                        HStack(spacing: 12) {
                            PSzkFace(expert: e, size: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(PSzk.name(e)).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                                Text(PSzk.area(e)).font(PCFont.body).foregroundStyle(PC.ink2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(14)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
}

/// The area's own clay icons (round e13, 2026-12-21), drawn by name on a teal seat like `PCGlyphSeat`: they stand
/// for no system symbol, so the kit's icon table is not touched (as Étel's macro icons). Switch off: the drawn symbol.
struct PSzkIcon: View {
    enum Art {
        case szakertok, kiserlet, joslat, velemeny
        var picture: String { "pc-ico-\(self)" }
        var symbol: String {
            switch self {
            case .szakertok: "person.3.fill"
            case .kiserlet: "flask.fill"
            case .joslat: "wand.and.stars"
            case .velemeny: "quote.bubble.fill"
            }
        }
    }
    let art: Art
    var size: CGFloat = 52
    var body: some View {
        Group {
            if PCIconSet.on {
                Image(art.picture).resizable().scaledToFit().frame(width: size * 0.62, height: size * 0.62)
                    .shadow(color: .black.opacity(0.16), radius: 1.2, y: 0.8)
            } else {
                Image(systemName: art.symbol).font(.system(size: size * 0.42, weight: .semibold, design: .rounded))
                    .foregroundStyle(PCHue.recovery.text)
            }
        }
        .frame(width: size, height: size)
        .background(PCSeatDisc(fill: PCHue.recovery.soft, size: size))
        .accessibilityHidden(true)
    }
}
