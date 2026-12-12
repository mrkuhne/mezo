import SwiftUI
import BoopDesign

// Living Atlas (mezo-r36n9.415, Design Handover v1.0): the Ma page's own parts in the new look. The page keeps every
// block, button and destination of the shipped look; these views only paint the same content differently. One deep
// petrol hero card (Boop's message) is the page's focal point; everything else sits on quiet porcelain.

/// Boop's message as the page's hero card: the open ring and its dot, the headline, the text, the conversation
/// button and — inside the same card — the „Boop a tegnapodról" row. An engraved landscape runs along the card's
/// lower edge, with a pale disc and flowing lines in its sky.
struct MaBoopAtlasCard: View {
    let title: String
    let text: String
    let time: String?
    var today = true
    var row: VKBoopCardRow? = nil
    var onRow: () -> Void = {}
    let onOpen: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        switch MaLayout.form(.boop) {
        case .card: card(nested: true)
        case .module: card(nested: false)
        case .open: band
        }
    }

    /// The hero card. `nested`: the „Boop a tegnapodról" row in its own pane (the control), or as the card's own
    /// last line under a hairline (no box inside the box).
    private func card(nested: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            message(top: 18, bottom: row == nil ? 22 : 16, side: 20)
            if let row {
                if nested {
                    rowButton(row) {
                        $0.padding(.horizontal, 14).padding(.vertical, 11).frame(minHeight: 48)
                            // a pane of darker glass over the landscape, so the row reads whatever runs behind it
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(AT.rgb(0x0C2F33).opacity(0.62)))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.14)))
                    }
                    .padding(.horizontal, 12).padding(.bottom, 12)
                } else {
                    rowButton(row) {
                        $0.padding(.horizontal, 20).padding(.vertical, 14).frame(minHeight: 52)
                            // one box never sits inside another: the second thought stands under a fine rule
                            .overlay(alignment: .top) {
                                if MaLayout.isFinal { ATRule(onDeep: true).padding(.horizontal, 14) }
                                else { Rectangle().fill(.white.opacity(0.18)).frame(height: 1).padding(.horizontal, 20) }
                            }
                            // the card's own base darkens under the line: it reads over the landscape without a box
                            .background(LinearGradient(colors: [AT.rgb(0x0C2F33).opacity(0.0), AT.rgb(0x0C2F33).opacity(0.72)], startPoint: .top, endPoint: .bottom))
                    }
                }
            }
        }
        .atCard(.deepPetrol, radius: 26) {
            if VKLook.current.rich { MaBoopRichArt(time: time) } else { MaBoopAtlasArt() }
        }
        .padding(.horizontal, 16)
    }

    /// The open canvas: the message in a deep band that runs off both edges and dissolves into the page; the
    /// „Boop a tegnapodról" line stands under it on the canvas itself, in the page's own ink.
    private var band: some View {
        VStack(alignment: .leading, spacing: 4) {
            MaBand(top: AT.rgb(0x1B5A5F), bottom: AT.rgb(0x113F44), seed: 0.6, art: { MaBoopRichArt(time: time) }) {
                message(top: 34, bottom: 40, side: 22)
            }
            if let row {
                rowButton(row, onCanvas: true) { $0.padding(.horizontal, 22).padding(.vertical, 10).frame(minHeight: 52) }
            }
        }
    }

    private func message(top: CGFloat, bottom: CGFloat, side: CGFloat) -> some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 10) {
                    VKBoopFace(size: 30)
                    // „BOOP · ma 06:40": the sender and the real time of the message, as one quiet caption
                    (Text("ATLAS").font(.caption.weight(.semibold)).tracking(1.6)
                     + Text(time.map { "  ·  " + (today ? "ma \($0)" : $0) } ?? "").font(.caption))
                        .foregroundStyle(VK.ink.opacity(MaLayout.isFinal ? 0.94 : 0.74))
                    Spacer(minLength: 0)
                }
                Text(title)
                    .font(ATType.display(28, VKLook.current.rich ? .bold : .demi, relativeTo: .title))
                    .foregroundStyle(VK.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
                    // the disc sits in the top trailing corner: the headline wraps before it
                    .padding(.trailing, typeSize.isAccessibilitySize ? 0 : 84)
                Text(text)
                    .font(.callout).lineSpacing(3)
                    .foregroundStyle(VK.ink.opacity(MaLayout.isFinal ? 1 : 0.90))
                    .multilineTextAlignment(.leading)
                    // the final composition: at the accessibility sizes the message is never cut
                    .lineLimit(MaLayout.isFinal && typeSize.isAccessibilitySize ? nil : 5)
                    .fixedSize(horizontal: false, vertical: true)
                ATCapsuleLabel("Beszéljük meg", onDeep: true)
                    .padding(.top, 6)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, side)
            .padding(.top, top)
            .padding(.bottom, bottom)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(ATPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Atlas üzenete: \(title). \(text)")
        .accessibilityHint("Megnyitja a beszélgetést Atlasszal")
        .accessibilityAddTraits(.isButton)
    }

    /// The „Boop a tegnapodról" row: the same words, action and hint in every form; `chrome` dresses it.
    private func rowButton<Dressed: View>(_ row: VKBoopCardRow, onCanvas: Bool = false,
                                          chrome: (AnyView) -> Dressed) -> some View {
        Button(action: onRow) {
            chrome(AnyView(
                HStack(spacing: 12) {
                    if onCanvas { ATDomainIcon(.journal, size: 20, color: VK.ink, accent: AT.sea).accessibilityHidden(true) }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink)
                        Text(row.subtitle).font(.footnote).foregroundStyle(onCanvas ? VK.ink2 : VK.ink.opacity(0.78)).lineLimit(2)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.right").font(.footnote.weight(.semibold)).foregroundStyle(onCanvas ? VK.ink2 : VK.ink.opacity(0.78))
                }
            ))
            .contentShape(Rectangle())
        }
        .buttonStyle(ATPressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(row.hint)
    }
}

