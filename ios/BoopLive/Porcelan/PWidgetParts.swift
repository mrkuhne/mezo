import BoopDesign
import BoopShared
import SwiftUI
import WidgetKit

// Atlas · Porcelán outside the app (rebuild row 31, `mezo-r36n9.421.77`): the parts the widget faces and the workout
// card are built from. This folder is compiled into the app as well, only so that a debug page can show every face in
// every state (`-previewWidgets YES`); on the phone they are drawn by the widget extension, whose own small catalog
// (`ios/BoopWidgets/Assets.xcassets`) holds copies of the few pictures used here under the app's names.

/// A widget is a fixed frame: its type never grows with the text size setting, exactly as the shipping faces.
enum PW {
    static func number(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font {
        .custom(Lagy.outfitFamily, fixedSize: size).weight(weight).monospacedDigit()
    }
    static func display(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .custom(Lagy.outfitFamily, fixedSize: size).weight(weight)
    }
    static func text(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

/// What kind of thing a widget shows: it picks the hue, the clay icon and the character's scene. Read from what the
/// snapshot already carries (the row's hue number, reminder or not, supplement or not); nothing new is stored.
enum PWKind: Equatable {
    case meal, gym, bed, evening, reminder, pills, other
    /// Nothing is left today.
    case done
    /// The plan is not today's, or nobody is signed in.
    case closed

    init(_ thing: WidgetThing, supplement: Bool = false) {
        if thing.isReminder { self = supplement ? .pills : .reminder; return }
        switch thing.hue {
        case 3: self = .meal
        case 2: self = .gym
        case 1: self = .bed
        case 4: self = .evening
        default: self = .other
        }
    }

    /// The kind of the day's next thing, or of the state when nothing is next.
    init(_ day: WidgetDay) {
        if let next = day.next { self = PWKind(next, supplement: day.isSupplement(next)) }
        else { self = day.state == .empty ? .done : .closed }
    }

    /// The area's hue (`kanon.md` §3): a meal honey, the gym rose, the bed violet; the day's own things Ma's teal.
    /// A supplement belongs to Étel.
    var hue: PCHue {
        switch self {
        case .meal, .pills: .food
        case .gym: .load
        case .bed: .lavender
        case .evening, .reminder, .other, .done, .closed: .recovery
        }
    }

    /// The clay icon (`pc-ico-<key>`).
    var icon: String {
        switch self {
        case .meal: "etel"
        case .gym: "edzes"
        case .bed: "bed"
        case .evening, .done: "moon"
        case .reminder: "bell"
        case .pills: "pills"
        case .other, .closed: "sun"
        }
    }

    /// The character's scene (`pc-fig-<scene>`): Atlas, one picture for everyone.
    var scene: String {
        switch self {
        case .meal: "etkezik"
        case .gym: "suly"
        case .bed: "alvas"
        case .evening: "este"
        case .done: "piheno"
        case .reminder, .pills, .other, .closed: "reggel"
        }
    }
}

extension WidgetDay {
    /// A reminder of a supplement group: the thing itself only knows it is a reminder.
    func isSupplement(_ thing: WidgetThing) -> Bool {
        thing.isReminder && reminders.contains { $0.supplement && $0.at == thing.at && $0.title == thing.title }
    }

    /// Up to three reminders: the open ones first, then the ticked ones, shown in clock order (as the shipping face).
    var shownReminders: [WidgetSnapshot.ReminderRow] {
        Array((reminders.filter { !$0.done } + reminders.filter(\.done)).prefix(3)).sorted { $0.at < $1.at }
    }
}

/// A clay icon. On a tinted or clear Home Screen the system repaints the widget in one colour: the picture then keeps
/// its shading without its own colours.
struct PWIcon: View {
    let key: String
    let size: CGFloat
    var body: some View {
        Image("pc-ico-\(key)").resizable().widgetAccentedRenderingMode(.desaturated).scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// The icon on its round bevelled seat (`PCSeatDisc`, #301). The seat is porcelain, so it only exists in full colour.
struct PWSeat: View {
    let key: String
    let hue: PCHue
    var size: CGFloat = 40
    @Environment(\.widgetRenderingMode) private var mode
    var body: some View {
        ZStack {
            if mode == .fullColor { PCSeatDisc(fill: hue.soft, size: size) }
            PWIcon(key: key, size: size * 0.62)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Atlas in the scene of the thing, or the thing's clay icon when the picture is missing. Hidden from VoiceOver; the picture never carries information.
struct PWFigure: View {
    let kind: PWKind
    private var name: String? {
        let n = "pc-fig-\(kind.scene)"
        return UIImage(named: n) == nil ? nil : n
    }
    /// Whether a character picture exists for this thing.
    static func has(_ kind: PWKind) -> Bool { PWFigure(kind: kind).name != nil }

    var body: some View {
        Group {
            if let name {
                Image(name).resizable().widgetAccentedRenderingMode(.desaturated).scaledToFit()
            } else {
                PWSeat(key: kind.icon, hue: kind.hue, size: 72)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The faces are dark like the app, whatever the phone's own setting is, also where the system takes the ground away
/// and puts them on black (StandBy, the night mode).
struct PWAlwaysDark: ViewModifier {
    func body(content: Content) -> some View {
        content.environment(\.colorScheme, .dark)
    }
}

/// A small pressed-in pill for one value („még 1 ó 20 p", „80 kg × 8"), in the hue's text colour.
struct PWPill: View {
    let text: String
    let hue: PCHue
    var font: Font = PW.text(12, .semibold)
    @Environment(\.widgetRenderingMode) private var mode
    var body: some View {
        Text(text).font(font).foregroundStyle(hue.text).lineLimit(1).minimumScaleFactor(0.6)
            .padding(.horizontal, 8).padding(.vertical, 5)
            .background { if mode == .fullColor { PCPressed(radius: 12) } }
    }
}

/// **Whether today is closed** (`mezo-r36n9.635.2`): a small ring that is open while the evening close is ahead and
/// shut with a tick once it is done, with one word. Quiet on purpose: it states, it does not ask.
struct PWDayMark: View {
    let closed: Bool
    @Environment(\.widgetRenderingMode) private var mode
    var body: some View {
        HStack(spacing: 5) {
            ZStack {
                if closed {
                    Circle().fill(mode == .fullColor ? AnyShapeStyle(PCHue.recovery.strong) : AnyShapeStyle(.primary))
                    Image(systemName: "checkmark").font(.system(size: 7.5, weight: .heavy))
                        .foregroundStyle(mode == .fullColor ? AnyShapeStyle(PC.ground) : AnyShapeStyle(.background))
                } else {
                    Circle().trim(from: 0.12, to: 0.88).stroke(PC.ink2, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
            }
            .frame(width: 13, height: 13)
            Text(closed ? WidgetCopy.closedMark : WidgetCopy.openMark).font(PW.text(12, .medium))
                .foregroundStyle(closed ? PC.ink : PC.ink2).lineLimit(1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(closed ? WidgetCopy.dayClosed : "A mai nap még nyitva")
    }
}

/// The glazed pastel a lead card wears (`PCRaised(tint:)` without the relief: the system cuts and lifts a widget).
struct PWTint: View {
    let hue: PCHue
    var body: some View {
        ZStack {
            PC.tile
            hue.tint
            LinearGradient(colors: [PC.sheen, PC.sheen.opacity(0)], startPoint: .topLeading, endPoint: .center)
        }
    }
}

/// The one porcelain ground of every page, at a widget's size.
struct PWGround: View {
    var body: some View {
        ZStack {
            PC.ground
            RadialGradient(colors: [PC.washCool.opacity(0.9), PC.washCool.opacity(0)], center: .topLeading, startRadius: 0, endRadius: 220)
            RadialGradient(colors: [PC.washWarm.opacity(0.8), PC.washWarm.opacity(0)], center: .bottomTrailing, startRadius: 0, endRadius: 220)
        }
    }
}
