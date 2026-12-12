import SwiftUI
import BoopDesign

// Living Atlas prototype (mezo-r36n9.415): the Ma page's own parts in the two new looks. The page keeps every block,
// button and destination of the shipped look; these views only paint the same content differently. Variant A
// („Finomított") is calm and light; variant B („Élő") adds the deep hero cards, moving lines and carousel-driven art.

/// Boop's message as the page's hero card: the open ring and its dot, the headline, the text, the conversation
/// button and — inside the same card — the „Boop a tegnapodról" row. Flowing lines and graphite dust run through the
/// card behind the words.
struct MaBoopAtlasCard: View {
    let title: String
    let text: String
    let time: String?
    var today = true
    var row: VKBoopCardRow? = nil
    var onRow: () -> Void = {}
    let onOpen: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let living = VKLook.current.living
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .center, spacing: 12) {
                        VKBoopFace(size: 46)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Boop").font(.subheadline.weight(.bold)).foregroundStyle(VK.ink)
                            if let time { Text(today ? "ma \(time)" : time).font(.footnote).foregroundStyle(VK.ink2) }
                        }
                        Spacer()
                    }
                    Text(title)
                        .font(ATType.display(30, .demi, relativeTo: .largeTitle))
                        .foregroundStyle(VK.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(text)
                        .font(.body).lineSpacing(3)
                        .foregroundStyle(VK.ink.opacity(0.86))
                        .multilineTextAlignment(.leading)
                        .lineLimit(5)
                        .fixedSize(horizontal: false, vertical: true)
                    ATCapsuleLabel("Beszéljük meg", onDeep: living)
                        .padding(.top, 2)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 22)
                .padding(.top, 22)
                .padding(.bottom, row == nil ? 24 : 16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Boop üzenete: \(title). \(text)")
            .accessibilityHint("Megnyitja a beszélgetést Booppal")
            .accessibilityAddTraits(.isButton)
            if let row {
                Button(action: onRow) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                            Text(row.subtitle).font(.footnote).foregroundStyle(VK.ink2).lineLimit(2)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.right").font(.footnote.weight(.bold)).foregroundStyle(VK.ink2)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 12).frame(minHeight: 44)
                    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(VK.fg.opacity(living ? 0.10 : 0.05)))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(VK.fg.opacity(0.08)))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityHint(row.hint)
                .padding(.horizontal, 12).padding(.bottom, 12)
            }
        }
        .atCard(living ? .deep(Color(red: 0.11, green: 0.38, blue: 0.42), Color(red: 0.05, green: 0.19, blue: 0.24)) : .tinted(AT.sea), radius: 32) {
            MaBoopAtlasArt(living: living, dark: scheme == .dark)
        }
        .padding(.horizontal, 16)
    }
}

/// The artwork inside Boop's hero card: a ribbon of flowing lines from the trailing edge, graphite dust on its crest.
private struct MaBoopAtlasArt: View {
    let living: Bool
    let dark: Bool
    var body: some View {
        let lines: [Color] = living
            ? [AT.tealLit.opacity(0.0), AT.tealLit.opacity(0.80), AT.forestLit.opacity(0.9), AT.rgb(0xBFEBD6).opacity(0.8)]
            : (dark ? [AT.oceanLit.opacity(0.0), AT.oceanLit.opacity(0.7), AT.forestLit.opacity(0.8)]
                    : [AT.ocean.opacity(0.0), AT.ocean.opacity(0.55), AT.forest.opacity(0.65)])
        ZStack {
            if !living {
                // variant A: a quiet blue → green wash along the lower edge
                LinearGradient(colors: [AT.blue.opacity(0.16), AT.green.opacity(0.14)], startPoint: .leading, endPoint: .trailing)
                    .mask(LinearGradient(colors: [.clear, .black], startPoint: .init(x: 0.5, y: 0.35), endPoint: .bottom))
            }
            // the wide ribbon under the words: from the lower left up to the trailing edge
            ATFlowLines(colors: lines, lines: living ? 30 : 24, animated: living, lineWidth: living ? 1.0 : 0.9,
                        centre: 0.80, spread: 0.24, fill: living ? 0.16 : 0.13, rise: 0.22)
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0.0), .init(color: .black.opacity(0.5), location: 0.3),
                                             .init(color: .black, location: 0.75)], startPoint: .leading, endPoint: .trailing))
            // its echo beside the header
            ATFlowLines(colors: lines, lines: 16, animated: living, seed: 2.6, lineWidth: 0.8, centre: 0.12, spread: 0.16, fill: 0.08, rise: -0.10)
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0.42), .init(color: .black, location: 0.95)],
                                     startPoint: .leading, endPoint: .trailing))
            if living {
                ATInkArt("sport-ridge", color: AT.chalk.opacity(0.28), fill: true, alignment: .bottom)
                    .mask(LinearGradient(colors: [.clear, .black], startPoint: .init(x: 0.5, y: 0.55), endPoint: .bottom))
            }
            ATDustField(count: living ? 240 : 150, gather: 0.74, focus: UnitPoint(x: 0.86, y: 0.20), seed: 11,
                        color: (living || dark ? AT.chalk : AT.graphite).opacity(living ? 0.55 : 0.42))
        }
    }
}

