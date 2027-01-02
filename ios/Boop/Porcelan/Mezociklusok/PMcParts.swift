import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the training blocks (Átépítés 20 · Mezociklusok, `mezo-r36n9.421.60`): the home, one block's page,
// its closing report, the library and the weekly review. The Edzés room's rose, white raised cards, one tinted lead
// card a page. Every face is an extension of the old view: one model, one set of writes and confirms, two looks.

enum PMc {
    static let hue = PEleje.hue

    /// The figure of a coarse muscle key: the weekly review shows the muscle it speaks about.
    static func scene(_ muscle: String) -> String {
        switch muscle {
        case "back": "hat"
        case "shoulder": "vall"
        case "chest": "mell"
        case "biceps", "triceps", "forearm": "kar"
        case "quad", "ham", "calf": "lab"
        case "glute": "far"
        default: "torzs"
        }
    }

    static func isLight(_ c: MezoCard, _ week: Int) -> Bool {
        c.phases.indices.contains(week - 1) && c.phases[week - 1] == "Pihenőhét"
    }

    /// „hétfő, kedd, csütörtök és péntek".
    static func list(_ words: [String]) -> String {
        guard let last = words.last, words.count > 1 else { return words.first ?? "" }
        return words.dropLast().joined(separator: ", ") + " és " + last
    }

    /// The days with work on them: a plan may carry its rest days too, and those are no trainings.
    static func training(_ c: MezoCard) -> [MezoDayPeek] { c.days.filter { $0.exerciseCount > 0 } }

    /// A name may hold „ · "; a line never starts with the dot.
    static func title(_ text: String) -> String { text.replacingOccurrences(of: " · ", with: "\u{00A0}· ") }

    /// „jan. 5., kedd", never broken inside the date.
    static func date(_ iso: String?) -> String {
        let t = mezoLongDate(iso)
        guard let r = t.range(of: ". ") else { return t }
        return t.replacingCharacters(in: r, with: ".\u{00A0}")
    }

    /// The muscle groups by their weekly sets, the busiest first.
    static func weeklySets(_ c: MezoCard, limit: Int = 3) -> [(name: String, sets: Int, level: Double)] {
        var sum: [String: Int] = [:]
        for l in c.days.flatMap(\.loads) where !l.muscle.isEmpty { sum[muscleName(l.muscle), default: 0] += l.sets }
        let rows = sum.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.prefix(limit)
        guard let top = rows.first?.value, top > 0 else { return [] }
        return rows.map { ($0.key.capitalizedFirst, $0.value, Double($0.value) / Double(top)) }
    }

    /// The server's day label is short („Hét"); on its own that reads as „week".
    static func day(_ name: String) -> String { DraftDay.longName(name) }

    /// What one block's page is called.
    static func name(_ kind: MezoCard.Kind) -> String {
        switch kind {
        case .running, .paused: "Mezociklus"
        case .planned: "Tervezett mezociklus"
        case .closed: "Lezárt mezociklus"
        case .template: "Sablon"
        }
    }
    /// The same where the whole name has no room.
    static func shortName(_ kind: MezoCard.Kind) -> String? { kind == .planned ? "Tervezett" : nil }

    static func delta(_ v: Double) -> String { (v > 0 ? "+" : v < 0 ? "−" : "") + nkKg(abs(v)) }
}

/// A pushed page of the area: the round back button and the area's name, at most one or two round buttons on the right,
/// and an optional foot that stays in reach.
struct PMcPage<Trailing: View, Content: View, Foot: View>: View {
    var title = "Mezociklusaim"
    /// What stands there when the whole title has no room.
    var short: String?
    let onBack: () -> Void
    @ViewBuilder var trailing: Trailing
    @ViewBuilder var content: Content
    @ViewBuilder var foot: Foot
    @Environment(PCChromeState.self) private var chrome: PCChromeState?

    var body: some View {
        Group {
            // an empty inset takes a whole screen of scroll room, so a page without a foot gets none
            if Foot.self == EmptyView.self { page } else { page.safeAreaInset(edge: .bottom, spacing: 0) { foot }.pcOwnFoot() }
        }
        .navigationBarBackButtonHidden()
        .onAppear { chrome?.folded = false }
        .onDisappear { chrome?.folded = false }
    }

    private var page: some View {
        PCPage(tab: .edzes) {
            PMcHead(title: title, short: short, onBack: onBack) { trailing }
        } content: {
            content
        }
    }
}

