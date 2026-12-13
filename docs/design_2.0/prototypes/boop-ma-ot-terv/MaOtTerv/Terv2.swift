// 2 · Csempék — the whole day at a glance in soft tiles: one brown tile, unit tiles in their own colour, photo tiles.
import SwiftUI

struct Terv2: View {
    var gorget: CGFloat
    private let res: CGFloat = 12

    var body: some View {
        Oldal(gorget: gorget) {
            VStack(spacing: res) {
                fej
                if Beallitas.offline { HibaKartya() }
                boop
                HStack(spacing: res) { ForEach(D.pontok, id: \.nev) { pontCsempe($0) } }
                HStack(alignment: .top, spacing: res) {
                    kaja
                    VStack(spacing: res) { egeszseg; tegnap }
                }
                sport
                HStack(alignment: .top, spacing: res) { szokasok; tanulas }
                rutin
                SzakertoTartalom().padding(18).frame(maxWidth: .infinity, alignment: .leading)
                    .background(P.cream, in: alak(30, 44, 30, 44))
                    .overlay(alak(30, 44, 30, 44).stroke(P.line))
                Szakaszcim(cim: "Idővonal", jobb: "7 esemény").padding(.top, 6)
            }
            .padding(.horizontal, 16).padding(.top, 8)
            idovonal
        }
    }

