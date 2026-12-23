// Atlas app icon + logo generator (mezo-r36n9.523).
//
//   swift ios/tools/genatlasicon.swift <out-dir> [direction]
//
// Renders the Atlas · Porcelán app icon candidates at 1024x1024 with SwiftUI + ImageRenderer on macOS, plus one
// contact sheet (`lap.png`) that shows every direction in the three iOS appearances, at home-screen size and as the
// logo lockup (mark + wordmark). Colours are copied from ios/BoopKit/Sources/BoopDesign/Porcelan/PCTokens.swift and the
// pearl from `PCAtlasMark` (PCSurfaces.swift); BoopDesign itself cannot be imported here because it is iOS-only.
//
// Directions (the owner picks one):
//   gyongy  Atlas's pearl resting in a porcelain dish
//   betu    the letter A in deep glaze, the pearl as its crossbar
//   gyuru   the pearl inside a ring of the five area hues
// Variants per direction: -light (the icon), -dark, -tinted (grayscale, for the system's tint).
//
// Icon rules followed (Apple HIG, scouted 2026-12-23): one focal shape, crisp edges, no text, a clear tonal step
// between the mark and the light ground, the same shapes in every appearance.

import SwiftUI
import AppKit
import CoreText

extension Color {
    init(hex: UInt32, _ alpha: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: alpha)
    }
}

enum Variant { case light, dark, tinted
    var isLight: Bool { self == .light }
}

/// A Porcelán colour pair: the light value on the light icon, the dark one on the dark and the tinted icon.
func pc(_ v: Variant, _ light: UInt32, _ dark: UInt32, _ alpha: Double = 1) -> Color {
    Color(hex: v.isLight ? light : dark, alpha)
}

let S: CGFloat = 1024

// MARK: - Pieces

/// The one ground of Porcelán: warm white with a breath of blue from the top-left and of peach from the bottom-right;
/// in the dark one deep blue ink. The washes are a step stronger than in the app, so the icon is not a blank white.
struct Ground: View {
    var v: Variant
    var body: some View {
        let cool = pc(v, 0xC9E3F9, 0x1D3C5A), warm = pc(v, 0xFFDCC9, 0x3B241B)
        ZStack {
            pc(v, 0xF7F6F3, 0x121A26)
            RadialGradient(colors: [cool, cool.opacity(0)], center: .topLeading, startRadius: 0, endRadius: S * 0.95)
            RadialGradient(colors: [warm, warm.opacity(0)], center: .bottomTrailing, startRadius: 0, endRadius: S * 0.95)
        }
        .frame(width: S, height: S)
    }
}

/// The Atlas mark (`PCAtlasMark`): a pearl with a cool and a warm side. Crisp edge, one highlight, one soft shade.
struct Pearl: View {
    var d: CGFloat
    var v: Variant
    var body: some View {
        let glow = pc(v, 0x19B3A6, 0x5FE0D2), cool = pc(v, 0x8AD3CB, 0x5BCDC1)
        let warm = pc(v, 0xF0B7A3, 0xF2A086), coral = pc(v, 0xDB8469, 0xF2A086)
        ZStack {
            // `PCAtlasMark` turns these four round the centre; at icon size that pinches into a visible point, so here
            // the same colours run across the pearl: cool above, warm below.
            Circle().fill(LinearGradient(stops: [.init(color: glow, location: 0.0), .init(color: cool, location: 0.36),
                                                 .init(color: warm, location: 0.66), .init(color: coral, location: 1.0)],
                                         startPoint: .init(x: 0.30, y: 0.04), endPoint: .init(x: 0.70, y: 0.96)))
            Circle().fill(RadialGradient(colors: [.clear, Color(hex: 0x0B3B48, v.isLight ? 0.26 : 0.34)],
                                         center: .init(x: 0.38, y: 0.32), startRadius: d * 0.42, endRadius: d * 0.86))
            Circle().fill(RadialGradient(colors: [.white.opacity(0.95), .white.opacity(0)],
                                         center: .init(x: 0.32, y: 0.28), startRadius: 0, endRadius: d * 0.48))
            Circle().strokeBorder(.white.opacity(0.65), lineWidth: d * 0.012)
        }
        .frame(width: d, height: d)
        .shadow(color: Color(hex: 0x0B857F, v.isLight ? 0.30 : 0.45), radius: d * 0.10, x: 0, y: d * 0.07)
    }
}

/// The letter A without its crossbar: two legs meeting in a round apex.
struct ALegs: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX + r.width * 0.235, y: r.minY + r.height * 0.750))
        p.addLine(to: CGPoint(x: r.midX, y: r.minY + r.height * 0.250))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.765, y: r.minY + r.height * 0.750))
        return p
    }
}

