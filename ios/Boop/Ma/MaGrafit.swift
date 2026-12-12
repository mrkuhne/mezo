import SwiftUI
import BoopCore
import BoopDesign

// Atlas — Graphite & Living Forms (mezo-r36n9.419): the Ma page's own parts in the final look — the head with the
// account emblem, the three open gauges, and Atlas's message as a frameless narrative with the flow drawing behind
// it. Same data, same actions and destinations as the other looks (`MaPage` feeds them).

/// „2026. dec. 12., szombat".
func maGrDate(_ date: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "hu_HU")
    f.dateFormat = "yyyy. MMM d., EEEE"
    return f.string(from: date)
}

/// A past day's own name as the page title („Csütörtök").
func maGrWeekday(_ date: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "hu_HU")
    f.dateFormat = "EEEE"
    let s = f.string(from: date)
    return s.prefix(1).uppercased() + s.dropFirst()
}

/// The head of Ma: the account emblem, „Ma" with the date under it (opens the calendar), the calendar button.
struct MaGrHeader: View {
    let pastDay: Date?
    let onAccount: () -> Void
    let onCalendar: () -> Void
    let onToday: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 14) {
                Button(action: onAccount) { GRAccountEmblem() }
                    .buttonStyle(GRPress())
                    .accessibilityLabel("Fiók")
                Button(action: onCalendar) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(pastDay.map(maGrWeekday) ?? "Ma").font(.grTitle(30, relativeTo: .title)).foregroundStyle(GR.ink)
                        HStack(spacing: 6) {
                            Text(maGrDate(pastDay ?? Date())).font(.subheadline).foregroundStyle(GR.ink)
                            Image(systemName: "chevron.down").font(.caption.weight(.semibold)).foregroundStyle(GR.ink2)
                        }
                    }
                    .frame(minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(GRPress())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(pastDay == nil ? "Ma, \(maGrDate(Date()))" : maGrDate(pastDay!))
                .accessibilityHint("Megnyitja a naptárat")
                .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Button(action: onCalendar) {
                    Image(systemName: "calendar").font(.title2.weight(.regular)).foregroundStyle(GR.ink)
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(GRPress())
                .accessibilityLabel("Naptár")
            }
            if pastDay != nil {
                Button(action: onToday) { GRCapsuleLabel("Vissza a mai napra", kind: .outline, size: .small, icon: "arrow.uturn.backward") }
                    .buttonStyle(GRPress())
            }
        }
        .padding(.top, 6)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }
}