/// The corner artwork of a card or slide in the Atlas looks: a graphite texture from the asset library, tinted, with
/// the domain's fine-line drawing over it. In variant B the line draws itself in when the card appears.
struct MaAtlasArt: View {
    let icon: ATIcon
    let ink: String
    var tint: Color
    var size: CGFloat = 150
    @State private var drawn: Double = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            ATInkArt(ink, color: tint.opacity(0.62), fill: false)
                .frame(width: size * 1.45, height: size * 1.45)
            ATDomainIcon(icon, size: size * 0.60, color: VK.ink, accent: tint, weight: Swift.max(1.8, size / 62), drawn: drawn)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .onAppear {
            guard VKLook.current.living, !reduceMotion else { return }
            drawn = 0
            withAnimation(.easeInOut(duration: 1.3).delay(0.25)) { drawn = 1 }
        }
    }
}

/// A slide's or card's big picture by look: the shipped glossy 3D object, or the Atlas drawing.
struct MaSlideArt: View {
    let art: String
    let size: CGFloat
    let turn: Double
    let glow: Color
    let icon: ATIcon
    let ink: String
    var body: some View {
        if VKLook.current.atlas {
            MaAtlasArt(icon: icon, ink: ink, tint: glow, size: size * 0.86)
        } else {
            Image(art).resizable().scaledToFit()
                .frame(width: size, height: size)
                .rotationEffect(.degrees(turn))
                .shadow(color: glow.opacity(0.5), radius: 30)
        }
    }
}

/// A small 3D picture by look (the Rutin's three figures, the Heti tanulás note): the vector icon in the Atlas looks.
struct MaSmallArt: View {
    let art: String
    let size: CGFloat
    var tint: Color = AT.sea
    var body: some View {
        if VKLook.current.atlas, let icon = ATIcon.forArt(art) {
            ATDomainIcon(icon, size: size * 0.78, color: VK.ink, accent: tint).frame(width: size, height: size, alignment: .leading)
        } else {
            Image(art).resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true)
        }
    }
}

extension VK {
    /// A quiet inset inside a painted card (a note, a secondary button): the shipped dark veil, or a faint ink veil.
    static var maInset: Color { VKLook.current.atlas ? VK.fg.opacity(0.07) : .black.opacity(0.22) }
}

/// „KAJA" → „Kaja": the Atlas looks do not shout.
func maAtlasCase(_ t: String) -> String { t.prefix(1).uppercased() + t.dropFirst().lowercased() }

extension View {
    /// Variant B: a slide's artwork leans and slides a little as the carousel moves (still under Reduce Motion —
    /// the carousel itself turns into a stack there).
    @ViewBuilder func maCarouselDrift() -> some View {
        if VKLook.current.living {
            scrollTransition(.interactive, axis: .horizontal) { content, phase in
                content.offset(x: phase.value * 46).rotationEffect(.degrees(phase.value * 7)).scaleEffect(1 - abs(phase.value) * 0.08)
            }
        } else { self }
    }
}
