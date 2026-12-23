import SwiftUI
import AppKit
import CoreText
extension Color { init(_ h: UInt32, _ a: Double = 1) { self.init(.sRGB, red: Double((h>>16)&0xFF)/255, green: Double((h>>8)&0xFF)/255, blue: Double(h&0xFF)/255, opacity: a) } }
enum V { case light, dark, tinted }
func pc(_ v: V, _ l: UInt32, _ d: UInt32, _ a: Double = 1) -> Color { Color(v == .light ? l : d, a) }
let S: CGFloat = 1024
struct Ground: View { var v: V; var body: some View { let c = pc(v, 0xC9E3F9, 0x1D3C5A), w = pc(v, 0xFFDCC9, 0x3B241B)
    ZStack { pc(v, 0xF7F6F3, 0x121A26)
        RadialGradient(colors: [c, c.opacity(0)], center: .topLeading, startRadius: 0, endRadius: S*0.95)
        RadialGradient(colors: [w, w.opacity(0)], center: .bottomTrailing, startRadius: 0, endRadius: S*0.95) }.frame(width: S, height: S) } }
// teal, honey, blue, rose, violet
func hues(_ v: V) -> [Color] { [pc(v,0x27B5A9,0x5BCDC1), pc(v,0xDDA741,0xDBB066), pc(v,0x64A3E3,0x83BDF8), pc(v,0xDB8469,0xF2A086), pc(v,0xA98DDB,0xC2A8F1)] }
func deep(_ v: V) -> [Color] { [pc(v,0x15968B,0x3DB0A4), pc(v,0xC48C22,0xC2944A), pc(v,0x4587CC,0x63A0E0), pc(v,0xC56A4E,0xDB8469), pc(v,0x8E6FC6,0xA98DDB)] }
func ink(_ v: V) -> LinearGradient { LinearGradient(colors: [pc(v,0x2A4159,0xFFFFFF), pc(v,0x15222F,0xD3DCE6)], startPoint: .topLeading, endPoint: .bottomTrailing) }
func shade(_ v: V) -> Color { Color(0x0B1620, v == .light ? 0.22 : 0.5) }

struct Poly: Shape { var pts: [(CGFloat, CGFloat)]
    func path(in r: CGRect) -> Path { var p = Path(); for (i, q) in pts.enumerated() { let c = CGPoint(x: r.minX+r.width*q.0, y: r.minY+r.height*q.1); i == 0 ? p.move(to: c) : p.addLine(to: c) }; return p } }

struct Ring: View { var v: V; var s: CGFloat; var d: CGFloat; var w: CGFloat; var gap: Double
    var body: some View { ZStack { ForEach(0..<5, id: \.self) { i in
        Circle().trim(from: Double(i)/5+gap, to: Double(i+1)/5-gap).stroke(hues(v)[i], style: .init(lineWidth: s*w, lineCap: .round))
            .frame(width: s*d, height: s*d).rotationEffect(.degrees(-90)) } }
        .shadow(color: shade(v).opacity(0.6), radius: s*0.018, y: s*0.012) } }

// 1: ring + A
struct M1: View { var v: V; var s: CGFloat; var body: some View { ZStack { Ring(v: v, s: s, d: 0.68, w: 0.082, gap: 0.034)
    Poly(pts: [(0.370,0.620),(0.5,0.355),(0.630,0.620)]).stroke(ink(v), style: .init(lineWidth: s*0.086, lineCap: .round, lineJoin: .round))
    .shadow(color: shade(v), radius: s*0.012, y: s*0.01) }.frame(width: s, height: s) } }