struct PMcHead<Trailing: View>: View {
    let title: String
    /// What stands there when the whole title has no room.
    var short: String?
    let onBack: () -> Void
    @ViewBuilder var trailing: Trailing
    var body: some View {
        HStack(spacing: 10) {
            PCRoundButton("chevron.left", label: "Vissza", size: 40, weight: .regular, action: onBack)
            ViewThatFits(in: .horizontal) {
                if let short {
                    Text(title).lineLimit(1)
                    Text(title).font(PCFont.bodyStrong).lineLimit(1)
                    Text(short).lineLimit(1)
                }
                Text(title).lineLimit(1).minimumScaleFactor(0.7)
            }
            .font(PCFont.group).foregroundStyle(PC.ink)
            .accessibilityElement(children: .ignore).accessibilityLabel(title).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            trailing
        }
        .frame(minHeight: 48)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }
}

/// The foot of a page: its buttons over the fade.
struct PMcFoot<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, PC.margin).padding(.top, 22).padding(.bottom, 8)
            .background { PElejeFootFade() }
    }
}

/// A quiet sentence on the ground (offline, a refused write, where the start and end of a block went).
struct PMcNote: View {
    let text: String
    var problem = false
    var body: some View {
        Text(text).font(PCFont.body).foregroundStyle(problem ? PC.worseText : PC.ink2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
    }
}

/// The same sentence over the foot's buttons: on its own card, because the page scrolls under it. It never scrolls away,
/// so like `PCStepFoot` its text stops growing where it would leave no room for the block on a small phone.
struct PMcFootNote: View {
    let text: String
    var problem = false
    var body: some View {
        PMcNote(text: text, problem: problem)
            .padding(.horizontal, 14).padding(.vertical, 12)
            .pcCard(padding: 14) { PCRaised() }
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }
}

// MARK: - The weeks

/// The block's weeks as bars, as on the Edzés page: weeks behind tinted, this week lit, the light week dashed, the rest
/// pressed in. With `onPick` every week is a button and the picked one wears a filled number.
struct PMcWeekBars: View {
    let card: MezoCard
    /// The week the block stands in; 0 = not started or a template.
    var now = 0
    var picked: Int?
    var height: CGFloat = 104
    var onPick: ((Int) -> Void)?

    var body: some View {
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(1...max(1, card.weeks), id: \.self) { n in
                if let onPick {
                    Button { onPick(n) } label: { column(n).contentShape(Rectangle()) }
                        .buttonStyle(PCPress())
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(spoken(n))
                        .accessibilityAddTraits(n == picked ? [.isButton, .isSelected] : .isButton)
                } else {
                    column(n).accessibilityElement(children: .ignore).accessibilityLabel(spoken(n))
                }
            }
        }
        .frame(height: height + 38)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    /// The week he is in; a closed run has none.
    private var at: Int? { card.kind == .closed ? nil : now }

    private func spoken(_ n: Int) -> String {
        let state = now == 0 ? "" : n < now ? ", kész" : n == at ? (card.kind == .paused ? ", itt állt meg" : ", most") : ""
        return "\(n). hét\(card.letter(of: n).map { ", \($0.title)" } ?? "")\(PMc.isLight(card, n) ? ", könnyítő" : "")\(state)"
    }

    private func column(_ n: Int) -> some View {
        let load = card.loads.indices.contains(n - 1) ? card.loads[n - 1] : 0.5
        return VStack(spacing: 6) {
            bar(n).frame(height: max(16, height * load))
            Text(card.letter(of: n).map { "\(n). \($0.rawValue)" } ?? "\(n)\(card.weekDays.isEmpty ? "" : ".")")
                .font(.system(.footnote, design: .rounded).weight(n == picked || n == at ? .bold : .medium))
                .foregroundStyle(n == picked ? PC.onAction : n == at ? PC.warmDeep : PC.ink2)
                .frame(minWidth: 26, minHeight: 26)
                .background { if n == picked { if card.letter(of: n) == nil { Circle().fill(PC.action) } else { Capsule().fill(PC.action).padding(.horizontal, -5) } } }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }

    @ViewBuilder private func bar(_ n: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        if n == at, card.kind == .paused {
            shape.fill(PC.load.opacity(0.38)).overlay(shape.strokeBorder(PC.load, lineWidth: 2))
        } else if n == at {
            shape.fill(LinearGradient(colors: [PC.warm, PC.load], startPoint: .top, endPoint: .bottom))
                .overlay(shape.strokeBorder(LinearGradient(colors: [PC.rim, PC.rim.opacity(0)], startPoint: .top, endPoint: .center), lineWidth: 1))
                .shadow(color: PC.load.opacity(0.4), radius: 8, y: 4)
        } else if PMc.isLight(card, n) {
            shape.strokeBorder(PC.ink3.opacity(0.6), style: StrokeStyle(lineWidth: 1.4, dash: [3, 3]))
        } else if n < now {
            shape.fill(PC.load.opacity(0.38))
        } else if now == 0 {
            // nothing has begun: the plan's own shape, in one soft tone
            shape.fill(PC.load.opacity(0.26))
        } else {
            shape.fill(PCSkin.edzes.well.shadow(.inner(color: PC.shade(0.2), radius: 2.5, x: 1.5, y: 1.5)))
        }
    }
}

// MARK: - Rows and cards

/// A row that does something, in a tray.
struct PMcRow: View {
    let symbol: String, title: String
    var line: String?
    var opens = false
    var destructive = false
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        Button(action: action) {
            if destructive {
                HStack(spacing: 12) {
                    PCGlyphSeat(symbol, hue: PMc.hue, size: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.worseText).fixedSize(horizontal: false, vertical: true)
                        if let line {
                            Text(line).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 8)
                }
                .padding(.horizontal, 16).padding(.vertical, 10).frame(minHeight: 56)
                .contentShape(Rectangle())
            } else {
                PCShelfRow(symbol: symbol, hue: PMc.hue, title: title, line: line, opens: opens) { EmptyView() }
                    .contentShape(Rectangle())
            }
        }
        .buttonStyle(PCPress())
        .opacity(enabled ? 1 : 0.5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([title, line].compactMap { $0 }.joined(separator: ". "))
        .accessibilityAddTraits(.isButton)
    }
}

/// One block of the library: its name, its length and shape, and what it brought once it is closed.
struct PMcLibraryCard: View {
    let card: MezoCard
    let report: WireReport?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PCTile {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top, spacing: 10) {
                        Text(PMc.title(card.title)).font(PCFont.tile).foregroundStyle(PC.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        if card.kind == .closed, let a = card.adherence {
                            Text("\(Int((a * 100).rounded())) % kész").font(PCFont.number(20, .semibold, relativeTo: .headline))
                                .foregroundStyle(PC.ink)
                        }
                    }
                    if !card.loads.isEmpty { PMcMiniBars(card: card).frame(height: 40) }
                    Text(line).font(PCFont.footnote).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(.isButton)
    }