// MARK: - Marks (drawn on a transparent square of side `s`, so the logo lockup can reuse them)

/// 1 - Gyöngy: the pearl resting in a pressed-in porcelain dish.
struct MarkGyongy: View {
    var v: Variant
    var s: CGFloat
    var body: some View {
        ZStack {
            Circle()
                .fill(pc(v, 0xE3E8EE, 0x0B111A)
                    .shadow(.inner(color: .black.opacity(v.isLight ? 0.20 : 0.70), radius: s * 0.030, x: s * 0.012, y: s * 0.018)))
                .frame(width: s * 0.70, height: s * 0.70)
            Circle()
                .strokeBorder(LinearGradient(colors: [.white.opacity(v.isLight ? 0.0 : 0.04), .white.opacity(v.isLight ? 0.95 : 0.16)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: s * 0.010)
                .frame(width: s * 0.70, height: s * 0.70)
            Pearl(d: s * 0.42, v: v)
        }
        .frame(width: s, height: s)
    }
}

/// 2 - Betű: the A in deep glaze (porcelain white in the dark), the pearl carried where the crossbar would be.
struct MarkBetu: View {
    var v: Variant
    var s: CGFloat
    var body: some View {
        let glaze = LinearGradient(colors: [pc(v, 0x2A4159, 0xFFFFFF), pc(v, 0x15222F, 0xD3DCE6)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
        ZStack {
            ALegs()
                .stroke(glaze, style: StrokeStyle(lineWidth: s * 0.116, lineCap: .round, lineJoin: .round))
                .shadow(color: Color(hex: 0x0B1620, v.isLight ? 0.26 : 0.55), radius: s * 0.030, x: 0, y: s * 0.022)
            Pearl(d: s * 0.200, v: v).offset(y: s * 0.142)
        }
        .frame(width: s, height: s)
    }
}

/// 3 - Gyűrű: the pearl inside a ring of the five area hues (Ma, Étel, Napló, Edzés, Test).
struct MarkGyuru: View {
    var v: Variant
    var s: CGFloat
    var body: some View {
        let hues: [Color] = [pc(v, 0x27B5A9, 0x5BCDC1), pc(v, 0xDDA741, 0xDBB066), pc(v, 0x64A3E3, 0x83BDF8),
                             pc(v, 0xDB8469, 0xF2A086), pc(v, 0xA98DDB, 0xC2A8F1)]
        let gap = 0.036
        ZStack {
            ForEach(0..<5, id: \.self) { i in
                Circle()
                    .trim(from: Double(i) / 5 + gap, to: Double(i + 1) / 5 - gap)
                    .stroke(hues[i], style: StrokeStyle(lineWidth: s * 0.088, lineCap: .round))
                    .frame(width: s * 0.64, height: s * 0.64)
                    .rotationEffect(.degrees(-90))
            }
            .shadow(color: Color(hex: 0x0B1620, v.isLight ? 0.14 : 0.40), radius: s * 0.020, x: 0, y: s * 0.014)
            Pearl(d: s * 0.30, v: v)
        }
        .frame(width: s, height: s)
    }
}

struct Direction {
    let key: String
    let title: String
    let line: String
    let mark: (Variant, CGFloat) -> AnyView
}

let directions: [Direction] = [
    Direction(key: "gyongy", title: "1 · Gyöngy", line: "Atlas gyöngye egy porcelán tálkában",
              mark: { v, s in AnyView(MarkGyongy(v: v, s: s)) }),
    Direction(key: "betu", title: "2 · Az A betű", line: "Az A betű tartja a gyöngyöt",
              mark: { v, s in AnyView(MarkBetu(v: v, s: s)) }),
    Direction(key: "gyuru", title: "3 · Öt szín gyűrűje", line: "A gyöngy körül az öt terület színe",
              mark: { v, s in AnyView(MarkGyuru(v: v, s: s)) }),
]

/// The full-bleed 1024 icon: ground + mark. The tinted icon is the dark one in grayscale.
@MainActor func icon(_ d: Direction, _ v: Variant) -> some View {
    ZStack {
        Ground(v: v)
        d.mark(v, S)
    }
    .frame(width: S, height: S)
    .grayscale(v == .tinted ? 1 : 0)
    .contrast(v == .tinted ? 1.12 : 1)
}

// MARK: - The contact sheet

/// An icon as the phone shows it: scaled to `side` and cut to the system's rounded square.
@MainActor func tile(_ d: Direction, _ v: Variant, side: CGFloat) -> some View {
    icon(d, v)
        .scaleEffect(side / S)
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: side * 0.2237, style: .continuous))
        .shadow(color: .black.opacity(0.16), radius: side * 0.04, x: 0, y: side * 0.02)
}

/// The logo lockup: the mark and the wordmark in the look's own type.
@MainActor func lockup(_ d: Direction, _ v: Variant) -> some View {
    HStack(spacing: 22) {
        d.mark(v, 150)
        Text("ATLAS").font(.custom("Outfit", size: 62).weight(.semibold)).tracking(17)
            .foregroundStyle(pc(v, 0x1B2A3A, 0xEAF0F6))
    }
    .padding(.leading, 14).padding(.trailing, 40).padding(.vertical, 12)
    .frame(width: 520, height: 190)
    .background(pc(v, 0xFAF9F7, 0x121A26), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
}

@MainActor func caption(_ text: String) -> some View {
    Text(text).font(.system(size: 22, weight: .medium)).foregroundStyle(Color(hex: 0x5E6C7C))
}

@MainActor func row(_ d: Direction) -> some View {
    HStack(alignment: .top, spacing: 44) {
        VStack(alignment: .leading, spacing: 10) {
            Text(d.title).font(.system(size: 40, weight: .bold)).foregroundStyle(Color(hex: 0x1B2A3A))
            Text(d.line).font(.system(size: 24)).foregroundStyle(Color(hex: 0x4B5A6B))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: 300, alignment: .leading)
        VStack(spacing: 14) { tile(d, .light, side: 330); caption("Világos") }
        VStack(spacing: 14) { tile(d, .dark, side: 330); caption("Sötét") }
        VStack(spacing: 14) { tile(d, .tinted, side: 330); caption("Színezett") }
        VStack(spacing: 14) {
            HStack(spacing: 0) {
                tile(d, .light, side: 120).frame(width: 200, height: 200).background(Color.white)
                tile(d, .light, side: 120).frame(width: 200, height: 200)
                    .background(LinearGradient(colors: [Color(hex: 0x7FA7C9), Color(hex: 0xE7B69B)], startPoint: .top, endPoint: .bottom))
            }
            HStack(spacing: 0) {
                tile(d, .dark, side: 120).frame(width: 200, height: 130).background(Color(hex: 0x0A0D12))
                tile(d, .tinted, side: 120).frame(width: 200, height: 130).background(Color(hex: 0x1D2B3A))
            }
            caption("Telefonon, valós méretben")
        }
        .clipShape(RoundedRectangle(cornerRadius: 0))
        VStack(spacing: 16) { lockup(d, .light); lockup(d, .dark); caption("Logó") }
    }
    .padding(.vertical, 40)
}

@MainActor func sheet() -> some View {
    VStack(alignment: .leading, spacing: 0) {
        Text("Atlas · új ikon és logó: három irány")
            .font(.system(size: 46, weight: .bold)).foregroundStyle(Color(hex: 0x1B2A3A)).padding(.bottom, 10)
        ForEach(directions.indices, id: \.self) { i in
            if i > 0 { Rectangle().fill(Color(hex: 0x1B2A3A, 0.10)).frame(height: 2) }
            row(directions[i])
        }
    }
    .padding(60)
    .background(Color(hex: 0xECEFF3))
}

// MARK: - Rendering

@MainActor func write(_ view: some View, to url: URL) {
    let r = ImageRenderer(content: view)
    r.scale = 1
    guard let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else { fatalError("render failed: \(url.lastPathComponent)") }
    try! png.write(to: url)
    print("wrote \(url.lastPathComponent)")
}

// MARK: - main

let args = CommandLine.arguments
let outDir = URL(fileURLWithPath: args.count > 1 ? args[1] : ".")
let only = args.count > 2 ? args[2] : nil
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

// Outfit, the look's display face, for the wordmark.
let outfit = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("../BoopKit/Sources/BoopDesign/Resources/Outfit.ttf").standardizedFileURL
CTFontManagerRegisterFontsForURL(outfit as CFURL, .process, nil)

MainActor.assumeIsolated {
    for d in directions where only == nil || only == d.key {
        write(icon(d, .light), to: outDir.appendingPathComponent("\(d.key)-light.png"))
        write(icon(d, .dark), to: outDir.appendingPathComponent("\(d.key)-dark.png"))
        write(icon(d, .tinted), to: outDir.appendingPathComponent("\(d.key)-tinted.png"))
    }
    if only == nil { write(sheet(), to: outDir.appendingPathComponent("lap.png")) }
}
