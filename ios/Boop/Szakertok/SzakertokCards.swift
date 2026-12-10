import SwiftUI
import BoopCore
import BoopDesign

// The cards of the „Szakértők” row (mezo-r36n9.362), built like the Heti tanulás scene under it. S1 draws the
// „Így van?” question (CONFIRM) and the quiet fallback (RECORD); the other kinds arrive with their slices.

// MARK: - Pieces

/// The hero's pill label, in mixed case so the possessive reads: „Boop · a Szomnológusod szerint”.
/// One chip never breaks a word: it wraps between words, and a word that is still too wide for the line is shrunk.
struct SzLabel: View {
    let text: String
    var body: some View {
        Text(text).font(.caption.weight(.bold)).tracking(0.6).foregroundStyle(VK.ink)
            .lineLimit(3).minimumScaleFactor(0.6)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 10).padding(.vertical, 6).background(.black.opacity(0.28), in: .rect(cornerRadius: 14, style: .continuous))
    }
}

/// The header chips. They flow side by side at normal sizes and stack at the accessibility sizes, so no chip is ever
/// squeezed into breaking a word (the spike's known defect).
struct SzHeader: View {
    let labels: [String]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                                                  : AnyLayout(NKFlowRow(spacing: 8, rowSpacing: 8))
        layout { ForEach(labels, id: \.self) { SzLabel(text: $0) } }
            .padding(.trailing, typeSize.isAccessibilitySize ? 40 : 56)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
    }
}

/// The big value of a card, like the hero's „−30 kcal”.
struct SzBig: View {
    let value: String
    var unit: String? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(value).font(.system(size: 54, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(VK.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
                .layoutPriority(1)
            if let unit { Text(unit).font(.title2.weight(.medium)).foregroundStyle(VK.ink2) }
        }
        .padding(.trailing, 76)   // clear of the object's corner
        .accessibilityElement(children: .combine)
    }
}

/// A recorded answer: the buttons give way to this.
struct SzRecorded: View {
    let text: String
    let expert: SzExpertKey
    var body: some View {
        Label(text, systemImage: "checkmark.circle.fill").font(.subheadline.weight(.semibold)).foregroundStyle(expert.light)
            .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
            .accessibilityElement(children: .combine)
    }
}

/// An expert's recent predictions: filled = came true, hollow = did not.
struct SzHitDots: View {
    let recent: [Bool]
    let expert: SzExpertKey
    var size: CGFloat = 12
    var body: some View {
        HStack(spacing: size * 0.4) {
            ForEach(Array(recent.enumerated()), id: \.offset) { _, hit in
                Group {
                    if hit { Circle().fill(expert.light) } else { Circle().strokeBorder(expert.light.opacity(0.8), lineWidth: 1.5) }
                }
                .frame(width: size, height: size)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Az utolsó \(recent.count) jóslatból \(recent.filter { $0 }.count) jött be")
    }
}

// MARK: - The card

struct SzCardView: View {
    let card: SzCardData
    var onAnswer: (SzAnswer) -> Void = { _ in }
    var onAll: () -> Void = {}
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var expert: SzExpertKey { card.expert }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) { content }
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background { sky }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(VK.fg.opacity(0.10)))
            .accessibilityElement(children: .contain)
            .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.2), value: card.answered)
    }

    /// The expert's painted sky with its glossy object top right, placed like the Heti tanulás target.
    private var sky: some View {
        ZStack(alignment: .topTrailing) {
            MeshGradient(width: 3, height: 3, points: [
                [0, 0], [0.5, 0], [1, 0], [0, 0.5], [0.55, 0.45], [1, 0.5], [0, 1], [0.5, 1], [1, 1],
            ], colors: expert.sky)
            Circle().fill(expert.hue.opacity(0.35)).frame(width: 220).blur(radius: 60).offset(x: 60, y: -20)
            Image(expert.art).resizable().scaledToFit().frame(width: 130, height: 130)
                .rotationEffect(.degrees(-8)).shadow(color: expert.hue.opacity(0.5), radius: 30)
                .offset(x: 30, y: 26)
        }
        .accessibilityHidden(true)
    }

    private func note(_ t: String) -> some View {
        Text(t).font(.subheadline).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var content: some View {
        switch card.kind {
        case .confirm: confirm
        case .record: record
        default: EmptyView()   // the experiment and prediction cards come with their slices
        }
    }

    // MARK: Kinds

    /// „Boop · a Táplálkozód szerint” + the opinion + three answers.
    @ViewBuilder private var confirm: some View {
        SzHeader(labels: [card.title ?? "Boop · \(expert.yours) szerint"])
        Text("„\(card.body ?? "")”")
            .font(.system(.title, design: .rounded).weight(.bold)).foregroundStyle(VK.ink)
            .minimumScaleFactor(0.8)
            .fixedSize(horizontal: false, vertical: true).padding(.top, 4).padding(.trailing, 64)
        Spacer(minLength: 0)
        if card.answered {
            SzRecorded(text: "Rögzítve", expert: expert).transition(.opacity.combined(with: .scale(scale: 0.95, anchor: .leading)))
        } else {
            NKFlowRow(spacing: 8, rowSpacing: 8) {
                answerButton("Így van", .talal, primary: true, hint: "Megerősíti, hogy ez igaz rád")
                answerButton("Már nem igaz", .nemIgaz, primary: false, hint: "Jelzi, hogy ez már nem igaz, és leveszi a véleményt")
                answerButton("Nem tudom", .nemTudom, primary: false, hint: "Nem dönt, a vélemény marad")
            }
            .transition(.opacity)
        }
    }

    /// The quiet fallback: nothing new today. The seven experts as small orbs, one button to the page.
    @ViewBuilder private var record: some View {
        SzHeader(labels: ["Boop · ma nincs új hír"])
        Text(card.title ?? "Hét szakértő figyel rád")
            .font(.system(.title, design: .rounded).weight(.bold)).foregroundStyle(VK.ink)
            .fixedSize(horizontal: false, vertical: true).padding(.top, 4).padding(.trailing, 64)
        if let body = card.body { note(body) }
        if let recent = card.recent, !recent.isEmpty { SzHitDots(recent: recent, expert: expert, size: 14) }
        else {
            HStack(spacing: -8) {
                ForEach(SzExpertKey.council) { SzExpertOrb(expert: $0, size: 30) }
            }
            .accessibilityHidden(true)
        }
        Spacer(minLength: 0)
        Button(action: onAll) {
            Label("Mind a szakértők", systemImage: "arrow.right").font(.subheadline.weight(.semibold))
                .foregroundStyle(VK.ground).frame(maxWidth: .infinity, minHeight: 46).background(Capsule().fill(VK.fg))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Megnyitja Boop szakértőinek oldalát")
    }

    private func answerButton(_ title: String, _ answer: SzAnswer, primary: Bool, hint: String) -> some View {
        Button { onAnswer(answer) } label: {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(primary ? VK.ground : VK.ink)
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 18).frame(minHeight: 46)
                .background(Capsule().fill(primary ? AnyShapeStyle(VK.fg) : AnyShapeStyle(Color.black.opacity(0.22))))
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityHint(hint)
    }
}
