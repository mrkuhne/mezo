// Shared palette, invented sample content and small parts for the five Ma designs (throwaway spike).
import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32, _ alpha: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: alpha)
    }
}

/// The palette: one dominant colour (Ma = dark brown) on beige and off-white.
enum P {
    static let ground = Color(hex: 0xF7F3EC)
    static let beige = Color(hex: 0xE9E0D2)
    static let beige2 = Color(hex: 0xDDD1BF)
    static let brown = Color(hex: 0x4A3426)
    static let brown2 = Color(hex: 0x6B4A35)
    static let sand = Color(hex: 0xB08D6E)
    static let ink = Color(hex: 0x2B211B)
    static let ink2 = Color(hex: 0x6F6258)
    static let ink3 = Color(hex: 0xA2968B)
    static let line = Color(hex: 0x2B211B, 0.10)
    static let cream = Color(hex: 0xFBF8F2)
}

/// A unit of the day wears the colour of the section it belongs to.
enum Egyseg {
    case ma, kaja, sport, naplo, test

    var strong: Color {
        switch self {
        case .ma: P.brown
        case .kaja: Color(hex: 0x2F4A3A)
        case .sport: Color(hex: 0xB5531F)
        case .naplo: Color(hex: 0x23405C)
        case .test: Color(hex: 0x6A2E3A)
        }
    }

    var tint: Color {
        switch self {
        case .ma: P.beige
        case .kaja: Color(hex: 0xDCE5DA)
        case .sport: Color(hex: 0xF1DCCB)
        case .naplo: Color(hex: 0xD9E1EA)
        case .test: Color(hex: 0xEBD9DB)
        }
    }

    /// A mid tone of the unit colour, for marks on the dark brown block.
    var kozep: Color {
        switch self {
        case .ma: P.sand
        case .kaja: Color(hex: 0x9CC2A6)
        case .sport: Color(hex: 0xEE9A62)
        case .naplo: Color(hex: 0x8FB1D6)
        case .test: Color(hex: 0xD293A0)
        }
    }

    var icon: String {
        switch self {
        case .ma: "sun.max.fill"
        case .kaja: "fork.knife"
        case .sport: "figure.run"
        case .naplo: "book.closed.fill"
        case .test: "heart.fill"
        }
    }
}

// MARK: - Invented sample content (never the owner's data)

struct Pont { let nev: String; let ertek: Double; let felirat: String; let egyseg: Egyseg }
struct Makro { let nev: String; let van: Int; let cel: Int }
struct Esemeny: Identifiable {
    let id = UUID()
    let ido: String; let cim: String; let reszlet: String; let egyseg: Egyseg
    var kesz = true; var foto: String? = nil; var most = false
}

enum D {
    static let datum = "Dec. 13., Vasárnap"
    static let datumRovid = "Dec. 13."
    static let napNev = "Vasárnap"
    static let pontok = [
        Pont(nev: "Terhelés", ertek: 0.62, felirat: "Közepes nap", egyseg: .sport),
        Pont(nev: "Regeneráció", ertek: 0.78, felirat: "Jól töltesz", egyseg: .test),
        Pont(nev: "Alvás", ertek: 0.84, felirat: "7 ó 46 p", egyseg: .test),
    ]
    static let boopIdo = "ma 07:42"
    static let boopCim = "Ma bírod a terhelést"
    static let boopSzoveg = "Jól aludtál, a pulzusod nyugodt. A délutáni edzés mehet teljes erővel, este viszont feküdj le időben, hogy holnap is így ébredj."
    static let tegnap = "Tegnap jól osztottad be az erődet."

    static let kajaPont = "78 pont"
    static let kcalVan = "1 240"
    static let kcalCel = "2 400"
    static let kcalArany = 1240.0 / 2400.0
    static let makrok = [Makro(nev: "Fehérje", van: 86, cel: 160), Makro(nev: "Szénhidrát", van: 120, cel: 260), Makro(nev: "Zsír", van: 40, cel: 80)]

    static let sportIdo = "17:30"
    static let sportCim = "Felsőtest · húzás"
    static let sportReszlet = "6 gyakorlat · kb. 60 perc"
    static let lepes = "6 240 lépés"
    static let lepesArany = 6240.0 / 8000.0

    static let egeszseg = "5/6 normál"
    static let egeszsegArany = 5.0 / 6.0
    static let egeszsegCim = "Nyugalmi pulzus rendben"
    static let egeszsegAl = "A szívritmus-változékonyság a szokásos sávban"

    static let reggeliLanc = [true, true, false]
    static let estiLanc = [false, false, false]
    static let szokasKov = "Pohár víz"
    static let szokasHorgony = "ébredés után, a konyhában"