    /// Soft, slightly uneven corners — the tiles are not a rigid grid.
    private func alak(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat) -> UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: a, bottomLeadingRadius: d, bottomTrailingRadius: c, topTrailingRadius: b, style: .continuous)
    }

    private var fej: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                Text(D.datumRovid).font(.system(size: 34, weight: .bold)).foregroundStyle(P.ink)
                Text(D.napNev).font(.system(size: 17, weight: .medium)).foregroundStyle(P.ink2)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            KorGomb(ikon: "calendar", meret: 46).accessibilityLabel("Naptár")
            KorGomb(ikon: "person.crop.circle", meret: 46).accessibilityLabel("Fiók")
        }
        .padding(.bottom, 4)
    }

    private var boop: some View {
        BoopUzenet(t: .sotet, cimMeret: 26, gomb: P.cream)
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(P.brown, in: alak(44, 28, 44, 28))
    }

    private func pontCsempe(_ p: Pont) -> some View {
        PontTarcsa(p: p, meret: 68, szin: p.egyseg.strong)
            .padding(.vertical, 14).padding(.horizontal, 4)
            .frame(maxWidth: .infinity)
            .background(P.beige, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var kaja: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Cimke(szoveg: "KAJA", hatter: Egyseg.kaja.strong, iras: P.cream)
                Spacer()
                Text(D.kajaPont).font(.system(size: 12, weight: .bold)).foregroundStyle(Egyseg.kaja.strong)
            }
            KajaTartalom(t: .egyseg(.kaja), nagy: 32, allo: true)
            Spacer(minLength: 0)
            Foto(nev: "kaja", szin: Egyseg.kaja.strong.opacity(0.4)).frame(height: 104)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .topLeading).frame(height: 372)
        .background(Egyseg.kaja.tint, in: alak(30, 30, 30, 44))
    }

    private var egeszseg: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                Cimke(szoveg: "EGÉSZSÉG", hatter: Egyseg.test.strong, iras: P.cream)
                Spacer(minLength: 0)
                ZStack {
                    Gyuru(ertek: D.egeszsegArany, szin: Egyseg.test.strong, vastag: 4)
                    Text("5/6").font(.system(size: 12, weight: .bold, design: .rounded)).foregroundStyle(P.ink)
                }
                .frame(width: 40, height: 40)
            }
            Text(D.egeszseg).font(.system(size: 12, weight: .semibold)).foregroundStyle(P.ink2)
            Text(D.egeszsegCim).font(.system(size: 16, weight: .bold)).foregroundStyle(P.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(D.egeszsegAl).font(.system(size: 12)).foregroundStyle(P.ink2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .topLeading).frame(height: 180)
        .background(Egyseg.test.tint, in: alak(30, 44, 30, 30))
    }

    private var tegnap: some View {
        Foto(nev: "alkony", szin: P.brown2)
            .overlay { LinearGradient(colors: [.clear, .black.opacity(0.62)], startPoint: .center, endPoint: .bottom) }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Boop a tegnapodról").font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                    Text(D.tegnap).font(.system(size: 12)).foregroundStyle(.white.opacity(0.88)).lineLimit(2)
                }
                .padding(14)
            }
            .overlay(alignment: .topTrailing) {
                Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .bold)).foregroundStyle(P.ink)
                    .frame(width: 30, height: 30).background(P.cream.opacity(0.92), in: Circle()).padding(10)
            }
            .frame(height: 180)
            .clipShape(alak(30, 30, 44, 30))
            .accessibilityElement(children: .combine)
    }

    private var sport: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Cimke(szoveg: "SPORT", hatter: P.cream.opacity(0.2), iras: P.cream)
                    Cimke(szoveg: D.sportIdo, hatter: P.cream.opacity(0.2), iras: P.cream)
                }
                SportTartalom(t: .teli(.sport), gomb: P.cream)
            }
            Foto(nev: "sport", szin: P.cream.opacity(0.3)).frame(width: 128, height: 128).clipShape(Circle())
                .overlay(Circle().stroke(P.cream.opacity(0.55), lineWidth: 2))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Egyseg.sport.strong, in: alak(28, 44, 28, 44))
    }

    private var szokasok: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Cimke(szoveg: "Szokások", hatter: P.brown, iras: P.cream)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(P.ink2)
            }
            Lanc(nev: "Reggeli lánc", lepesek: D.reggeliLanc)
            Lanc(nev: "Esti lánc", lepesek: D.estiLanc)
            Rectangle().fill(P.line).frame(height: 1)
            SzokasKovetkezo(t: .vilagos)
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .topLeading).frame(height: 330)
        .background(P.beige, in: alak(44, 30, 30, 30))
    }

    private var tanulas: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("HETI TANULÁS").font(.system(size: 11, weight: .bold)).tracking(1.2).foregroundStyle(P.ink2)
            Text(D.tanulasHet).font(.system(size: 12, weight: .medium)).foregroundStyle(P.ink2)
            Text(D.tanulasSzam).font(.system(size: 28, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(P.ink)
            Text(D.tanulasValtas).font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(P.ink2)
            Text(D.tanulasCim).font(.system(size: 14, weight: .semibold)).foregroundStyle(P.ink)
                .fixedSize(horizontal: false, vertical: true)
            NapPottyok().padding(.top, 2)
            Spacer(minLength: 0)
            VStack(spacing: 6) {
                Text("Megnézem").font(.system(size: 14, weight: .semibold)).foregroundStyle(P.cream)
                    .frame(maxWidth: .infinity).padding(.vertical, 9).background(P.brown, in: Capsule())
                Text("Rendben").font(.system(size: 14, weight: .semibold)).foregroundStyle(P.ink)
                    .frame(maxWidth: .infinity).padding(.vertical, 9)
                    .overlay(Capsule().stroke(P.ink.opacity(0.35), lineWidth: 1.5))
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .topLeading).frame(height: 330)
        .background(P.cream, in: alak(30, 30, 44, 30))
        .overlay(alak(30, 30, 44, 30).stroke(P.line))
    }

    private var rutin: some View {
        RutinTartalom(t: Tinta(szin: P.brown, iras: P.ink, halk: P.ink2, alap: P.ink.opacity(0.12)), cimke: P.cream)
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(P.beige2, in: alak(44, 30, 44, 30))
    }

    // The day as a row of small tiles; done ones are filled with their unit's colour, planned ones are outlined.
    private var idovonal: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(D.ido) { e in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Jelolo(e: e, fotoval: true, meret: 46)
                            Spacer()
                            if e.most { Cimke(szoveg: "most", hatter: P.brown, iras: P.cream) }
                        }
                        Text(e.ido).font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(P.ink2)
                        Text(e.cim).font(.system(size: 14, weight: .bold)).foregroundStyle(P.ink).lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(e.reszlet).font(.system(size: 12)).foregroundStyle(P.ink2).lineLimit(2)
                        Spacer(minLength: 0)
                    }
                    .padding(12)
                    .frame(width: 146, height: 176, alignment: .topLeading)
                    .background(e.kesz ? e.egyseg.tint : P.ground, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .stroke(e.kesz ? .clear : P.ink3.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])))
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.top, 10)
    }
}
