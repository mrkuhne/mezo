import SwiftUI
import BoopCore
import BoopDesign

// Napló in the Graphite look (mezo-r36n9.419, reference `ref-naplo.jpg`): the same day, the same stores and the same
// actions as `NaploPage`'s shipped blocks — only the forms differ. Nothing here reads or writes data on its own.

/// „2026. dec. 12., szombat" from the ledger's day key.
@MainActor func naploGrDate(_ ymd: String, calendar: Calendar) -> String {
    guard let d = NaploCatchUpModel.noon(ymd, calendar: calendar) else { return ymd }
    return maGrDate(d)
}

// MARK: - Head

/// The page's head: the brand line, „Napló", its one line, then the date (opens the calendar) with the day arrows.
struct NaploGrHead: View {
    let date: String
    let enabled: Bool
    let canNext: Bool
    let onCalendar: () -> Void
    /// −1 = the day before, +1 = the day after.
    let onStep: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GRBrandLine().padding(.bottom, 10)
            Text("Napló").font(.grTitle(34, relativeTo: .largeTitle)).foregroundStyle(GR.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Napi ritmusod, szokásaid és tapasztalataid.").font(.subheadline).foregroundStyle(GR.ink2)
                .padding(.top, 2).padding(.trailing, typeSize.isAccessibilitySize ? 0 : 80)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 2) {
                Button(action: onCalendar) {
                    HStack(spacing: 12) {
                        Image(systemName: "calendar").font(.title3).foregroundStyle(GR.ink)
                        Text(date).font(ATType.display(17, .medium, relativeTo: .body)).foregroundStyle(GR.ink)
                            .multilineTextAlignment(.leading).lineLimit(3).minimumScaleFactor(0.6)
                    }
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(GRPress())
                .disabled(!enabled)
                .accessibilityLabel("Naptár, \(date)")
                .accessibilityHint("Másik nap választása")
                Spacer(minLength: 8)
                arrow("chevron.left", "Előző nap", on: enabled) { onStep(-1) }
                arrow("chevron.right", "Következő nap", on: enabled && canNext) { onStep(1) }
            }
            .padding(.top, 12)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .topTrailing) {
            // the living form: a ribbon out of the top corner, off the page's edge
            if !typeSize.isAccessibilitySize {
                GRArt("flow-day", alignment: .topTrailing)
                    .frame(width: 300, height: 300)
                    .mask { LinearGradient(colors: [.clear, .black], startPoint: .init(x: 0.1, y: 0.9), endPoint: .init(x: 0.6, y: 0.35)) }
                    .offset(x: 96, y: -118)
            }
        }
    }

    private func arrow(_ symbol: String, _ label: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.body.weight(.semibold)).foregroundStyle(on ? GR.ink : GR.ink3.opacity(0.5))
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(GRPress())
        .disabled(!on)
        .accessibilityLabel(label)
    }
}

// MARK: - The four check-ins

/// „A nap négy bejelentkezése": four engraved moments on one flowing line, each with its state, and the open one's
/// button. The same moments, taps, catch-up and detail as the shipped scene.
struct NaploGrFour: View {
    let moments: [DayFour.Moment]
    let calendar: Calendar
    let checkIns: [LedgerCheckIn]
    let detail: (LedgerCheckIn) -> AnyView
    let onNow: (String) -> Void
    let onCatchUp: (String) -> Void
    var onNew: (() -> Void)? = nil
    @State private var selected: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    private static let art: [String: String] = ["06:30": "sunrise", "10:00": "sun", "14:00": "sun-cloud", "20:00": "moon"]

    private var done: Int { moments.filter { if case .done = $0.state { true } else { false } }.count }
    private var open: DayFour.Moment? { moments.first { $0.state == .now } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            GRSectionHead("A nap négy bejelentkezése", size: 19.5) {
                Text("\(done)/4 kész").font(ATType.display(16, .medium, relativeTo: .subheadline)).foregroundStyle(GR.forest)
            }
            let big = typeSize.isAccessibilitySize
            let columns = big
                ? [GridItem(.flexible(), alignment: .top), GridItem(.flexible(), alignment: .top)]
                : Array(repeating: GridItem(.flexible(), spacing: 4, alignment: .top), count: 4)
            LazyVGrid(columns: columns, alignment: .center, spacing: 16) {
                ForEach(moments) { moment($0) }
            }
            .background(alignment: .top) {
                // the day's line under the four drawings
                if !big { NaploGrDayLine().frame(height: 44).padding(.horizontal, -GR.margin).offset(y: 34) }
            }

            if let slot = selected, let c = checkIns.filter({ $0.slot == slot }).max(by: { $0.capturedAt < $1.capturedAt }) {
                detail(c).transition(.opacity)
            } else if done > 0 {
                Text("Koppints egy kész bejelentkezésre a válaszaidért.").font(.footnote).foregroundStyle(GR.ink2)
            }

            if let open {
                Button { onNow(open.slot) } label: {
                    GRCapsuleLabel("Most kitöltöm · \(open.title)", kind: .action, size: .large, arrow: "arrow.right", wide: true)
                }
                .buttonStyle(GRPress())
                .accessibilityHint("Elindítja a \(open.title.lowercased())i bejelentkezést")
            } else if let onNew {
                Button(action: onNew) { GRCapsuleLabel("Új bejelentkezés", kind: .outline, icon: "plus") }
                    .buttonStyle(GRPress())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.easeInOut(duration: 0.25), value: selected)
    }

