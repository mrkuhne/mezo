import SwiftUI
import BoopCore
import BoopDesign

// The small parts of the block builder in Porcelán (rebuild row 21, mezo-r36n9.421.63).

enum PBlokk {
    static let hue = PCHue.load
    /// The three numbers of an exercise keep their own colour on the card, in the drawer and in the advice.
    static let setsHue = PCHue.load, repsHue = PCHue.sky, reserveHue = PCHue.lavender
}

/// The builder's three parts on one raised tray, the open one pressed in (the sport page's tab tray).
struct PBlokkTabs: View {
    @Binding var mode: BlockBuilderPage.Mode
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
        layout {
            ForEach(BlockBuilderPage.Mode.allCases, id: \.self) { m in
                let on = mode == m
                Button { mode = m } label: {
                    Text(m.rawValue).font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(on ? PBlokk.hue.text : PC.ink2).lineLimit(1).minimumScaleFactor(0.75)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background { if on { PCPressed(radius: 21, tint: PBlokk.hue) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(PCPress())
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(4)
        .background { PCRaised(radius: 26) }
    }
}

/// The two alternating weeks (mezo-r36n9.593): which one the page shows, the picked one raised in a pressed tray; the week
/// he is in says so in words. On the day strip's own tray it comes `bare`: the week and its days are one thing.
struct PBlokkWeekSwitch: View {
    let current: BlockWeek?
    @Binding var week: BlockWeek
    var bare = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
        layout {
            ForEach(BlockWeek.allCases) { w in
                option(w)
            }
        }
        .padding(bare ? 0 : 5)
        .background { if !bare { PCPressed(radius: 23) } }
    }

    private func option(_ w: BlockWeek) -> some View {
        let on = week == w
        let traits: AccessibilityTraits = on ? [.isButton, .isSelected] : .isButton
        return Button { withAnimation(reduceMotion ? nil : .snappy) { week = w } } label: { face(w, on: on) }
            .buttonStyle(PCPress(.choice))
            .accessibilityLabel(w == current ? "\(w.title), most ebben jársz" : w.title)
            .accessibilityAddTraits(traits)
    }

    private func face(_ w: BlockWeek, on: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Text(w.title).font(PCFont.bodyStrong).foregroundStyle(on ? PBlokk.hue.text : PC.ink2)
            if w == current { Text("itt tartasz").font(PCFont.footnote).foregroundStyle(on ? PC.ink2 : PC.ink3) }
        }
        .lineLimit(1).minimumScaleFactor(0.7)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, minHeight: 44)
        .background { if on { PCRaised(radius: 18) } }
        .contentShape(Rectangle())
    }
}

/// A short raised capsule with a word: the second-rank action on a card.
struct PBlokkWordButton: View {
    let title: String
    var filled = false
    let action: () -> Void
    init(_ title: String, filled: Bool = false, action: @escaping () -> Void) {
        self.title = title; self.filled = filled; self.action = action
    }
    var body: some View {
        Button(action: action) {
            Text(title).font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(filled ? PC.onAction : PC.ink)
                .padding(.horizontal, 18).padding(.vertical, 8).frame(minHeight: 44)
                .background { if filled { Capsule().fill(PC.action) } else { PCRaised(radius: 22) } }
                .contentShape(Capsule())
        }
        .buttonStyle(PCPress(filled ? .primary : .tap))
    }
}

/// A warning sentence: a small drawn mark and the reason.
struct PBlokkWarning: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: "exclamationmark.circle").font(.footnote.weight(.semibold)).accessibilityHidden(true)
            Text(text).font(PCFont.footnote).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(PC.worseText)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Where the week's sets stand against the muscle's band: a pressed track, the band tinted in it, the sets as a bead.
struct PBlokkBand: View {
    let value: Int
    let low: Int
    let high: Int
    var inside: Bool
    var height: CGFloat = 8
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let top = CGFloat(max(high + max(2, high / 4), value + 1))
        GeometryReader { g in
            let w = g.size.width
            ZStack(alignment: .leading) {
                PCPressed(radius: height / 2).frame(height: height)
                Capsule().fill(PCHue.recovery.strong.opacity(0.45))
                    .frame(width: max(height, w * CGFloat(high - low) / top), height: height)
                    .offset(x: w * CGFloat(low) / top)
                Circle().fill(inside ? PCHue.recovery.strong : PC.worse)
                    .overlay(Circle().strokeBorder(PC.tile, lineWidth: 2))
                    .frame(width: height + 8, height: height + 8)
                    .offset(x: min(w - height - 8, max(0, w * CGFloat(value) / top - (height + 8) / 2)))
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: height + 8)
        .animation(reduceMotion ? nil : .snappy, value: value)
        .accessibilityHidden(true)
    }
}

