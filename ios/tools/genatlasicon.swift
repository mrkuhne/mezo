// Generates the Atlas app icon: the woven ring (owner decision 2026-12-23, 14-decisions.md #313, mezo-r36n9.523).
//
//   swift ios/tools/genatlasicon.swift <out-dir>      # writes icon.png, icon-dark.png, icon-tinted.png
//
// Five bands, one per area colour of Atlas · Porcelán; each band's round head lies on the next one's tail. The colours
// are copied from `PCTokens.swift` and the drawing mirrors `PCAtlasMark` (PCSurfaces.swift): BoopDesign is iOS-only, so
// this macOS script cannot import it. Change the two together.
import AppKit
import SwiftUI

enum Look: String, CaseIterable { case light = "icon", dark = "icon-dark", tinted = "icon-tinted" }

func rgb(_ hex: UInt32) -> Color {
    Color(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
}

let side: CGFloat = 1024

struct Ground: View {
    let look: Look
    var body: some View {
        // the page's own light: cool from the top left, warm from the bottom right
        let base: UInt32 = look == .light ? 0xF7F6F3 : look == .dark ? 0x121A26 : 0x1C1C1C
        let cool: UInt32 = look == .light ? 0xC9E3F9 : look == .dark ? 0x1D3C5A : 0x333333
        let warm: UInt32 = look == .light ? 0xFFDCC9 : look == .dark ? 0x3B241B : 0x262626
        ZStack {
            rgb(base)
            RadialGradient(colors: [rgb(cool), rgb(cool).opacity(0)], center: .topLeading, startRadius: 0, endRadius: side * 0.95)
            RadialGradient(colors: [rgb(warm), rgb(warm).opacity(0)], center: .bottomTrailing, startRadius: 0, endRadius: side * 0.95)
        }
    }
}

struct Ring: View {
    let look: Look
    private var hues: [Color] {
        switch look {
        case .light: [0x27B5A9, 0xDDA741, 0x64A3E3, 0xDB8469, 0xA98DDB].map(rgb)
        case .dark: [0x5BCDC1, 0xDBB066, 0x83BDF8, 0xF2A086, 0xC2A8F1].map(rgb)
        // the system paints this one with the chosen tint, so the bands differ in lightness only
        case .tinted: [0xF2F2F2, 0xC4C4C4, 0xE4E4E4, 0xB6B6B6, 0xD4D4D4].map(rgb)
        }
    }

    var body: some View {
        let shade = rgb(0x0B1620).opacity(look == .light ? 0.22 : 0.5)
        Canvas { ctx, size in
            let s = size.width, c = CGPoint(x: s / 2, y: s / 2), w = s * 0.170, r = s * 0.270
            var band = Path()
            band.addEllipse(in: CGRect(x: c.x - r - w / 2, y: c.y - r - w / 2, width: 2 * r + w, height: 2 * r + w))
            band.addEllipse(in: CGRect(x: c.x - r + w / 2, y: c.y - r + w / 2, width: 2 * r - w, height: 2 * r - w))
            ctx.clip(to: band, style: FillStyle(eoFill: true))
            // from the last to the first; then the front half of the last again, so the overlap runs all the way round
            for (i, from) in [(4, 0.0), (3, 0.0), (2, 0.0), (1, 0.0), (0, 0.0), (4, 0.5)] {
                let start = Double(i) * 72 - 90, end = (start + 72) * .pi / 180
                let head = Path(ellipseIn: CGRect(x: c.x + cos(end) * r - w / 2, y: c.y + sin(end) * r - w / 2, width: w, height: w))
                var arc = Path()
                arc.addArc(center: c, radius: r, startAngle: .degrees(start + 72 * from), endAngle: .degrees(start + 72), clockwise: false)
                ctx.drawLayer { l in
                    l.addFilter(.shadow(color: shade, radius: s * 0.02))
                    l.fill(head, with: .color(hues[i]))
                }
                ctx.stroke(arc, with: .color(hues[i]), style: StrokeStyle(lineWidth: w, lineCap: .butt))
                ctx.fill(head, with: .color(hues[i]))
            }
        }
        .shadow(color: shade.opacity(0.6), radius: side * 0.018, y: side * 0.012)
    }
}

@MainActor func write(_ look: Look, to dir: URL) throws {
    let renderer = ImageRenderer(content: ZStack { Ground(look: look); Ring(look: look) }.frame(width: side, height: side))
    renderer.scale = 1
    // redrawn without an alpha channel: the App Store refuses a transparent icon
    guard let image = renderer.cgImage,
          let ctx = CGContext(data: nil, width: Int(side), height: Int(side), bitsPerComponent: 8, bytesPerRow: 0,
                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { throw CocoaError(.fileWriteUnknown) }
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
    guard let flat = ctx.makeImage(), let png = NSBitmapImageRep(cgImage: flat).representation(using: .png, properties: [:])
    else { throw CocoaError(.fileWriteUnknown) }
    try png.write(to: dir.appendingPathComponent(look.rawValue + ".png"))
}

guard CommandLine.arguments.count == 2 else { print("usage: swift genatlasicon.swift <out-dir>"); exit(1) }
let out = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
for look in Look.allCases { try MainActor.assumeIsolated { try write(look, to: out) } }