    private var line: String {
        let brought = mezoReportLine(report)
        let result = switch card.kind {
        case .template: PMcWords.runs(card.runCount)
        case .closed where brought.isEmpty: card.hasReport ? "zárójelentés" : "nincs jelentés"
        default: brought
        }
        return [mezoLine(card), card.dateText, result].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var spoken: String {
        let done = card.kind == .closed ? card.adherence.map { "\(Int(($0 * 100).rounded())) százalék teljesítve" } : nil
        return [card.title, line, done].compactMap { $0 }.joined(separator: ", ")
    }
}

/// The weeks' shape alone, for a library card.
private struct PMcMiniBars: View {
    let card: MezoCard
    var body: some View {
        GeometryReader { g in
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(Array(card.loads.enumerated()), id: \.offset) { i, load in
                    let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
                    Group {
                        if PMc.isLight(card, i + 1) {
                            shape.strokeBorder(PC.ink3.opacity(0.6), style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
                        } else {
                            shape.fill(PC.load.opacity(0.45))
                        }
                    }
                    .frame(height: max(8, g.size.height * load))
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .accessibilityHidden(true)
    }
}

/// Side by side; at the accessibility sizes one under the other, so the words keep the whole width.
struct PMcBesideOrBelow<Content: View>: View {
    var spacing: CGFloat = 18
    @ViewBuilder var content: Content
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        if type.isAccessibilitySize {
            VStack(alignment: .leading, spacing: min(spacing, 14)) { content }.frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: spacing) { content }
        }
    }
}

/// A name with its count on the right; at the accessibility sizes the count goes under the name, or it eats the word.
struct PMcNameAndCount<Name: View, Count: View>: View {
    @ViewBuilder var name: Name
    @ViewBuilder var count: Count
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        if type.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) { name; count }.frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 12) { name; Spacer(minLength: 8); count }
        }
    }
}

/// While the first answer is on its way.
struct PMcLoading: View {
    var body: some View {
        VStack(alignment: .leading, spacing: PC.groupGap) {
            PCTile { VStack(alignment: .leading, spacing: 14) { PCBone(width: 190, height: 26, radius: 10); PCBone(width: 140); PCBone(height: 50, radius: 25) } }
            PCTile { VStack(alignment: .leading, spacing: 14) { PCBone(height: 110, radius: 14); PCBone(width: 210) } }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Betöltés")
    }
}

/// A sheet with one or two rows is only as tall as they are; at the accessibility text sizes it opens half way.
private struct PMcShortSheet: ViewModifier {
    let height: CGFloat
    @Environment(\.dynamicTypeSize) private var type
    func body(content: Content) -> some View {
        content.edzesSheetStyle(type.isAccessibilitySize ? [.medium, .large] : [.height(height), .medium])
    }
}

extension View {
    func pmcShortSheet(_ height: CGFloat) -> some View { modifier(PMcShortSheet(height: height)) }
}
