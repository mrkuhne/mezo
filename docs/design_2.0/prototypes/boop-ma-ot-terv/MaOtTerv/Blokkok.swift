// The inner content of the Ma blocks, colour-parametrised so each design can dress it its own way.
import SwiftUI

/// Colours a block is drawn with: accent, text, quiet text, track.
struct Tinta {
    var szin: Color = P.brown
    var iras: Color = P.ink
    var halk: Color = P.ink2
    var alap: Color = P.line
    var gombIras: Color = P.cream
    /// Drawn on a dark block: Boop's face turns light.
    var sotet = false

    static let vilagos = Tinta()
    static let sotet = Tinta(szin: P.cream, iras: P.cream, halk: P.cream.opacity(0.72), alap: P.cream.opacity(0.22), gombIras: P.brown, sotet: true)
    static func egyseg(_ e: Egyseg) -> Tinta { Tinta(szin: e.strong) }
    static func teli(_ e: Egyseg) -> Tinta {
        Tinta(szin: P.cream, iras: P.cream, halk: P.cream.opacity(0.75), alap: P.cream.opacity(0.22), gombIras: e.strong, sotet: true)
    }
}

struct BoopFej: View {
    var t: Tinta = .vilagos
    var arc: CGFloat = 40

    var body: some View {
        HStack(spacing: 10) {
            BoopArc(meret: arc, szin: t.sotet ? P.cream : P.brown, szem: t.sotet ? P.brown : P.cream)
            VStack(alignment: .leading, spacing: 1) {
                Text("BOOP").font(.system(size: 11, weight: .bold)).tracking(1.6).foregroundStyle(t.iras)
                Text(D.boopIdo).font(.system(size: 12)).foregroundStyle(t.halk)
            }
            Spacer(minLength: 0)
        }
    }
}

struct BoopUzenet: View {
    var t: Tinta = .vilagos
    var cimMeret: CGFloat = 27
    var gomb: Color = P.brown
    var sorok = 5

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            BoopFej(t: t)
            Text(D.boopCim).font(.system(size: cimMeret, weight: .semibold, design: .serif)).foregroundStyle(t.iras)
                .fixedSize(horizontal: false, vertical: true)
            Text(D.boopSzoveg).font(.system(size: 15)).lineSpacing(3).lineLimit(sorok).foregroundStyle(t.halk)
                .fixedSize(horizontal: false, vertical: true)
            Gomb(szoveg: "Beszéljük meg", hatter: gomb, iras: t.gombIras, nyil: true).padding(.top, 2)
        }
    }
}

struct TegnapSor: View {
    var t: Tinta = .vilagos

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "moon.stars").font(.system(size: 15, weight: .medium)).foregroundStyle(t.szin)
                .frame(width: 34, height: 34).background(t.alap, in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text("Boop a tegnapodról").font(.system(size: 14, weight: .semibold)).foregroundStyle(t.iras)
                Text(D.tegnap).font(.system(size: 13)).foregroundStyle(t.halk).lineLimit(1)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(t.halk)
        }
    }
}

struct KajaTartalom: View {
    var t: Tinta
    var nagy: CGFloat = 30
    /// Narrow tile: the goal goes under the figure.
    var allo = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            let van = Text(D.kcalVan).font(.system(size: nagy, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(t.iras)
            let cel = Text("/ \(D.kcalCel) kcal").font(.system(size: 14, weight: .medium, design: .rounded)).foregroundStyle(t.halk)
            if allo {
                VStack(alignment: .leading, spacing: 0) { van; cel }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 4) { van; cel }
            }
            MakroSorok(szin: t.szin, iras: t.iras, halk: t.halk, alap: t.alap)
        }
    }
}

struct SportTartalom: View {
    var t: Tinta
    var gomb: Color
    var cim: CGFloat = 21
    /// The station already carries the title.
    var cimmel = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if cimmel { Text(D.sportCim).font(.system(size: cim, weight: .bold)).foregroundStyle(t.iras) }
            Text(D.sportReszlet).font(.system(size: 13)).foregroundStyle(t.halk)
            HStack(spacing: 8) {
                Text(D.lepes).font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(t.iras)
                Csik(ertek: D.lepesArany, szin: t.szin, alap: t.alap, magas: 5)
            }
            .padding(.top, 2)
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "play.fill").font(.system(size: 11))
                    Text("Indítás").font(.system(size: 14, weight: .semibold))
                }
                .foregroundStyle(t.gombIras).padding(.horizontal, 16).padding(.vertical, 9)
                .background(gomb, in: Capsule())
                Spacer()
            }
            .padding(.top, 2)
        }
    }
}

