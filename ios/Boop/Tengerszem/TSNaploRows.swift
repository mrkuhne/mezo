import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Tengerszem — the Napló face's averages and deep-dive rows (design experiment `mezo-r36n9.432`), split
// from `TSNaploParts.swift`. Pure drawing fed by the host; the only state is a fold's open flag.

// MARK: - A napod átlaga

/// The host's day averages without the carousel: per answer the day's mean against the week, and the four moments as
/// stones (`TSBars`, 0…10) with the week's mean as a dashed waterline over them; every number also in text.
struct TSNaploAverages: View {
    let items: [NaploDayAverage]
    @Environment(\.dynamicTypeSize) private var typeSize
    private static let moments = ["Reggel", "Délben", "Délután", "Este"]

    var body: some View {
        TSPanel("A napod átlaga") {
            VStack(alignment: .leading, spacing: 12) {
                Text(items.contains(where: { $0.week != nil })
                     ? "A nap négy pillanata; a szaggatott vonal a heti átlagod."
                     : "A nap négy pillanata.")
                    .font(TSType.small).foregroundStyle(TS.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(items) { a in block(a) }
            }
        }
    }

    private func block(_ a: NaploDayAverage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) { title(a); figure(a) }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    title(a)
                    Spacer(minLength: 8)
                    figure(a)
                }
            }
            if let v = a.versusWeek {
                Text(v.text).font(TSType.labelStrong).foregroundStyle(v.good ? TS.sageText : TS.blushText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            stones(a)
            momentValues(a)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(a))
    }

    private func title(_ a: NaploDayAverage) -> some View {
        Text(a.title).font(TSType.bodyStrong).foregroundStyle(TS.ink)
    }

    private func figure(_ a: NaploDayAverage) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(a.day.map(naploOneDecimal) ?? "–").font(TSType.numberS).foregroundStyle(TS.ink)
                .contentTransition(.numericText())
            Text("/ 10 · napi átlag").font(TSType.small).foregroundStyle(TS.ink2)
        }
    }

    /// Soft rounded bars, one per moment (0…10), the week's mean as a dashed line over them.
    private func stones(_ a: NaploDayAverage) -> some View {
        let height: CGFloat = 56
        return HStack(alignment: .bottom, spacing: 0) {
            ForEach(Array(a.moments.enumerated()), id: \.offset) { _, v in
                Capsule()
                    .fill(v == nil ? TS.ink3.opacity(0.15) : TS.sky.opacity(0.85))
                    .frame(width: 14, height: max(height * CGFloat(min(max(Double(v ?? 0) / 10, 0), 1)), 6))
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .frame(height: height, alignment: .bottom)
        .overlay {
            if let week = a.week {
                GeometryReader { g in
                    let y = g.size.height * (1 - CGFloat(min(max(week / 10, 0), 1)))
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: y))
                        p.addLine(to: CGPoint(x: g.size.width, y: y))
                    }
                    .stroke(TS.ink2.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                }
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder private func momentValues(_ a: NaploDayAverage) -> some View {
        let pairs = Array(zip(Self.moments, a.moments))
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(pairs.enumerated()), id: \.offset) { _, p in
                    HStack {
                        Text(p.0).font(TSType.label).foregroundStyle(TS.ink2)
                        Spacer(minLength: 8)
                        Text(p.1.map { "\($0)" } ?? "–").font(TSType.labelStrong).monospacedDigit().foregroundStyle(TS.ink)
                    }
                }
            }
        } else {
            HStack(spacing: 0) {
                ForEach(Array(pairs.enumerated()), id: \.offset) { _, p in
                    VStack(spacing: 1) {
                        Text(p.1.map { "\($0)" } ?? "–").font(TSType.labelStrong).monospacedDigit()
                            .foregroundStyle(p.1 == nil ? TS.ink2 : TS.ink)
                        Text(p.0).font(TSType.small).foregroundStyle(TS.ink2)
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func spoken(_ a: NaploDayAverage) -> String {
        var parts = ["\(a.title): napi átlag \(a.day.map(naploOneDecimal) ?? "nincs")"]
        if let v = a.versusWeek { parts.append(v.text) }
        for (m, v) in zip(Self.moments, a.moments) { parts.append("\(m) \(v.map { "\($0)" } ?? "nincs")") }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Deep dive: folds and rows

/// A glass panel whose small caps title opens and closes it; it keeps its own open state (the face is an extension of
/// the host and has no state of its own).
struct TSNaploFold<Content: View>: View {
    private let title: String
    private let content: Content
    @State private var open: Bool
    @Environment(\.accessibilityReduceMotion) private var still

    init(_ title: String, startOpen: Bool = false, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
        self._open = State(initialValue: startOpen)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                withAnimation(still ? nil : TSMotion.component) { open.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Text(title).tsPanelTitle().multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(TS.ink3)
                        .rotationEffect(.degrees(open ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .frame(minHeight: TS.touch)
                .contentShape(Rectangle())
            }
            .buttonStyle(TSPressStyle(tick: false))
            .accessibilityAddTraits(.isHeader)
            .accessibilityValue(open ? "nyitva" : "csukva")
            .accessibilityHint(open ? "Összecsukja" : "Kinyitja")
            if open {
                content.transition(still ? .opacity : .opacity.combined(with: .offset(y: -6)))
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 6)
        .padding(.bottom, open ? 10 : 0)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tsGlass(in: RoundedRectangle(cornerRadius: TS.rCard, style: .continuous), .pane)
    }
}

/// A VoiceOver action of a row whose own controls are folded into one element.
struct TSNaploAction: Identifiable {
    let name: String
    let run: () -> Void
    var id: String { name }
}

/// One line of the manual and automatic rows: an outline icon on a tinted pebble, the title, its value (tinted when
/// the value carries a tone), and a control or a small tarn on the right. One VoiceOver element with the row's own
/// words; steppers and *+2 dl* are its actions. At accessibility sizes the control drops under the words.
struct TSNaploLine<Trailing: View>: View {
    private let icon: String
    private let tint: Color
    private let title: String
    private let value: String?
    private let valueTint: Color
    private let spoken: String
    private let hint: String?
    private let actions: [TSNaploAction]
    private let onTap: (() -> Void)?
    private let trailing: Trailing
    @Environment(\.dynamicTypeSize) private var typeSize

    init(icon: String, tint: Color, title: String, value: String?, valueTint: Color = TS.ink2, spoken: String,
         hint: String? = nil, actions: [TSNaploAction] = [], onTap: (() -> Void)? = nil,
         @ViewBuilder trailing: () -> Trailing) {
        self.icon = icon; self.tint = tint; self.title = title; self.value = value; self.valueTint = valueTint
        self.spoken = spoken; self.hint = hint; self.actions = actions; self.onTap = onTap; self.trailing = trailing()
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            if let onTap {
                Button(action: onTap) { row.contentShape(Rectangle()) }
                    .buttonStyle(TSPressStyle())
            } else {
                row
            }
            if typeSize.isAccessibilitySize { trailing }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityHint(hint ?? "")
        .accessibilityAddTraits(onTap == nil ? [] : .isButton)
        .accessibilityAction { if let onTap { onTap() } }
        .accessibilityActions {
            ForEach(actions) { a in Button(a.name, action: a.run) }
        }
    }

    private var row: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.body.weight(.regular)).foregroundStyle(tint)
                .frame(width: 38, height: 38)
                .background { Circle().fill(tint.opacity(0.16)) }
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(TSType.bodyStrong).foregroundStyle(TS.ink).multilineTextAlignment(.leading)
                if let value {
                    Text(value).font(TSType.label).monospacedDigit().foregroundStyle(valueTint)
                        .multilineTextAlignment(.leading)
                        .contentTransition(.numericText())
                }
            }
            Spacer(minLength: 8)
            if !typeSize.isAccessibilitySize { trailing }
            if onTap != nil {
                Image(systemName: "chevron.right").font(TSType.small.weight(.semibold)).foregroundStyle(TS.ink2)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 4)
        .frame(minHeight: 52)
        .tsGlass(in: RoundedRectangle(cornerRadius: TS.rInner, style: .continuous), .inner)
    }
}

/// − and + as two 44-pt pebbles (minus dimmed at zero).
struct TSNaploStepper: View {
    let count: Int
    let minusLabel: String
    let plusLabel: String
    let onMinus: () -> Void
    let onPlus: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            TSIconButton("minus", label: minusLabel, onPlate: false, action: onMinus)
                .disabled(count == 0)
                .opacity(count == 0 ? 0.35 : 1)
            TSIconButton("plus", label: plusLabel, onPlate: false, action: onPlus)
        }
    }
}