    static let rutinHet = "3. hét / 12"
    static let rutinCim = "Szálkásítás tavaszig"
    static let suly = "82,4 kg"
    static let sulyCel = "cél 78,0 kg"
    static let sulyok: [Double] = [84.6, 84.2, 84.3, 83.7, 83.4, 83.1, 82.9, 82.4]
    static let sulyTerv: [Double] = [82.4, 81.9, 81.3, 80.8]
    static let rutinSzamok = [("2 400", "kcal edzésnapon"), ("22:30", "alvás"), ("4×", "edzés a héten")]

    static let szakerto = "Alvás"
    static let kiserlet = "Kísérlet · egy mérés hiányzik"
    static let joslat = "Jóslatok: 9/12 bejött"
    static let szakertoKerdes = "Fáradtabban ébredtél a szokásosnál?"
    static let szakertoTobb = "+2 további ma"

    static let tanulasHet = "dec. 7. – 13."
    static let tanulasSzam = "−120 kcal"
    static let tanulasCim = "Kicsit kevesebb kell, mint hittük"
    static let tanulasValtas = "2 520 → 2 400 kcal"
    static let napok = ["H", "K", "Sz", "Cs", "P", "Sz", "V"]
    static let napOk = [true, true, false, true, true, true, false]

    static let ido: [Esemeny] = [
        Esemeny(ido: "06:40", cim: "Alvás", reszlet: "7 ó 46 p · ébredés 06:40", egyseg: .test, foto: "alvas"),
        Esemeny(ido: "07:10", cim: "Reggeli check-in", reszlet: "megvolt", egyseg: .naplo, foto: "naplo"),
        Esemeny(ido: "07:40", cim: "Zabkása áfonyával", reszlet: "410 kcal · 32 g fehérje", egyseg: .kaja, foto: "kaja"),
        Esemeny(ido: "12:30", cim: "Csirke rizzsel", reszlet: "640 kcal · 48 g fehérje", egyseg: .kaja, foto: "kaja2", most: true),
        Esemeny(ido: "17:30", cim: "Felsőtest · húzás", reszlet: "Még hátravan", egyseg: .sport, kesz: false, foto: "sport"),
        Esemeny(ido: "21:30", cim: "Esti zárás", reszlet: "Még hátravan", egyseg: .naplo, kesz: false, foto: "naplo"),
        Esemeny(ido: "22:30", cim: "Lefekvés", reszlet: "Ma este ekkorra ágyban", egyseg: .test, kesz: false, foto: "alkony"),
    ]
}

/// Launch switches: `-allapot offline` shows the "not refreshed" card.
enum Beallitas {
    static let offline = UserDefaults.standard.string(forKey: "allapot") == "offline"
}

/// Where a clock time sits between waking (06:40) and bedtime (22:30), 0…1.
func idoArany(_ ido: String) -> Double {
    let r = ido.split(separator: ":").compactMap { Double($0) }
    guard r.count == 2 else { return 0 }
    return min(1, max(0, (r[0] * 60 + r[1] - 400) / 950))
}

// MARK: - Parts

/// A real photo from the bundle; a quiet tone when the file is missing.
struct Foto: View {
    let nev: String
    var szin: Color = P.beige2
    private static var tar: [String: UIImage] = [:]

    private var kep: UIImage? {
        if let k = Self.tar[nev] { return k }
        let k = UIImage(named: nev + ".jpg")
        if let k { Self.tar[nev] = k }
        return k
    }

    var body: some View {
        GeometryReader { g in
            Group {
                if let kep {
                    Image(uiImage: kep).resizable().scaledToFill()
                } else {
                    ZStack {
                        LinearGradient(colors: [szin.opacity(0.55), szin], startPoint: .topLeading, endPoint: .bottomTrailing)
                        Circle().fill(.white.opacity(0.20)).frame(width: g.size.width * 0.8)
                            .offset(x: g.size.width * 0.28, y: -g.size.height * 0.22)
                        Circle().fill(.black.opacity(0.06)).frame(width: g.size.width * 0.6)
                            .offset(x: -g.size.width * 0.3, y: g.size.height * 0.32)
                    }
                }
            }
            .frame(width: g.size.width, height: g.size.height)
            .clipped()
        }
    }
}

struct Gyuru: View {
    var ertek: Double
    var szin: Color
    var alap: Color = P.line
    var vastag: CGFloat = 5