struct EgeszsegTartalom: View {
    var t: Tinta
    var gyuru: CGFloat = 64

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                Gyuru(ertek: D.egeszsegArany, szin: t.szin, alap: t.alap, vastag: 5)
                Text("5/6").font(.system(size: gyuru * 0.28, weight: .bold, design: .rounded)).foregroundStyle(t.iras)
            }
            .frame(width: gyuru, height: gyuru)
            VStack(alignment: .leading, spacing: 3) {
                Text(D.egeszseg).font(.system(size: 12, weight: .semibold)).foregroundStyle(t.halk)
                Text(D.egeszsegCim).font(.system(size: 17, weight: .bold)).foregroundStyle(t.iras)
                    .fixedSize(horizontal: false, vertical: true)
                Text(D.egeszsegAl).font(.system(size: 13)).foregroundStyle(t.halk).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct SzokasKovetkezo: View {
    var t: Tinta

    var body: some View {
        HStack(spacing: 12) {
            Circle().stroke(t.szin, lineWidth: 2).frame(width: 30, height: 30)
                .overlay(Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(t.szin.opacity(0.35)))
                .accessibilityLabel("Kipipálom")
            VStack(alignment: .leading, spacing: 1) {
                Text("Most jön").font(.system(size: 11, weight: .bold)).tracking(0.8).foregroundStyle(t.halk)
                Text(D.szokasKov).font(.system(size: 16, weight: .semibold)).foregroundStyle(t.iras)
                Text(D.szokasHorgony).font(.system(size: 13)).foregroundStyle(t.halk)
            }
            Spacer(minLength: 0)
        }
    }
}

struct SzokasTartalom: View {
    var t: Tinta = .vilagos

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 18) {
                Lanc(nev: "Reggeli lánc", lepesek: D.reggeliLanc, szin: t.szin, iras: t.iras, halk: t.halk)
                Lanc(nev: "Esti lánc", lepesek: D.estiLanc, szin: t.szin, iras: t.iras, halk: t.halk)
            }
            Rectangle().fill(t.alap).frame(height: 1)
            SzokasKovetkezo(t: t)
        }
    }
}

struct RutinSzamok: View {
    var t: Tinta

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(D.rutinSzamok, id: \.1) { s in
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.0).font(.system(size: 17, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(t.iras)
                    Text(s.1).font(.system(size: 11)).foregroundStyle(t.halk).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

struct RutinTartalom: View {
    var t: Tinta = .sotet
    var cimke: Color = P.cream.opacity(0.16)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                Cimke(szoveg: "Rutin", hatter: cimke, iras: t.iras)
                Cimke(szoveg: D.rutinHet, hatter: cimke, iras: t.iras)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(t.halk)
            }
            Text(D.rutinCim).font(.system(size: 24, weight: .semibold, design: .serif)).foregroundStyle(t.iras)
            HetekUtja(szin: t.szin, alap: t.alap)
            HStack(alignment: .bottom, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(D.suly).font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(t.iras)
                    Text(D.sulyCel).font(.system(size: 13)).foregroundStyle(t.halk)
                }
                SulyGorbe(szin: t.szin, halk: t.halk).frame(height: 52)
            }
            Rectangle().fill(t.alap).frame(height: 1)
            RutinSzamok(t: t)
        }
    }
}

struct JoslatPottyok: View {
    var t: Tinta

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0 ..< 12, id: \.self) { i in
                Circle().fill(i < 9 ? t.szin : t.alap).frame(width: 7, height: 7)
            }
        }
        .accessibilityLabel(D.joslat)
    }
}

struct SzakertoTartalom: View {
    var t: Tinta = .vilagos
    var cimke: Color = P.beige

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                Cimke(szoveg: "Szakértők", hatter: cimke, iras: t.iras)
                Cimke(szoveg: D.szakerto, hatter: cimke, iras: t.iras)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(t.halk)
            }
            HStack(spacing: 14) {
                Gyuru(ertek: 0.75, szin: t.szin, alap: t.alap, vastag: 4).frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 6) {
                    Text(D.kiserlet).font(.system(size: 14, weight: .semibold)).foregroundStyle(t.iras)
                    HStack(spacing: 8) {
                        JoslatPottyok(t: t)
                        Text(D.joslat).font(.system(size: 12)).foregroundStyle(t.halk)
                    }
                }
            }
            Rectangle().fill(t.alap).frame(height: 1)
            VStack(alignment: .leading, spacing: 10) {
                Text("Most jön").font(.system(size: 11, weight: .bold)).tracking(0.8).foregroundStyle(t.halk)
                Text(D.szakertoKerdes).font(.system(size: 16, weight: .semibold)).foregroundStyle(t.iras)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Gomb(szoveg: "Igen", hatter: t.szin, iras: t.gombIras)
                    Text("Nem").font(.system(size: 15, weight: .semibold)).foregroundStyle(t.iras)
                        .padding(.horizontal, 18).padding(.vertical, 11)
                        .overlay(Capsule().stroke(t.iras.opacity(0.35), lineWidth: 1.5))
                    Spacer()
                    Text(D.szakertoTobb).font(.system(size: 13, weight: .medium)).foregroundStyle(t.halk)
                }
            }
        }
    }
}

