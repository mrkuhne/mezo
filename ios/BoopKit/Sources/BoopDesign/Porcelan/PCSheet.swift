import SwiftUI

// MARK: - The Porcelán sheet and its form parts (Átépítés 1 · Keret, `mezo-r36n9.421.10`)
//
// The canon's sheet and form patterns for the whole rebuild (`kanon.md` §10): a sheet is the shared porcelain ground
// with a short head (title, the one scene on the right, a round close), open groups under it, and — when the sheet
// saves something — one filled round button at the bottom right. The form parts sit in pressed-in wells (a value being
// set is read, the controls around it are raised): a day chooser, a scale, a stepper, a switch row, a choice of tiles.

/// **A Porcelán sheet's page**: the ground, the head, the scrolling content, an optional foot riding above the keyboard.
/// `scene` is the one character picture of the sheet (it steps out at accessibility sizes and while typing).
public struct PCSheetPage<Content: View, Foot: View>: View {
    let title: String
    var scene: String?
    var closeLabel: String
    var figureShown: Bool
    let onClose: () -> Void
    @ViewBuilder var content: Content
    @ViewBuilder var foot: Foot
    @Environment(\.pcSkin) private var skin

    public init(_ title: String, scene: String? = nil, closeLabel: String = "Bezárom", figureShown: Bool = true,
                onClose: @escaping () -> Void, @ViewBuilder content: () -> Content, @ViewBuilder foot: () -> Foot) {
        self.title = title; self.scene = scene; self.closeLabel = closeLabel; self.figureShown = figureShown
        self.onClose = onClose; self.content = content(); self.foot = foot()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PCSheetHead(title, scene: figureShown ? scene : nil, closeLabel: closeLabel, onClose: onClose)
                content
            }
            .padding(.horizontal, PC.margin).padding(.top, 22).padding(.bottom, 28)
        }
        #if DEBUG
        // review stills: `-pcSheetScrollY 0.5` opens the sheet scrolled to that fraction of its content
        .defaultScrollAnchor(UserDefaults.standard.object(forKey: "pcSheetScrollY") == nil ? nil
                             : UnitPoint(x: 0.5, y: UserDefaults.standard.double(forKey: "pcSheetScrollY")))
        #endif
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .pcNarrow()   // a sheet floats inside the screen's edge itself: its cards keep the margin (`PCWide`)
        .background { PCGround(lean: .pale) }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if Foot.self != EmptyView.self {
                foot
                    .padding(.horizontal, PC.margin).padding(.top, 10).padding(.bottom, 12)
                    .background { PCFootFloor() }
            }
        }
    }
}

public extension PCSheetPage where Foot == EmptyView {
    init(_ title: String, scene: String? = nil, closeLabel: String = "Bezárom", figureShown: Bool = true,
         onClose: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.init(title, scene: scene, closeLabel: closeLabel, figureShown: figureShown, onClose: onClose,
                  content: content) { EmptyView() }
    }
}

/// The head of a sheet: the title on the left, the scene behind it on the right, the round close in the corner.
/// No eyebrow and no subtitle (`kanon.md` §5); a sheet that needs a count says it in its title.
public struct PCSheetHead: View {
    let title: String
    var scene: String?
    var closeLabel: String
    let onClose: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ title: String, scene: String? = nil, closeLabel: String = "Bezárom", onClose: @escaping () -> Void) {
        self.title = title; self.scene = scene; self.closeLabel = closeLabel; self.onClose = onClose
    }

    private var figure: Bool { scene.map { PCFigure.shows($0, typeSize: typeSize) } ?? false }

    public var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Text(title).font(PCFont.display(30, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, figure ? 8 : 0)
                .padding(.trailing, figure ? 0 : 52)
            if let scene, figure { PCHeadFigure(scene, height: 128, maxWidth: 150, melts: true).padding(.trailing, 30) }
        }
        .frame(minHeight: 44)
        .overlay(alignment: .topTrailing) {
            PCRoundButton("xmark", label: closeLabel, size: 40, action: onClose)
        }
        .padding(.bottom, figure ? -6 : 0)
    }
}

/// The foot of a sheet that saves: the problem line over one filled round button on the right (`kanon.md` §5.3: the
/// action is drawn, its word is the button's spoken label). Disabled = dimmed and silent.
public struct PCSheetFoot: View {
    let label: String
    var symbol: String
    var busy: Bool
    var disabled: Bool
    var problem: String?
    let action: () -> Void

    public init(_ label: String, symbol: String = "checkmark", busy: Bool = false, disabled: Bool = false,
                problem: String? = nil, action: @escaping () -> Void) {
        self.label = label; self.symbol = symbol; self.busy = busy; self.disabled = disabled; self.problem = problem
        self.action = action
    }