/// The artwork inside Boop's hero card: an engraved ridge line along the lower edge (behind the button and the
/// row, never behind the message), a pale disc in the top trailing corner with a ribbon of fine lines drifting past
/// it, and a little graphite dust. Sizes are fixed, so a longer message or larger text never pushes art under words.
private struct MaBoopAtlasArt: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        let chalk = AT.chalk
        ZStack(alignment: .topTrailing) {
            // the land: three ridges rising toward the trailing edge, their slopes drawn with hachures
            ATRidgeArt(line: chalk, fills: [AT.rgb(0x2A7479), AT.rgb(0x1E6166), AT.rgb(0x154D52)], horizon: 0.34, seed: 0.9)
                .frame(height: 176)
                .mask(LinearGradient(stops: [.init(color: .black.opacity(0.16), location: 0.0), .init(color: .black.opacity(0.55), location: 0.40),
                                             .init(color: .black, location: 0.82)], startPoint: .leading, endPoint: .trailing))
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0.0), .init(color: .black, location: 0.30)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(maxHeight: .infinity, alignment: .bottom)
            if !typeSize.isAccessibilitySize {
                // the sky: a ribbon of fine lines past the disc, drifting slowly while the card is on screen
                ATFlowLines(colors: [AT.seaGlass.opacity(0.0), AT.seaGlass.opacity(0.36), AT.glacier.opacity(0.46)],
                            lines: 14, animated: true, seed: 2.6, lineWidth: 0.7, centre: 0.42, spread: 0.22, fill: 0.025, rise: 0.30)
                    .frame(height: 120)
                    .mask(LinearGradient(stops: [.init(color: .clear, location: 0.52), .init(color: .black, location: 0.96)],
                                         startPoint: .leading, endPoint: .trailing))
                ATDustField(count: 70, gather: 0.86, focus: UnitPoint(x: 0.82, y: 0.34), seed: 11, color: chalk.opacity(0.40))
                    .frame(width: 190, height: 130)
                ATDiscArt(color: AT.rgb(0xEFEADB), line: chalk)
                    .frame(width: 136, height: 136)
                    .padding(.top, -6).padding(.trailing, -8)
            }
        }
    }
}

/// The corner artwork of a card or slide in the Living Atlas look: a graphite texture from the asset library, tinted,
/// with the domain's fine-line drawing over it. The line draws itself in when the card appears.
struct MaAtlasArt: View {
    let icon: ATIcon
    let ink: String
    var tint: Color
    var size: CGFloat = 150
    @State private var drawn: Double = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ZStack {
            ATInkArt(ink, color: tint.opacity(0.55), fill: false)
                .frame(width: size * 1.45, height: size * 1.45)
            ATDomainIcon(icon, size: size * 0.60, color: VK.ink, accent: tint, weight: Swift.max(1.6, size / 70), drawn: drawn)
        }
        .frame(width: size, height: size)
        // at the largest text sizes the words need the whole card: the drawing steps aside but keeps its place
        // (a slide's label chips hang on it)
        .opacity(typeSize.isAccessibilitySize ? 0 : 1)
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { return }
            drawn = 0
            withAnimation(.easeInOut(duration: 1.1).delay(0.2)) { drawn = 1 }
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
    /// The illustrated pass: the slide's whole-card plate (nil → the first pass's corner drawing stays).
    var plate: ATPlateArt? = nil
    /// The Graphite look: the engraved drawing of the new family, standing in the tile's upper right.
    var gr: String? = nil
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        if VKLook.current.grafit, let gr {
            GRArt(gr, alignment: .topTrailing)
                .frame(width: size * (typeSize.isAccessibilitySize ? 0.5 : 0.92), height: size * (typeSize.isAccessibilitySize ? 0.5 : 0.92))
                .padding(.top, 14).padding(.trailing, 12)
        } else if VKLook.current.rich, let plate {
            plate
        } else if VKLook.current.atlas {
            // smaller at the largest text sizes, so the slide is only as tall as its words (the drawing itself is hidden there)
            MaAtlasArt(icon: icon, ink: ink, tint: glow, size: size * (typeSize.isAccessibilitySize ? 0.5 : 0.86))
        } else {
            Image(art).resizable().scaledToFit()
                .frame(width: size, height: size)
                .rotationEffect(.degrees(turn))
                .shadow(color: glow.opacity(0.5), radius: 30)
        }
    }
}

/// A small 3D picture by look (the Rutin's three figures, the Heti tanulás note): the vector icon in the Atlas look.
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

/// „KAJA" → „Kaja": the Atlas look does not shout.
func maAtlasCase(_ t: String) -> String { t.prefix(1).uppercased() + t.dropFirst().lowercased() }

extension View {
    /// Living Atlas: a slide's artwork follows the carousel's page progress a little — it slides and leans as the
    /// card moves, with the native snapping untouched. (Under Reduce Motion the carousel is a stack and nothing moves.)
    @ViewBuilder func maCarouselDrift() -> some View {
        if VKLook.current.rich {
            // a whole-card plate only drifts: it does not lean
            scrollTransition(.interactive, axis: .horizontal) { content, phase in
                content.offset(x: phase.value * 22).opacity(1 - abs(phase.value) * 0.2)
            }
        } else if VKLook.current.atlas {
            scrollTransition(.interactive, axis: .horizontal) { content, phase in
                content.offset(x: phase.value * 28).rotationEffect(.degrees(phase.value * 4)).opacity(1 - abs(phase.value) * 0.25)
            }
        } else { self }
    }
}
