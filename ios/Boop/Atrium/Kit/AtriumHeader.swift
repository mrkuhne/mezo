import SwiftUI
import BoopDesign

// The one header of all five main pages: the ATLAS wordmark (always), the page's name, the selected day, the account,
// the page's own extra control if it has one, and the shared week strip. On scroll it settles into one glass row.

struct AtriumHeader: View {
    @Environment(AtriumChrome.self) private var chrome
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let onAccount: () -> Void

    var body: some View {
        let compact = chrome.isCompact
        VStack(spacing: 0) {
            row(compact: compact)
                .frame(height: ATSceneMetrics.headerRow)
            if !compact {
                AtriumWeekStrip()
                    .frame(height: ATSceneMetrics.weekStrip)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, compact ? 10 : 0)
        .background {
            if compact {
                Color.clear.atSlab(Capsule(style: .continuous))
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.18) : ATMotion.nav, value: compact)
        .animation(ATMotion.page, value: chrome.room)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func row(compact: Bool) -> some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: compact ? 0 : 1) {
                if !compact {
                    Text("ATLAS").atWordmark().foregroundStyle(AT.goldDeep)
                        .transition(.opacity)
                        .accessibilityHidden(true)
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if compact {
                        Text("ATLAS").atWordmark().foregroundStyle(AT.goldDeep).accessibilityHidden(true)
                        Circle().fill(AT.gold).frame(width: 3, height: 3).alignmentGuide(.firstTextBaseline) { $0[.bottom] + 3 }
                            .accessibilityHidden(true)
                    }
                    Text(chrome.room.title)
                        .font(.atTitle(compact ? 18 : 32, weight: compact ? .regular : .light, relativeTo: compact ? .headline : .largeTitle))
                        .foregroundStyle(AT.ink)
                        .contentTransition(.interpolate)
                        .id(chrome.room)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 6)))
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityLabel("Atlas, \(chrome.room.title)")
                }
            }
            .padding(.leading, compact ? 14 : AT.margin)
            Spacer(minLength: 4)
            ForEach(chrome.actions[chrome.room] ?? []) { a in
                ATHeaderButton(symbol: a.symbol, label: a.label, bare: compact, action: a.action)
            }
            dayChip(compact: compact)
            ATHeaderButton(symbol: "person", label: "Fiók", bare: compact, action: onAccount)
                .padding(.trailing, compact ? 6 : AT.margin - 4)
        }
    }

    private func dayChip(compact: Bool) -> some View {
        Button { chrome.calendarAsk += 1 } label: {
            HStack(spacing: 6) {
                Image(systemName: "calendar").font(.system(size: 14, weight: .regular))
                Text(chrome.dayChip).font(.subheadline.weight(.medium)).contentTransition(.numericText())
            }
            .foregroundStyle(chrome.isToday ? AT.ink : AT.onSage)
            .padding(.horizontal, 12)
            .frame(minWidth: 44, minHeight: 36)
            .background {
                Capsule(style: .continuous).fill(chrome.isToday ? (compact ? Color.clear : AT.plate) : AT.sage)
                    .overlay { Capsule(style: .continuous).strokeBorder(chrome.isToday ? AT.hairline : .clear, lineWidth: 1) }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(ATPressStyle())
        .animation(ATMotion.component, value: chrome.day)
        .accessibilityLabel("Nap: \(chrome.dayLine)")
        .accessibilityHint("Megnyitja a naptárat")
    }
}

/// A round control of the header: a quiet plate, or bare on the compact glass row.
struct ATHeaderButton: View {
    let symbol: String
    let label: String
    var bare = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 16, weight: .regular)).foregroundStyle(AT.ink)
                .frame(width: 36, height: 36)
                .background {
                    if !bare {
                        Circle().fill(AT.plate).overlay { Circle().strokeBorder(AT.hairline, lineWidth: 1) }
                    }
                }
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(ATPressStyle())
        .accessibilityLabel(label)
    }
}