/// The account button's face: the engraved bust in a ring (a person glyph until the drawing is there).
struct GRAccountEmblem: View {
    var size: CGFloat = 52
    var body: some View {
        ZStack {
            Circle().fill(GR.washStone)
            if GRArtStore.has("bust") {
                GRArt("bust").padding(.top, 4).padding(.horizontal, 1).offset(y: 5)
            } else {
                Image(systemName: "person").font(.title3).foregroundStyle(GR.ink)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay { Circle().strokeBorder(GR.rule, lineWidth: 1) }
        .contentShape(Circle())
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

extension SportKind {
    /// The sport's engraved motif in the Graphite family.
    var grArt: String {
        switch self {
        case .volleyball: "volleyball"
        case .running: "shoe"
        case .cross: "kettlebell"
        case .trx: "rings"
        case .bike: "bicycle"
        case .swim: "goggles"
        case .football: "football"
        case .basketball: "basketball"
        case .tennis: "tennis"
        case .hike: "boot"
        case .other: "stopwatch"
        }
    }
}

extension ScoreKind {
    /// The score's hue in the Graphite look.
    var grTone: GRTone {
        switch self { case .terheles: .ocean; case .regeneracio: .forest; case .alvas: .petrol }
    }
}

/// The three daily scores as open gauges in one row, thin rules between them. Each opens its score page.
struct MaGrGauges: View {
    let rings: [ScoreRing]
    let waiting: Bool
    let enabled: Bool
    let onScore: (ScoreKind) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(rings.enumerated()), id: \.element.id) { i, ring in
                if i > 0 { Rectangle().fill(GR.rule).frame(width: 1, height: 96).padding(.top, 14).accessibilityHidden(true) }
                Button { onScore(ring.kind) } label: { gauge(ring) }
                    .buttonStyle(GRPress())
                    .vkZoomSource(ShellPage.score(ring.kind))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(waiting ? "\(ring.kind.title), töltöm" : ring.accessibility)
                    .accessibilityHint("Megnyitja a \(ring.kind.title) részleteit")
                    .accessibilityAddTraits(.isButton)
                    .disabled(!enabled)
            }
        }
    }

    private func gauge(_ ring: ScoreRing) -> some View {
        VStack(spacing: 2) {
            GROpenGauge(value: ring.percent.map { min(Double($0), 100) / 100 }, figure: ring.percent.map { "\($0)" } ?? "–",
                        tone: ring.kind.grTone, size: typeSize.isAccessibilitySize ? 92 : 100)
            Text(ring.kind.title).font(ATType.display(16.5, .bold, relativeTo: .subheadline)).foregroundStyle(GR.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            if waiting { VKBone(62, height: 10).vkShimmer().padding(.top, 4) } else {
                Text(ring.caption).font(.footnote).foregroundStyle(GR.ink2)
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 2)
        .contentShape(Rectangle())
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// Atlas's message with no frame: the headline, the text and „Beszéljük meg" on the left, the flow drawing rising on
/// the right and running off the page. Under it, between hairlines, „Atlas a tegnapodról" when yesterday's text exists.
struct MaGrNarrative: View {
    let title: String
    let text: String
    let time: String?
    var today = true
    var row: VKBoopCardRow? = nil
    var onRow: () -> Void = {}
    let onOpen: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The drawing by the time of day (a different abstract form for the morning, the day and the evening).
    static func flow(hour: Int) -> String {
        switch hour { case 4..<11: "flow-morning"; case 11..<18: "flow-day"; default: "flow-evening" }
    }

    var body: some View {
        let big = typeSize.isAccessibilitySize
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 14) {
                    if let time {
                        Text(today ? "ATLAS · MA \(time)" : "ATLAS · \(time)").font(.grEyebrow).tracking(1.6).foregroundStyle(GR.forest)
                    }
                    Text(title).font(.grTitle(33, relativeTo: .largeTitle)).foregroundStyle(GR.ink)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Text(text).font(.body).lineSpacing(3).foregroundStyle(GR.ink)
                        .multilineTextAlignment(.leading).lineLimit(big ? 9 : 7)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.trailing, big ? 0 : 96)
                    GRCapsuleLabel("Beszéljük meg", kind: .action, arrow: "arrow.right").padding(.top, 4)
                        .accessibilityHidden(true)
                }
                .padding(.top, 30).padding(.bottom, 26)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(GRPress())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Atlas üzenete: \(title). \(text)")
            .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
            .accessibilityAddTraits(.isButton)
            if let row {
                GRRule()
                Button(action: onRow) {
                    HStack(spacing: 12) {
                        Image(systemName: "sparkle").font(.body).foregroundStyle(GR.ink).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Atlas a tegnapodról").font(ATType.display(16.5, .demi, relativeTo: .subheadline)).foregroundStyle(GR.ink)
                            Text(row.subtitle).font(.footnote).foregroundStyle(GR.ink2).lineLimit(2).multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 8)
                        GRRowChevron()
                    }
                    .padding(.vertical, 13).frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(GRPress())
                .accessibilityElement(children: .combine)
                .accessibilityHint("Megnyitja Atlas rövid értékelését a tegnapi napról")
            }
        }
        .background(alignment: .topTrailing) {
            // the living form: behind the text's right side, off the page's edge, up behind the gauges
            GRArt(Self.flow(hour: Calendar.current.component(.hour, from: BoopClock.now())), alignment: .trailing)
                .frame(width: 330, height: 470)
                .opacity(big ? 0.45 : 1)
                .mask { LinearGradient(colors: [.clear, .black, .black], startPoint: .leading, endPoint: .init(x: 0.55, y: 0.5)) }
                .offset(x: 70, y: -40)
        }
    }
}

extension SzExpertKey {
    /// The expert's engraved motif in the Graphite family (the app's real experts, not the mock-up's).
    var grArt: String {
        switch self {
        case .edzo: "whistle"
        case .szomnologus: "moon"
        case .taplalkozo: "pomegranate"
        case .pszichologus: "brain"
        case .doki: "stethoscope"
        case .drill: "stopwatch"
        case .antropologus: "handaxe"
        default: "armillary"
        }
    }
}