    var body: some View {
        ZStack {
            Circle().stroke(alap, lineWidth: vastag)
            Circle().trim(from: 0, to: ertek)
                .stroke(szin, style: StrokeStyle(lineWidth: vastag, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}

/// One of the three day scores: ring, percent, name, caption.
struct PontTarcsa: View {
    let p: Pont
    var meret: CGFloat = 86
    var szin: Color = P.brown
    var iras: Color = P.ink
    var halk: Color = P.ink2
    var alap: Color = P.line

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Gyuru(ertek: p.ertek, szin: szin, alap: alap, vastag: meret > 70 ? 6 : 4)
                Text("\(Int((p.ertek * 100).rounded()))")
                    .font(.system(size: meret * 0.34, weight: .semibold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(iras)
                + Text("%").font(.system(size: meret * 0.15, weight: .medium, design: .rounded)).foregroundStyle(halk)
            }
            .frame(width: meret, height: meret)
            VStack(spacing: 2) {
                Text(p.nev).font(.system(size: 14, weight: .semibold)).foregroundStyle(iras)
                Text(p.felirat).font(.system(size: 12)).foregroundStyle(halk)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

struct Csik: View {
    var ertek: Double
    var szin: Color
    var alap: Color = P.line
    var magas: CGFloat = 6

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(alap)
                Capsule().fill(szin).frame(width: max(magas, g.size.width * min(1, ertek)))
            }
        }
        .frame(height: magas)
    }
}

struct MakroSorok: View {
    var szin: Color
    var iras: Color = P.ink
    var halk: Color = P.ink2
    var alap: Color = P.line

    var body: some View {
        VStack(spacing: 9) {
            ForEach(D.makrok, id: \.nev) { m in
                VStack(spacing: 4) {
                    HStack {
                        Text(m.nev).font(.system(size: 12, weight: .medium)).foregroundStyle(halk)
                        Spacer()
                        Text("\(m.van) / \(m.cel) g").font(.system(size: 12, weight: .semibold, design: .rounded))
                            .monospacedDigit().foregroundStyle(iras)
                    }
                    Csik(ertek: Double(m.van) / Double(m.cel), szin: szin, alap: alap, magas: 5)
                }
            }
        }
    }
}

struct Cimke: View {
    let szoveg: String
    var hatter: Color = P.beige
    var iras: Color = P.ink
    var ikon: String? = nil

    var body: some View {
        HStack(spacing: 5) {
            if let ikon { Image(systemName: ikon).font(.system(size: 10, weight: .semibold)) }
            Text(szoveg).font(.system(size: 12, weight: .semibold))
        }
        .foregroundStyle(iras)
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(hatter, in: Capsule())
    }
}

struct Gomb: View {
    let szoveg: String
    var hatter: Color = P.brown
    var iras: Color = P.cream
    var nyil = false

    var body: some View {
        HStack(spacing: 6) {
            Text(szoveg).font(.system(size: 15, weight: .semibold))
            if nyil { Image(systemName: "arrow.right").font(.system(size: 12, weight: .bold)) }
        }
        .foregroundStyle(iras)
        .padding(.horizontal, 18).padding(.vertical, 11)
        .background(hatter, in: Capsule())
    }
}

struct KorGomb: View {
    let ikon: String
    var hatter: Color = P.beige
    var iras: Color = P.ink
    var meret: CGFloat = 42

    var body: some View {
        Image(systemName: ikon).font(.system(size: meret * 0.4, weight: .medium)).foregroundStyle(iras)
            .frame(width: meret, height: meret).background(hatter, in: Circle())
    }
}

/// Boop's face: a calm round mark, never an emoji.
struct BoopArc: View {
    var meret: CGFloat = 44
    var szin: Color = P.brown
    var szem: Color = P.cream

    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [P.sand, szin], startPoint: .topLeading, endPoint: .bottomTrailing))
            HStack(spacing: meret * 0.16) {
                Capsule().fill(szem).frame(width: meret * 0.09, height: meret * 0.2)
                Capsule().fill(szem).frame(width: meret * 0.09, height: meret * 0.2)
            }
            .offset(y: -meret * 0.03)
        }
        .frame(width: meret, height: meret)
        .accessibilityLabel("Boop")
    }
}

struct Szakaszcim: View {
    let cim: String
    var jobb: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(cim).font(.system(size: 20, weight: .bold)).foregroundStyle(P.ink)
            Spacer()
            if let jobb { Text(jobb).font(.system(size: 13, weight: .medium)).foregroundStyle(P.ink2) }
        }
        .padding(.top, 8)
    }
}