// 2: woven ring, each band's round head lies on the next one's tail; open centre
struct M2: View { var v: V; var s: CGFloat
    var body: some View { Canvas { ctx, sz in
        let c = CGPoint(x: s/2, y: s/2), r = s*0.27, w = s*0.170, h = hues(v)
        var ann = Path(); ann.addEllipse(in: .init(x: c.x-r-w/2, y: c.y-r-w/2, width: 2*r+w, height: 2*r+w)); ann.addEllipse(in: .init(x: c.x-r+w/2, y: c.y-r+w/2, width: 2*r-w, height: 2*r-w))
        ctx.clip(to: ann, style: .init(eoFill: true))
        func arc(_ i: Int, _ f: Double) -> Path { var p = Path(); p.addArc(center: c, radius: r, startAngle: .degrees(Double(i)*72-90+72*f), endAngle: .degrees(Double(i+1)*72-90), clockwise: false); return p }
        func head(_ i: Int) -> Path { let t = (Double(i+1)*72-90) * .pi/180; return Path(ellipseIn: .init(x: c.x+cos(t)*r-w/2, y: c.y+sin(t)*r-w/2, width: w, height: w)) }
        // each head falls on the next tail; the last pass redraws the front of band 4 so the overlap closes
        for (i, f) in [(4,0.0),(3,0.0),(2,0.0),(1,0.0),(0,0.0),(4,0.5)] {
            ctx.drawLayer { l in l.addFilter(.shadow(color: shade(v).opacity(1), radius: s*0.020)); l.fill(head(i), with: .color(h[i])) }
            ctx.stroke(arc(i, f), with: .color(h[i]), style: .init(lineWidth: w, lineCap: .butt)); ctx.fill(head(i), with: .color(h[i]))
        } }.frame(width: s, height: s) } }

// 3: ring + matte white porcelain core
struct M3: View { var v: V; var s: CGFloat; var body: some View { ZStack { Ring(v: v, s: s, d: 0.66, w: 0.105, gap: 0.040)
    Circle().fill(RadialGradient(colors: [pc(v,0xFFFFFF,0xFFFFFF), pc(v,0xE4E9EF,0xC9D3DE)], center: .init(x: 0.36, y: 0.30), startRadius: 0, endRadius: s*0.26))
        .frame(width: s*0.32, height: s*0.32).shadow(color: shade(v), radius: s*0.028, y: s*0.022) }.frame(width: s, height: s) } }

// 4: A with a five-colour arc for its crossbar
struct M4: View { var v: V; var s: CGFloat; var body: some View { ZStack {
    Poly(pts: [(0.245,0.755),(0.5,0.245),(0.755,0.755)]).stroke(ink(v), style: .init(lineWidth: s*0.115, lineCap: .round, lineJoin: .round)).shadow(color: shade(v), radius: s*0.022, y: s*0.018)
    ForEach(0..<5, id: \.self) { i in Circle().trim(from: 0.302 + Double(4-i)*0.0792 + 0.017, to: 0.302 + Double(5-i)*0.0792 - 0.017)
        .stroke(hues(v)[i], style: .init(lineWidth: s*0.062, lineCap: .round)).frame(width: s*0.0, height: s*0.0) }
    HStack(spacing: s*0.016) { ForEach(0..<5, id: \.self) { i in Capsule().fill(hues(v)[i]).frame(width: s*0.044, height: s*[0.075,0.125,0.175,0.125,0.075][i]) } }.offset(y: s*0.135)
    }.frame(width: s, height: s) } }

// 5: A of nested bands
struct M5: View { var v: V; var s: CGFloat; var body: some View { let h = hues(v), order = [0,2,4,3,1]
    ZStack { ForEach(0..<5, id: \.self) { k in let top = 0.205 + 0.118*CGFloat(k), half = 0.315 - 0.0655*CGFloat(k)
        Poly(pts: [(0.5-half,0.775),(0.5,top),(0.5+half,0.775)]).stroke(h[order[k]], style: .init(lineWidth: s*0.040, lineCap: .round, lineJoin: .round)) } }
    .shadow(color: shade(v).opacity(0.5), radius: s*0.014, y: s*0.01).frame(width: s, height: s) } }