/// The muscle on the body, cut to its part.
struct PBlokkBody: View {
    let muscle: String
    var size: CGFloat = 54
    var body: some View {
        VKMuscleMark(muscles: [muscle], level: 1, first: PC.load, second: PBlokk.hue.text, firstShare: 1, crop: true)
            .padding(size * 0.08).frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// The week as seven days, the ones that train the muscle with their sets. Keyed by weekday (0 = Monday).
struct PBlokkWeekRow: View {
    let sets: [Int: Int]
    private static let names = ["hétfő", "kedd", "szerda", "csütörtök", "péntek", "szombat", "vasárnap"]
    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<7, id: \.self) { d in
                let n = sets[d] ?? 0
                VStack(spacing: 4) {
                    Text(n > 0 ? "\(n)" : "").font(PCFont.number(17, .semibold, relativeTo: .body)).foregroundStyle(PBlokk.hue.text)
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background { PCPressed(radius: 13, tint: n > 0 ? PBlokk.hue : nil) }
                    Text(planWeekdayShort[d]).font(.system(.caption2, design: .rounded).weight(.semibold))
                        .foregroundStyle(n > 0 ? PC.ink2 : PC.ink3).lineLimit(1).minimumScaleFactor(0.6)
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sets.isEmpty ? "Ezen a héten nincs edzve" : sets.keys.sorted().map { "\(Self.names[$0]): \(sets[$0] ?? 0) sorozat" }.joined(separator: ", "))
    }
}

/// The set changes a proposal makes, a line each: what, when, by how much. Shown before he accepts them.
struct PBlokkChanges: View {
    let changes: [PBlokkChange]
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(changes) { c in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(c.amount).font(PCFont.number(18, .semibold, relativeTo: .body)).foregroundStyle(PBlokk.hue.text)
                        .frame(minWidth: 28, alignment: .leading)
                    let name = Text(c.exercise).font(PCFont.body).foregroundStyle(PC.ink)
                    let day = Text(c.day).font(PCFont.footnote).foregroundStyle(PC.ink2)
                    if typeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 0) { name; day }.fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    } else {
                        name.fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 6)
                        day.lineLimit(1).fixedSize()
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(c.spoken)
            }
        }
    }
}

/// A full page of one state: loading, no block, failed.
struct PBlokkState: View {
    let title: String
    let text: String
    var scene: String?
    var loading = false
    var action: (title: String, run: () -> Void)?
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack { PCRoundButton("xmark", label: "Bezárás", action: onClose); Spacer() }
            if loading {
                VStack(alignment: .leading, spacing: PC.gap) {
                    PCBone(width: 210, height: 26)
                    PCBone(height: 150, radius: PC.tileRadius).padding(.top, 8)
                    HStack(spacing: PC.gap) { PCBone(height: 120, radius: PC.tileRadius); PCBone(height: 120, radius: PC.tileRadius) }
                    HStack(spacing: PC.gap) { PCBone(height: 120, radius: PC.tileRadius); PCBone(height: 120, radius: PC.tileRadius) }
                }
                .accessibilityElement(children: .ignore).accessibilityLabel("\(title). \(text)")
                Spacer()
            } else {
                Spacer()
                if let scene { PCHeadFigure(scene, height: 210, maxWidth: 220, melts: true).frame(maxWidth: .infinity) }
                VStack(spacing: 10) {
                    Text(title).font(PCFont.display(26, .semibold, relativeTo: .title)).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
                    Text(text).font(PCFont.body).foregroundStyle(PC.ink2)
                }
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity)
                Spacer()
                if let action { PCPrimaryButton(action.title, action: action.run) }
            }
        }
        .padding(.horizontal, PC.margin).padding(.top, 8).padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { PCGround().ignoresSafeArea() }
    }
}

extension DayEditUI {
    /// Takes a row off and remembers where it was, for the undo line.
    func remove(_ id: String, from model: BlockBuilderModel) {
        guard let at = model.draft?.locate(id), let row = model.draft?.remove(day: at.day, at: at.index) else { return }
        deleted = (row, at.day, at.index)
        deletedFrom = Self.basis(model.draft, at.day)
    }
}

/// The last deleted exercise can come back: its name and „Visszavonom".
struct PBlokkUndo: View {
    let model: BlockBuilderModel
    let ui: DayEditUI
    var back: (Int) -> Void = { _ in }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let d = ui.deleted, ui.canUndo(model.draft) {
            HStack(spacing: 10) {
                Text("\(d.row.name) törölve").font(PCFont.body).foregroundStyle(PC.ink2).lineLimit(2)
                Spacer(minLength: 6)
                Button {
                    withAnimation(reduceMotion ? nil : .snappy) {
                        model.draft?.insert(day: d.day, d.row, at: d.index)
                        back(d.day)
                        ui.deleted = nil
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.uturn.backward").font(.footnote.weight(.bold))
                        Text("Visszavonom").font(.system(.subheadline, design: .rounded).weight(.semibold))
                    }
                    .foregroundStyle(PC.actionText).frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
            }
            .padding(.leading, 18).padding(.trailing, 16).padding(.vertical, 4)
            .background { PCRaised(radius: 26, floating: true) }
            .transition(.opacity)
        }
    }
}