/// The week of the selected day, the same component on every page; the marks under the days are the page's own.
/// The selected day stands in an arch. A horizontal swipe moves a week.
struct AtriumWeekStrip: View {
    @Environment(AtriumChrome.self) private var chrome
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var pick

    var body: some View {
        let week = chrome.week
        let marks = chrome.marks[chrome.room] ?? [:]
        let future = chrome.allowsFuture[chrome.room] == true
        HStack(spacing: 2) {
            ForEach(week) { d in
                let disabled = d.isFuture && !future
                Button {
                    withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : ATMotion.nav) { chrome.pick(d.date) }
                } label: {
                    VStack(spacing: 3) {
                        Text(d.letter).font(.caption2.weight(.semibold))
                            .foregroundStyle(d.isSelected ? AT.onSage.opacity(0.85) : AT.ink3)
                        Text(d.number).font(.atTitle(18, weight: d.isSelected ? .medium : .regular, relativeTo: .body))
                            .monospacedDigit()
                            .foregroundStyle(d.isSelected ? AT.onSage : (disabled ? AT.ink3.opacity(0.6) : AT.ink))
                        ATDayMarkView(mark: marks[d.ymd] ?? .none, selected: d.isSelected, today: d.isToday)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 11).padding(.bottom, 7)
                    .background {
                        if d.isSelected {
                            ATArch(foot: 10).fill(AT.sage)
                                .overlay { ATArch(foot: 10).strokeBorder(.white.opacity(0.25), lineWidth: 1) }
                                .shadow(color: AT.shade.opacity(0.18), radius: 6, y: 3)
                                .padding(.horizontal, 3)
                                .matchedGeometryEffect(id: "pick", in: pick)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(ATPressStyle(scale: 0.94))
                .disabled(disabled)
                .accessibilityLabel(Self.spoken(d, mark: marks[d.ymd] ?? .none))
                .accessibilityAddTraits(d.isSelected ? [.isSelected] : [])
            }
        }
        .padding(.horizontal, AT.margin - 6)
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 24).onEnded { g in
            guard abs(g.translation.width) > abs(g.translation.height) * 1.4, abs(g.translation.width) > 50 else { return }
            withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : ATMotion.nav) { chrome.shiftWeek(g.translation.width < 0 ? 1 : -1) }
        })
        .sensoryFeedback(.selection, trigger: chrome.day)
    }

    private static func spoken(_ d: AtriumChrome.WeekDay, mark: ATDayMark) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = "MMMM d., EEEE"
        var s = f.string(from: d.date)
        if d.isToday { s += ", ma" }
        switch mark {
        case .done: s += ", van bejegyzés"
        case .planned: s += ", tervezett"
        case .part(let f): s += ", \(Int((f * 100).rounded())) százalék"
        case .none: break
        }
        return s
    }
}

/// The small mark under a day.
struct ATDayMarkView: View {
    let mark: ATDayMark
    let selected: Bool
    let today: Bool
    var body: some View {
        ZStack {
            switch mark {
            case .none:
                Circle().fill(today ? AT.gold : .clear).frame(width: 4, height: 4)
            case .done:
                Circle().fill(selected ? AT.onSage : AT.sage).frame(width: 6, height: 6)
            case .planned:
                Circle().strokeBorder(selected ? AT.onSage : AT.sage, lineWidth: 1.4).frame(width: 7, height: 7)
            case .part(let f):
                ATHalfRing().stroke(selected ? AT.onSage.opacity(0.35) : AT.track, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .frame(width: 14, height: 7)
                ATHalfRing(fraction: f).stroke(selected ? AT.onSage : AT.sage, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .frame(width: 14, height: 7)
            }
        }
        .frame(width: 16, height: 9)
        .overlay(alignment: .bottom) {
            if today, mark != .none { Circle().fill(AT.gold).frame(width: 3, height: 3).offset(y: 5) }
        }
        .accessibilityHidden(true)
    }
}
