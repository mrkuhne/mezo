import SwiftUI
import BoopDesign

// The one header of all five main pages (owner, 2026-12-13: „A header legyen nagyon rövid, egy sor kb: app név, naptár
// ikon és beállítások, és egyből jöjjön alatta a tartalom vagy napválasztó"): one short row — the ATLAS wordmark, the
// calendar, the account — and the shared week strip right under it. No page title and no date line, not even on
// scroll; the page's name is spoken to VoiceOver and shown in the bar. On scroll the strip folds away and the row
// settles into one glass capsule.

struct AtriumHeader: View {
    @Environment(AtriumChrome.self) private var chrome
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let onAccount: () -> Void

    var body: some View {
        let compact = chrome.isCompact
        VStack(spacing: 0) {
            row(compact: compact)
                .frame(height: ATSceneMetrics.headerRow)
                .background {
                    if compact {
                        Color.clear.atSlab(Capsule(style: .continuous))
                            .padding(.horizontal, 12).padding(.vertical, 2)
                            .transition(.opacity)
                    }
                }
            if !compact && chrome.stripShown(chrome.room) {
                AtriumWeekStrip()
                    .frame(height: ATSceneMetrics.weekStrip)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        // compact: the floor scrolls under the header, so a soft veil of the floor's colour keeps the row legible
        .background(alignment: .top) {
            if compact {
                let total = chrome.topInset + ATSceneMetrics.headerRow + 30
                let solid = (chrome.topInset + ATSceneMetrics.headerRow - 2) / total
                Rectangle().fill(.ultraThinMaterial)
                    .overlay(AT.floor.opacity(0.62))
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: solid),
                                                 .init(color: .clear, location: 1)],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(height: total)
                    .offset(y: -chrome.topInset)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.18) : ATMotion.nav, value: compact)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private func row(compact: Bool) -> some View {
        HStack(alignment: .center, spacing: 4) {
            Text("ATLAS").atWordmark().foregroundStyle(AT.goldDeep)
                .padding(.leading, compact ? 28 : AT.margin)
                .accessibilityLabel("Atlas, \(chrome.room.title)")
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 4)
            calendarButton(compact: compact)
            ATHeaderButton(symbol: "gearshape", label: "Beállítások és fiók", bare: compact, action: onAccount)
                .padding(.trailing, compact ? 18 : AT.margin - 4)
        }
    }

    /// The calendar. On another day than today it turns sage, so the chosen day is never hidden, even when the week
    /// strip is folded away; its label says which day it is.
    private func calendarButton(compact: Bool) -> some View {
        let away = !chrome.isToday
        return Button { chrome.calendarAsk += 1 } label: {
            Image(systemName: "calendar").font(.system(size: 16, weight: .regular))
                .foregroundStyle(away ? AT.onSage : AT.ink)
                .frame(width: 36, height: 36)
                .background {
                    if away {
                        Circle().fill(AT.sage)
                    } else if !compact {
                        Color.clear.atSlab(Circle(), lift: 0.3)
                    }
                }
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(ATPressStyle())
        .animation(ATMotion.component, value: away)
        .accessibilityLabel("Naptár, \(chrome.dayLine)")
        .accessibilityHint("Másik nap választása")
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
                    if !bare { Color.clear.atSlab(Circle(), lift: 0.3) }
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
                            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(AT.sage)
                                .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white.opacity(0.35), lineWidth: 1) }
                                .shadow(color: AT.shade.opacity(0.18), radius: 6, y: 3)
                                .padding(.horizontal, 4)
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
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .atSlab(radius: 22, lift: 0.5)
        .padding(.horizontal, AT.margin)
        .padding(.vertical, 2)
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