/// A habit chain: filled dots are done links.
struct Lanc: View {
    let nev: String
    let lepesek: [Bool]
    var szin: Color = P.brown
    var iras: Color = P.ink
    var halk: Color = P.ink2

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(nev).font(.system(size: 13, weight: .semibold)).foregroundStyle(iras)
                Spacer()
                Text("\(lepesek.filter { $0 }.count)/\(lepesek.count)")
                    .font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(halk)
            }
            HStack(spacing: 0) {
                ForEach(Array(lepesek.enumerated()), id: \.offset) { i, kesz in
                    ZStack {
                        Circle().fill(kesz ? szin : .clear)
                        Circle().stroke(kesz ? szin : halk.opacity(0.45), lineWidth: 1.5)
                        if kesz { Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)).foregroundStyle(P.cream) }
                    }
                    .frame(width: 22, height: 22)
                    if i < lepesek.count - 1 {
                        Rectangle().fill(kesz ? szin : halk.opacity(0.3)).frame(height: 1.5).frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }
}

/// Weight history (solid) and the plan ahead (dashed).
struct SulyGorbe: View {
    var szin: Color = P.brown
    var halk: Color = P.sand

    var body: some View {
        GeometryReader { g in
            let mind = D.sulyok + D.sulyTerv.dropFirst()
            let lo = (mind.min() ?? 0) - 0.3, hi = (mind.max() ?? 1) + 0.3
            let lepes = g.size.width / CGFloat(mind.count - 1)
            let pont: (Int) -> CGPoint = { i in
                CGPoint(x: CGFloat(i) * lepes, y: g.size.height * CGFloat(1 - (mind[i] - lo) / (hi - lo)))
            }
            let n = D.sulyok.count
            ZStack {
                Path { p in
                    p.move(to: pont(0))
                    for i in 1 ..< n { p.addLine(to: pont(i)) }
                }
                .stroke(szin, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                Path { p in
                    p.move(to: pont(n - 1))
                    for i in n ..< mind.count { p.addLine(to: pont(i)) }
                }
                .stroke(halk, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 5]))
                Circle().fill(szin).frame(width: 9, height: 9).position(pont(n - 1))
            }
        }
    }
}

struct HetekUtja: View {
    var kesz = 3
    var ossz = 12
    var szin: Color = P.brown
    var alap: Color = P.line

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0 ..< ossz, id: \.self) { i in
                Capsule().fill(i < kesz ? szin : alap).frame(height: i == kesz - 1 ? 8 : 5)
            }
        }
        .frame(height: 8)
        .accessibilityLabel("\(kesz). hét a \(ossz)-ből")
    }
}

struct NapPottyok: View {
    var szin: Color = P.brown
    var iras: Color = P.ink2

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0 ..< 7, id: \.self) { i in
                VStack(spacing: 5) {
                    Circle().fill(D.napOk[i] ? szin : .clear)
                        .overlay(Circle().stroke(D.napOk[i] ? szin : iras.opacity(0.4), lineWidth: 1.5))
                        .frame(width: 12, height: 12)
                    Text(D.napok[i]).font(.system(size: 11, weight: .medium)).foregroundStyle(iras)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

/// The app's spine, unchanged in every design: the „Kérdezd Boopot” bar, four tabs and the plus.
struct Gerinc: View {
    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                BoopArc(meret: 26)
                Text("Kérdezd Boopot").font(.system(size: 15, weight: .medium)).foregroundStyle(P.ink2)
                Spacer()
                Image(systemName: "mic.fill").font(.system(size: 14)).foregroundStyle(P.ink3)
            }
            .padding(.horizontal, 14).frame(height: 46)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(P.line))
            HStack(spacing: 10) {
                HStack(spacing: 0) {
                    ful("sun.max.fill", "Ma", true)
                    ful("book.closed.fill", "Napló", false)
                    ful("figure.run", "Edzés", false)
                    ful("heart.fill", "Test", false)
                }
                .padding(.horizontal, 6).frame(height: 62)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().stroke(P.line))
                Image(systemName: "plus").font(.system(size: 22, weight: .semibold)).foregroundStyle(P.cream)
                    .frame(width: 62, height: 62).background(P.brown, in: Circle())
                    .accessibilityLabel("Rögzítés")
            }
        }
        .padding(.horizontal, 16).padding(.bottom, 4)
    }

    private func ful(_ ikon: String, _ nev: String, _ aktiv: Bool) -> some View {
        VStack(spacing: 3) {
            Image(systemName: ikon).font(.system(size: 18, weight: .medium))
            Text(nev).font(.system(size: 11, weight: aktiv ? .bold : .medium))
        }
        .foregroundStyle(aktiv ? P.cream : P.ink2)
        .frame(maxWidth: .infinity).frame(height: 50)
        .background(aktiv ? P.brown : .clear, in: Capsule())
    }
}

extension View {
    func kartya(_ szin: Color = P.cream, sugar: CGFloat = 28, perem: Bool = true) -> some View {
        self.background(szin, in: RoundedRectangle(cornerRadius: sugar, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: sugar, style: .continuous).stroke(perem ? P.line : .clear))
    }
}