    @ViewBuilder private func moment(_ m: DayFour.Moment) -> some View {
        let isDone: Bool = { if case .done = m.state { true } else { false } }()
        let live = isDone || m.state == .now
        VStack(spacing: 6) {
            GRArt(Self.art[m.slot] ?? "sun")
                .frame(width: 74, height: 62)
                .opacity(live ? 1 : 0.5)
                .overlay(alignment: .bottom) {
                    if selected == m.slot { Capsule().fill(GR.forest).frame(width: 26, height: 3).offset(y: 5) }
                }
            Text(m.title).font(ATType.display(16, .demi, relativeTo: .subheadline)).foregroundStyle(GR.ink)
                .padding(.top, 4)
            switch m.state {
            case .done(let time, let energy):
                state(.done, "Kész", GR.ink2)
                Text(naploTime(time, calendar: calendar) + (energy.map { "\nenergia \($0)" } ?? ""))
                    .font(.caption2).foregroundStyle(GR.ink2).multilineTextAlignment(.center)
            case .missed(let catchUp):
                state(.missed, "Kimaradt", GR.ink2)
                if catchUp {
                    Button { onCatchUp(m.slot) } label: { GRCapsuleLabel("Pótlom", kind: .outline, size: .small) }
                        .buttonStyle(GRPress())
                        .padding(.top, 2)
                }
            case .now:
                state(.open, "Esedékes", GR.forest)
            case .upcoming(let when):
                state(.later, "Később", GR.ink2)
                Text(when).font(.caption2).foregroundStyle(GR.ink2).multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { if isDone { selected = selected == m.slot ? nil : m.slot } }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(a11y(m))
        .accessibilityAddTraits(isDone ? .isButton : [])
    }

    private func state(_ mark: GRStateMark.State, _ word: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            GRStateMark(mark, size: 15)
            Text(word).font(.caption).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.8)
        }
    }

    private func a11y(_ m: DayFour.Moment) -> String {
        switch m.state {
        case .done(let time, let energy):
            "\(m.title): kész \(naploTime(time, calendar: calendar))-kor" + (energy.map { ", energia \($0)" } ?? "")
        case .missed(let catchUp): "\(m.title): kimaradt" + (catchUp ? ", pótolható" : "")
        case .now: "\(m.title): most kitölthető"
        case .upcoming(let when): "\(m.title): \(when)"
        }
    }
}