// 6: A folded from two ribbons
struct M6: View { var v: V; var s: CGFloat; var body: some View { let w = s*0.170
    ZStack {
        Poly(pts: [(0.5,0.265),(0.745,0.735)]).stroke(LinearGradient(colors: [pc(v,0xA98DDB,0xC2A8F1), pc(v,0xDB8469,0xF2A086), pc(v,0xDDA741,0xDBB066)], startPoint: .init(x: 0.46, y: 0.24), endPoint: .init(x: 0.74, y: 0.78)), style: .init(lineWidth: w, lineCap: .round))
            .shadow(color: shade(v).opacity(0.7), radius: s*0.02, y: s*0.014)
        Poly(pts: [(0.5,0.265),(0.255,0.735)]).stroke(LinearGradient(colors: [pc(v,0x64A3E3,0x83BDF8), pc(v,0x27B5A9,0x5BCDC1)], startPoint: .init(x: 0.54, y: 0.24), endPoint: .init(x: 0.3, y: 0.7)), style: .init(lineWidth: w, lineCap: .round))
            .shadow(color: shade(v).opacity(1), radius: s*0.024, x: s*0.006, y: s*0.010)
    }.frame(width: s, height: s) } }

struct D { let t, l: String; let m: (V, CGFloat) -> AnyView }
let ds: [D] = [
 .init(t: "1 · Gyűrű, benne A", l: "Öt szín körben, középen a betű", m: { AnyView(M1(v: $0, s: $1)) }),
 .init(t: "2 · Összefonódó gyűrű", l: "Az öt szín egymásba kapaszkodik", m: { AnyView(M2(v: $0, s: $1)) }),
 .init(t: "3 · Gyűrű, fehér maggal", l: "A gyöngy helyett sima porcelán", m: { AnyView(M3(v: $0, s: $1)) }),
 .init(t: "4 · A két szalagból", l: "Hideg és meleg szalag összehajtva", m: { AnyView(M6(v: $0, s: $1)) })]
@MainActor func tile(_ d: D, _ v: V, _ s: CGFloat) -> some View { ZStack { Ground(v: v); d.m(v, S) }.frame(width: S, height: S).grayscale(v == .tinted ? 1 : 0).scaleEffect(s/S).frame(width: s, height: s)
    .clipShape(RoundedRectangle(cornerRadius: s*0.2237, style: .continuous)).shadow(color: .black.opacity(0.16), radius: s*0.04, y: s*0.02) }
@MainActor func card(_ d: D) -> some View { VStack(alignment: .leading, spacing: 18) {
    VStack(alignment: .leading, spacing: 4) { Text(d.t).font(.system(size: 32, weight: .bold)).foregroundStyle(Color(0x1B2A3A)); Text(d.l).font(.system(size: 21)).foregroundStyle(Color(0x4B5A6B)) }
    HStack(alignment: .top, spacing: 22) { tile(d, .light, 330)
        VStack(spacing: 16) { tile(d, .dark, 157); tile(d, .tinted, 157) } }
    HStack(spacing: 0) { tile(d, .light, 120).frame(width: 150, height: 160).background(.white)
        tile(d, .light, 60).frame(width: 90, height: 160).background(LinearGradient(colors: [Color(0x7FA7C9), Color(0xE7B69B)], startPoint: .top, endPoint: .bottom))
        HStack(spacing: 8) { d.m(.light, 84); Text("ATLAS").font(.custom("Outfit", size: 32).weight(.semibold)).tracking(7).foregroundStyle(Color(0x1B2A3A)) }.frame(width: 269, height: 160).background(Color(0xFAF9F7)) }
}.frame(width: 509, alignment: .leading) }
@MainActor var sheet: some View { VStack(alignment: .leading, spacing: 50) {
    Text("Atlas ikon · második kör, gyöngy nélkül").font(.system(size: 44, weight: .bold)).foregroundStyle(Color(0x1B2A3A))
    ForEach(0..<2, id: \.self) { r in HStack(spacing: 70) { ForEach(0..<2, id: \.self) { c in card(ds[r*2+c]) } } }
}.padding(56).background(Color(0xECEFF3)) }
let a = CommandLine.arguments
CTFontManagerRegisterFontsForURL(URL(fileURLWithPath: a[2]) as CFURL, .process, nil)
MainActor.assumeIsolated { let r = ImageRenderer(content: sheet); r.scale = 1
    let rep = NSBitmapImageRep(data: r.nsImage!.tiffRepresentation!)!
    try! rep.representation(using: .jpeg, properties: [.compressionFactor: 0.9])!.write(to: URL(fileURLWithPath: a[1])) }