    public var body: some View {
        let off = busy || disabled
        VStack(alignment: .trailing, spacing: 8) {
            if let problem {
                Text(problem).font(PCFont.footnote).foregroundStyle(PC.worse)
                    .frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    // its own pane: the form scrolls behind the foot, and the two texts must not run together
                    .background { RoundedRectangle(cornerRadius: PC.tileRadius, style: .continuous).fill(.regularMaterial) }
            }
            HStack {
                Spacer(minLength: 0)
                if busy { ProgressView().tint(PC.ink3).padding(.trailing, 6).accessibilityHidden(true) }
                PCRoundButton(symbol, label: busy ? "\(label), folyamatban" : label, filled: true, size: 56, action: action)
                    .disabled(off).opacity(off ? 0.45 : 1)
            }
        }
    }
}

/// A quiet line under a group: what a value means, where it shows up. At most one per group.
public struct PCSheetNote: View {
    let text: String
    public init(_ text: String) { self.text = text }
    public var body: some View {
        Text(text).font(PCFont.footnote).foregroundStyle(PC.ink3)
            .frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
    }
}

// MARK: - Which day

/// **The day (and time) a capture belongs to**: three chips — Ma / Most, Tegnap, Más nap / Más időpont — the chosen one
/// in the action colour, and the date picker under them when he picks another day. The words of the chosen moment sit
/// on the right of the label, so he reads what will be saved. Same inputs as `VKWhenRow`.
public struct PCWhenPicker: View {
    public typealias Pick = NKWhenRow.Pick

