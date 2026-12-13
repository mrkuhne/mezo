import SwiftUI

// The week as an ice core (fúrómag): one frosted tube of seven bands. Each band fills from the bottom with that
// day's mark for the page it is on (how full the day was, meals logged, check-ins, a workout, a weigh-in), the
// chosen day is the filled azure lens that slides along the tube. One component for all five main pages.

/// One day of the core.
public struct GLCoreDay: Identifiable, Sendable, Equatable {
    /// `yyyy-MM-dd`.
    public let id: String
    public let letter: String
    public let number: String
    public var isToday: Bool
    public var isSelected: Bool
    /// The day cannot be opened (a future day on a page that has no future).
    public var isLocked: Bool
    /// 0…1: how high the band's fill stands; nil = nothing to show.
    public var level: Double?
    /// A small bead under the number (the page's second fact: a sport session, a weigh-in, an entry).
    public var dot: Bool
    /// Something planned did not happen (a missed workout or sport session): the bead turns amber, the one warm signal.
    public var missed: Bool
    public var accessibility: String
    public init(id: String, letter: String, number: String, isToday: Bool = false, isSelected: Bool = false,
                isLocked: Bool = false, level: Double? = nil, dot: Bool = false, missed: Bool = false, accessibility: String) {
        self.id = id; self.letter = letter; self.number = number; self.isToday = isToday; self.isSelected = isSelected
        self.isLocked = isLocked; self.level = level; self.dot = dot; self.missed = missed; self.accessibility = accessibility
    }
}

public struct GLCore: View {
    let days: [GLCoreDay]
    var tint: GLTint
    let onPick: (String) -> Void
    /// A swipe along the tube: −1 = the week before, +1 = the week after.
    var onWeek: ((Int) -> Void)?
    @Namespace private var ns
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(days: [GLCoreDay], tint: GLTint = .ma, onPick: @escaping (String) -> Void, onWeek: ((Int) -> Void)? = nil) {
        self.days = days; self.tint = tint; self.onPick = onPick; self.onWeek = onWeek
    }

    private var height: CGFloat { typeSize.isAccessibilitySize ? 84 : 66 }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(days) { day in band(day) }
        }
        .padding(4)
        .frame(height: height)
        .background { GLFrost(radius: height / 2, level: .regular) }
        .clipShape(Capsule())
        .contentShape(.capsule)
        .gesture(DragGesture(minimumDistance: 24).onEnded { g in
            guard let onWeek, abs(g.translation.width) > abs(g.translation.height) * 1.4, abs(g.translation.width) > 44 else { return }
            onWeek(g.translation.width < 0 ? 1 : -1)
        })
        .sensoryFeedback(.selection, trigger: days.first(where: \.isSelected)?.id)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private func band(_ day: GLCoreDay) -> some View {
        Button {
            guard !day.isLocked else { return }
            withAnimation(GLMotion.pick(GLMotion.component, reduce: reduce)) { onPick(day.id) }
        } label: {
            ZStack(alignment: .bottom) {
                // the band's fill — the core's layer for that day
                if let level = day.level, !day.isSelected {
                    GeometryReader { geo in
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(LinearGradient(colors: [tint.strong.opacity(0.30), tint.soft.opacity(0.16)],
                                                 startPoint: .bottom, endPoint: .top))
                            .frame(height: max(5, (geo.size.height - 8) * CGFloat(min(max(level, 0), 1))))
                            .frame(maxHeight: .infinity, alignment: .bottom)
                            .padding(.horizontal, 5).padding(.bottom, 4)
                    }
                }
                if day.isSelected {
                    Capsule()
                        .fill(LinearGradient(colors: [GL.fillA, GL.fillB], startPoint: .top, endPoint: .bottom))
                        .overlay(Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.05)],
                                                                       startPoint: .top, endPoint: .bottom), lineWidth: 1))
                        .shadow(color: GL.fillA.opacity(0.35), radius: 8, x: 0, y: 4)
                        .matchedGeometryEffect(id: "lens", in: ns)
                }
                VStack(spacing: 3) {
                    Text(day.letter).font(GLType.text(11, .bold, relativeTo: .caption2))
                        .foregroundStyle(day.isSelected ? GL.onFill.opacity(0.86) : GL.ink3)
                    Text(day.number).font(GLType.display(17, .semibold, relativeTo: .body)).monospacedDigit()
                        .foregroundStyle(day.isSelected ? GL.onFill : (day.isToday ? GL.azure : GL.ink))
                    // the bead means only the page's second fact; today is told by the azure number
                    Circle().fill(day.missed ? GL.amber : (day.isSelected ? GL.onFill : tint.strong))
                        .frame(width: day.missed ? 5 : 4, height: day.missed ? 5 : 4)
                        .opacity(day.dot || day.missed ? 1 : 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .opacity(day.isLocked ? 0.38 : 1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(day.isLocked)
        .accessibilityLabel(day.accessibility)
        .accessibilityAddTraits(day.isSelected ? .isSelected : [])
        // the swipe's VoiceOver twin: change the week from any day
        .accessibilityActions {
            if let onWeek {
                Button("Előző hét") { onWeek(-1) }
                Button("Következő hét") { onWeek(1) }
            }
        }
    }
}