/// The day's line: two fine strokes rolling across the page under the four moments.
private struct NaploGrDayLine: View {
    var body: some View {
        Canvas { ctx, size in
            for (i, tone) in [GR.petrol.opacity(0.55), GR.sage.opacity(0.7), GR.ocean.opacity(0.35)].enumerated() {
                var p = Path()
                let shift = Double(i) * 0.9
                let steps = 60
                for s in 0...steps {
                    let x = Double(s) / Double(steps)
                    let y = 0.5 + 0.30 * sin(x * .pi * 2.6 + shift) + 0.10 * sin(x * .pi * 6.1 + shift * 2)
                    let pt = CGPoint(x: x * size.width, y: y * size.height)
                    if s == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                }
                ctx.stroke(p, with: .color(tone), lineWidth: i == 0 ? 1.4 : 1)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - The day's averages

/// „A napod átlaga": one card per answer — the drawing, the day's average against the week, the four moments' values.
struct NaploGrAverages: View {
    let items: [NaploDayAverage]

    private static let art: [String: String] = ["energy": "nautilus", "mood": "ginkgo", "stress": "brain", "body": "muscle"]
    private static let momentNames = ["Reggel", "Délben", "Délután", "Este"]

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                GRSectionHead("A napod átlaga")
                VKSceneCarousel(items: items, widthFraction: 0.94, height: 214, inset: GR.margin) { slide($0) }
            }
        }
    }

    private func slide(_ a: NaploDayAverage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 14) {
                GRArt(Self.art[a.id] ?? "nautilus").frame(width: 96, height: 104)
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                Rectangle().fill(GR.rule).frame(width: 1).padding(.vertical, 6)
                VStack(alignment: .leading, spacing: 2) {
                    Text(a.title).font(ATType.display(17, .demi, relativeTo: .headline)).foregroundStyle(GR.ink)
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(a.day.map(naploOneDecimal) ?? "–").font(.grFigure(42)).foregroundStyle(GR.ink)
                            .monospacedDigit().minimumScaleFactor(0.7).lineLimit(1)
                        Text("/ 10").font(.title3).foregroundStyle(GR.ink2)
                    }
                    if let v = a.versusWeek {
                        Text(v.text).font(.footnote.weight(.medium)).foregroundStyle(v.good ? GR.forest : GR.alert)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
            GRRule()
            HStack(spacing: 0) {
                ForEach(Array(zip(Self.momentNames, a.moments).enumerated()), id: \.offset) { i, p in
                    if i > 0 { Rectangle().fill(GR.rule).frame(width: 1, height: 30) }
                    VStack(spacing: 2) {
                        Text(p.0).font(.caption).foregroundStyle(GR.ink2).lineLimit(1).minimumScaleFactor(0.75)
                        Text(p.1.map(String.init) ?? "–").font(ATType.display(18, .medium, relativeTo: .body))
                            .foregroundStyle(p.1 == nil ? GR.ink3 : GR.ink).monospacedDigit()
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .grCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(a11y(a))
    }

    private func a11y(_ a: NaploDayAverage) -> String {
        var parts = ["\(a.title): napi átlag \(a.day.map(naploOneDecimal) ?? "nincs")"]
        if let v = a.versusWeek { parts.append(v.text) }
        for (m, v) in zip(Self.momentNames, a.moments) { parts.append("\(m) \(v.map(String.init) ?? "nincs")") }
        return parts.joined(separator: ", ")
    }
}

// MARK: - A section head on a soft wash

/// „Kézi rögzítés": the head on a soft green wash with fine contours, edge to edge, melting into the canvas.
struct NaploGrBandHead: View {
    let title: String
    var body: some View {
        Text(title).font(.grTitle(23)).foregroundStyle(GR.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 26).padding(.bottom, 6)
            .background {
                ZStack {
                    LinearGradient(colors: [GR.washGreen, GR.washGreen.opacity(0)], startPoint: .top, endPoint: .bottom)
                    GRContours(lines: 6, seed: 2.2, amplitude: 10, color: GR.sage.opacity(0.45))
                        .mask { LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .init(x: 0.7, y: 0.5)) }
                }
                .padding(.horizontal, -GR.margin)
                .mask { LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.3),
                                               .init(color: .black, location: 0.7), .init(color: .clear, location: 1)],
                                       startPoint: .top, endPoint: .bottom).padding(.horizontal, -GR.margin) }
                .accessibilityHidden(true)
            }
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - The journal

/// „Mai bejegyzések": the line to write with „Mentés", then the day's lines, each beside a green bar.
struct NaploGrJournal: View {
    let lines: [LedgerJournal]
    let calendar: Calendar
    @Binding var draft: String
    var typing: FocusState<Bool>.Binding
    let saving: Bool
    let problem: String?
    let onSave: () -> Void
    let onLonger: () -> Void
    var isToday = true

    private var shown: [LedgerJournal] {
        lines.filter { !($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { $0.capturedAt > $1.capturedAt }
    }
    private var words: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if isToday {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .bottom, spacing: 10) { field; save }
                    VStack(alignment: .leading, spacing: 10) { field; save }
                }
                Button(action: onLonger) { GRCapsuleLabel("Másik napra", kind: .quiet, size: .small, icon: "calendar", tone: GR.ink) }
                    .buttonStyle(GRPress())
            } else {
                Button(action: onLonger) { GRCapsuleLabel("Hozzáírás", kind: .outline, icon: "square.and.pencil") }
                    .buttonStyle(GRPress())
            }
            if let problem { Text(problem).font(.footnote).foregroundStyle(GR.alert) }
            if shown.isEmpty {
                Text(isToday ? "Ma még nincs napló-sor." : "Erre a napra nincs napló-sor.").font(.footnote).foregroundStyle(GR.ink2)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(shown.enumerated()), id: \.element.id) { i, line in
                        if i > 0 { GRRule() }
                        row(line)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var field: some View {
        TextField("", text: $draft, prompt: Text("Mi történt ma?").foregroundStyle(GR.ink2), axis: .vertical)
            .lineLimit(1...6)
            .font(.body).foregroundStyle(GR.ink)
            .focused(typing)
            .padding(.horizontal, 14).padding(.vertical, 12)
            .frame(minHeight: 48)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GR.porcelain)
                    .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(GR.ink3.opacity(0.55), lineWidth: 1) }
            }
            .accessibilityLabel("Napló sor")
    }

    private var save: some View {
        Button(action: onSave) { GRCapsuleLabel(saving ? "Mentés…" : "Mentés", kind: .go) }
            .buttonStyle(GRPress())
            .disabled(words.isEmpty || saving)
            .opacity(words.isEmpty || saving ? 0.55 : 1)
    }

    private func row(_ line: LedgerJournal) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Capsule().fill(GR.forest).frame(width: 3)
            VStack(alignment: .leading, spacing: 4) {
                Text(naploTime(line.capturedAt, calendar: calendar)).font(.footnote).monospacedDigit().foregroundStyle(GR.ink2)
                Text(line.text ?? "").font(.body).foregroundStyle(GR.ink).lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if line.pending {
                Image(systemName: "icloud.slash").font(.footnote).foregroundStyle(GR.ink2)
                    .accessibilityLabel("Még nincs elküldve")
            }
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}