struct TanulasTartalom: View {
    var t: Tinta = .vilagos

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("HETI TANULÁS").font(.system(size: 11, weight: .bold)).tracking(1.4).foregroundStyle(t.halk)
                Spacer()
                Text(D.tanulasHet).font(.system(size: 12, weight: .medium)).foregroundStyle(t.halk)
            }
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(D.tanulasSzam).font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(t.iras)
                Text(D.tanulasValtas).font(.system(size: 13, weight: .medium, design: .rounded)).foregroundStyle(t.halk)
            }
            Text(D.tanulasCim).font(.system(size: 16, weight: .semibold)).foregroundStyle(t.iras)
                .fixedSize(horizontal: false, vertical: true)
            NapPottyok(szin: t.szin, iras: t.halk)
            HStack(spacing: 8) {
                Gomb(szoveg: "Megnézem", hatter: t.szin, iras: t.gombIras)
                Text("Rendben").font(.system(size: 15, weight: .semibold)).foregroundStyle(t.iras)
                    .padding(.horizontal, 18).padding(.vertical, 11)
                    .overlay(Capsule().stroke(t.iras.opacity(0.35), lineWidth: 1.5))
                Spacer()
            }
        }
    }
}

/// The unit's mark of a timeline entry: a round photo ringed in the unit colour, or its icon. Planned = dashed.
struct Jelolo: View {
    let e: Esemeny
    var fotoval = false
    var meret: CGFloat = 40

    var body: some View {
        Group {
            if fotoval, let f = e.foto {
                Foto(nev: f, szin: e.egyseg.tint).clipShape(Circle())
                    .overlay(Circle().stroke(e.egyseg.strong, lineWidth: 2.5))
                    .saturation(e.kesz ? 1 : 0.55)
            } else {
                Image(systemName: e.egyseg.icon).font(.system(size: meret * 0.38, weight: .medium))
                    .foregroundStyle(e.kesz ? e.egyseg.strong : P.ink3)
                    .frame(width: meret, height: meret)
                    .background(e.kesz ? e.egyseg.tint : .clear, in: Circle())
                    .overlay(Circle().stroke(e.kesz ? .clear : P.ink3.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])))
            }
        }
        .frame(width: meret, height: meret)
        .opacity(e.kesz ? 1 : 0.8)
    }
}

/// The "not refreshed" card with its retry button (offline / failed state).
struct HibaKartya: View {
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark").font(.system(size: 17, weight: .medium)).foregroundStyle(P.brown)
            Text("Nem frissült — nincs net.").font(.system(size: 15, weight: .medium)).foregroundStyle(P.ink)
            Spacer(minLength: 0)
            Gomb(szoveg: "Újra")
        }
        .padding(14).kartya(P.beige2, sugar: 24, perem: false)
    }
}

/// One timeline row: time, the unit's mark (icon or round photo), title and detail.
struct IdoSor: View {
    let e: Esemeny
    var fotoval = false
    var meret: CGFloat = 40

    var body: some View {
        HStack(spacing: 12) {
            Text(e.ido).font(.system(size: 13, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(e.kesz ? P.ink : P.ink3).frame(width: 44, alignment: .leading)
            Jelolo(e: e, fotoval: fotoval, meret: meret)
            VStack(alignment: .leading, spacing: 1) {
                Text(e.cim).font(.system(size: 15, weight: .semibold)).foregroundStyle(e.kesz ? P.ink : P.ink2)
                Text(e.reszlet).font(.system(size: 13)).foregroundStyle(P.ink2)
            }
            Spacer(minLength: 0)
            if e.most { Cimke(szoveg: "most", hatter: P.brown, iras: P.cream) }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The page frame every design shares: scroll, the fixed spine at the bottom, and a start position for screenshots.
struct Oldal<T: View>: View {
    var gorget: CGFloat
    var hatter: Color = P.ground
    /// The head runs up under the status bar (photo or colour block).
    var teteig = false
    @ViewBuilder var tartalom: () -> T
    @State private var hely = ScrollPosition(edge: .top)

    var body: some View {
        ScrollView(showsIndicators: false) {
            tartalom().padding(.bottom, 190)
        }
        .scrollPosition($hely)
        .ignoresSafeArea(edges: teteig ? .top : [])
        .background(hatter.ignoresSafeArea())
        .overlay(alignment: .bottom) {
            Gerinc()
                .padding(.top, 40)
                .background {
                    LinearGradient(stops: [.init(color: hatter.opacity(0), location: 0), .init(color: hatter.opacity(0.9), location: 0.34),
                                           .init(color: hatter, location: 1)], startPoint: .top, endPoint: .bottom)
                        .ignoresSafeArea(edges: .bottom).allowsHitTesting(false)
                }
        }
        .task {
            guard gorget > 0 else { return }
            try? await Task.sleep(for: .milliseconds(350))
            hely.scrollTo(y: gorget)
        }
    }
}

struct CaruselPottyok: View {
    var db = 3
    var aktiv = 0
    var szin: Color = P.brown

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0 ..< db, id: \.self) { i in
                Capsule().fill(i == aktiv ? szin : P.ink3.opacity(0.4)).frame(width: i == aktiv ? 18 : 6, height: 6)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