    let title: String
    let withTime: Bool
    let label: String
    let pick: Pick
    @Binding var picked: Date
    let range: ClosedRange<Date>
    let onNow: () -> Void
    let onYesterday: () -> Void
    let onOther: () -> Void
    @State private var picking = false
    /// What was chosen when the calendar opened, and whether a day was tapped since: closing it untouched puts „Ma” back.
    @State private var openedFrom: Pick?
    @State private var tapped = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(title: String, withTime: Bool = false, label: String, pick: Pick, picked: Binding<Date>,
                range: ClosedRange<Date>, onNow: @escaping () -> Void, onYesterday: @escaping () -> Void,
                onOther: @escaping () -> Void) {
        self.title = title; self.withTime = withTime; self.label = label; self.pick = pick
        self._picked = picked; self.range = range; self.onNow = onNow; self.onYesterday = onYesterday; self.onOther = onOther
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink2)
                Spacer(minLength: 8)
                Text(label).font(PCFont.bodyStrong).foregroundStyle(PC.actionText).multilineTextAlignment(.trailing)
            }
            .accessibilityElement(children: .combine)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { chips }
                VStack(alignment: .leading, spacing: 8) { chips }
            }
            if picking {
                if withTime {
                    DatePicker("Mikor", selection: $picked.haptic(), in: range, displayedComponents: [.date, .hourAndMinute])
                        .datePickerStyle(.compact).labelsHidden().pcOpenTap().tint(PC.action)
                        .environment(\.locale, Locale(identifier: "hu_HU"))
                        .frame(minHeight: 44)
                } else {
                    // the month drops open under the chips; a picked day closes it (owner, 2026-12-19, `mezo-r36n9.421.11`)
                    PCWell(padding: 8) {
                        DatePicker("Melyik nap", selection: Binding(get: { picked }, set: { picked = $0; tapped = true; drop(false) }).haptic(),
                                   in: range, displayedComponents: [.date])
                            .datePickerStyle(.graphical).labelsHidden().tint(PC.action)
                            .environment(\.locale, Locale(identifier: "hu_HU"))
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
                Text("Egy hétre visszamenőleg tudsz rögzíteni.").font(PCFont.footnote).foregroundStyle(PC.ink3)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(title): \(label)")
        #if DEBUG
        // Simulator review: `-pcWhenCalendar YES` opens the day picker's calendar.
        .onAppear { if !withTime, UserDefaults.standard.bool(forKey: "pcWhenCalendar") { picking = true; onOther() } }
        #endif
    }

    @ViewBuilder private var chips: some View {
        PCChip(withTime ? "Most" : "Ma", selected: pick == .now && !picking) { drop(false); onNow() }
        PCChip("Tegnap", selected: pick == .yesterday && !picking) { if withTime { picking = true } else { drop(false) }; onYesterday() }
        if withTime {
            PCChip("Más időpont", selected: picking) {
                picking.toggle()
                if picking { onOther() }
            }
        } else {
            // „Más nap" is a small calendar (owner, 2026-12-19: „a másik nap gomb béna, legyen egy kis naptár ikon helyette
            // és akkor nyíljon le egy naptár"); it stays filled while another day is the choice
            PCRoundButton("calendar", label: "Más nap", filled: pick == .other || picking) {
                let open = !picking
                if open { openedFrom = pick; tapped = false }
                drop(open)
                if open { onOther() } else if !tapped, openedFrom == .now { onNow() }
            }
            .accessibilityHint(picking ? "Bezárja a naptárt" : "Naptárt nyit")
            .accessibilityAddTraits(pick == .other ? .isSelected : [])
        }
    }

    private func drop(_ open: Bool) {
        guard open != picking else { return }
        if reduceMotion { picking = open } else { withAnimation(PCMotion.component) { picking = open } }
    }
}

// MARK: - Small number editors

/// **A label with a value and round − / +**: a short whole-number range (a 1–10 feeling). The value sits in a small
/// pressed-in well; VoiceOver adjusts it with a swipe.
public struct PCStepper: View {
    let label: String
    let value: String
    let onDown: () -> Void
    let onUp: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(label: String, value: String, onDown: @escaping () -> Void, onUp: @escaping () -> Void) {
        self.label = label; self.value = value; self.onDown = onDown; self.onUp = onUp
    }
    public var body: some View {
        // at the accessibility sizes the label stands above, so neither it nor the value breaks mid-word
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    name
                    HStack(spacing: 10) {
                        minus
                        // one word (a time, a length) shrinks a little instead of breaking; more words may wrap
                        number.lineLimit(value.count <= 8 ? 1 : 3).minimumScaleFactor(0.6)
                            .frame(maxWidth: .infinity)
                        plus
                    }
                }
            } else {
                HStack(spacing: 10) {
                    name
                    Spacer(minLength: 8)
                    minus
                    number
                    plus
                }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background { PCRaised() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value)")
        .accessibilityAdjustableAction { d in
            switch d {
            case .increment: onUp()
            case .decrement: onDown()
            default: break
            }
        }
    }

    private var name: some View {
        Text(label).font(PCFont.bodyStrong).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
    }
    private var number: some View {
        Text(value).font(PCFont.number(24, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
            .frame(minWidth: 40)
            .contentTransition(.numericText())
    }
    private var minus: some View { PCRoundButton("minus", label: "Kevesebb", size: 40, action: onDown) }
    private var plus: some View { PCRoundButton("plus", label: "Több", size: 40, action: onUp) }
}

// MARK: - Settings rows

/// **A switch on a shelf**: the title, an optional quiet line that says what on and off mean, the switch on the right.
public struct PCSwitchRow: View {
    let title: String
    var line: String?
    var symbol: String?
    var hint: String?
    @Binding var isOn: Bool
    public init(_ title: String, line: String? = nil, symbol: String? = nil, hint: String? = nil, isOn: Binding<Bool>) {
        self.title = title; self.line = line; self.symbol = symbol; self.hint = hint; self._isOn = isOn
    }
    public var body: some View {
        Toggle(isOn: $isOn.haptic()) {
            HStack(spacing: 12) {
                if let symbol { PCGlyphSeat(symbol, size: 38) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                    if let line {
                        Text(line).font(PCFont.footnote).foregroundStyle(PC.ink3).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .tint(PC.action)
        .padding(.horizontal, 16).padding(.vertical, 10)
        .frame(minHeight: 56)
        .accessibilityHint(hint ?? "")
    }
}

/// **One of a few, as tiles**: each option is a raised tile with its own small drawing and name; the chosen one is
/// pressed into the table with a tick, as the chosen page is in the bottom menu. Stacks at accessibility sizes.
public struct PCChoiceTiles<Option: Hashable, Art: View>: View {
    let options: [Option]
    let selected: Option
    let name: (Option) -> String
    var hint: (Option) -> String?
    let onPick: (Option) -> Void
    @ViewBuilder let art: (Option) -> Art
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ options: [Option], selected: Option, name: @escaping (Option) -> String,
                hint: @escaping (Option) -> String? = { _ in nil }, onPick: @escaping (Option) -> Void,
                @ViewBuilder art: @escaping (Option) -> Art) {
        self.options = options; self.selected = selected; self.name = name; self.hint = hint; self.onPick = onPick; self.art = art
    }

    public var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        layout {
            ForEach(options, id: \.self) { option in tile(option) }
        }
    }

    private func tile(_ option: Option) -> some View {
        let picked = option == selected
        return Button { onPick(option) } label: {
            VStack(spacing: 8) {
                art(option)
                    .frame(height: 78)
                    .overlay(alignment: .bottomTrailing) {
                        if picked {
                            Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(PC.onAction)
                                .frame(width: 22, height: 22).background(Circle().fill(PC.action)).padding(5)
                                .accessibilityHidden(true)
                        }
                    }
                Text(name(option)).font(.system(.footnote, design: .rounded).weight(picked ? .semibold : .medium))
                    .foregroundStyle(picked ? PC.ink : PC.ink2).lineLimit(2).multilineTextAlignment(.center)
                    .minimumScaleFactor(0.8)
            }
            .padding(8)
            .frame(maxWidth: .infinity)
            .environment(\.pcSeatLift, !picked)
            .background { if picked { PCPressed(radius: 20) } else { PCRaised(radius: 20) } }
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(PCPress())
        .accessibilityLabel(name(option))
        .accessibilityHint(hint(option) ?? "")
        .accessibilityAddTraits(picked ? [.isSelected, .isButton] : .isButton)
    }
}
