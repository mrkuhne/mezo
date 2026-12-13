// 1 · Nyitókép — a real photo opens the day; Boop's message sits on it in a frosted panel.
import SwiftUI

struct Terv1: View {
    var gorget: CGFloat

    var body: some View {
        Oldal(gorget: gorget, teteig: true) {
            VStack(spacing: 0) {
                hos
                VStack(spacing: 14) {
                    if Beallitas.offline { HibaKartya() }
                    pontok
                    TegnapSor().padding(16).kartya(P.beige, perem: false)
                    Szakaszcim(cim: "A mai napod", jobb: "3 terület")
                }
                .padding(.horizontal, 16).padding(.top, 14)
                napod
                VStack(spacing: 14) {
                    szokasok
                    rutin
                    TanulasTartalom().padding(18).kartya(P.beige, perem: false)
                    SzakertoTartalom().padding(18).kartya(P.cream)
                    Szakaszcim(cim: "Idővonal", jobb: "7 esemény")
                    idovonal
                }
                .padding(.horizontal, 16).padding(.top, 20)
            }
        }
    }

    // The photo runs up under the status bar; the date and the two buttons float on it.
    private var hos: some View {
        ZStack(alignment: .bottom) {
            Foto(nev: "reggel", szin: P.sand)
                .frame(height: 590)
                .overlay(alignment: .top) {
                    LinearGradient(colors: [.black.opacity(0.38), .clear], startPoint: .top, endPoint: .bottom).frame(height: 190)
                }
                .overlay(alignment: .bottom) {
                    LinearGradient(colors: [P.ground.opacity(0), P.ground], startPoint: .top, endPoint: .bottom).frame(height: 120)
                }
            BoopUzenet(cimMeret: 28)
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 32, style: .continuous).stroke(.white.opacity(0.55)))
                .shadow(color: P.brown.opacity(0.18), radius: 24, y: 10)
                .padding(.horizontal, 16)
        }
        .overlay(alignment: .top) {
            HStack {
                KorGomb(ikon: "calendar", hatter: P.cream.opacity(0.92)).accessibilityLabel("Naptár")
                Spacer()
                Text(D.datum).font(.system(size: 16, weight: .semibold)).foregroundStyle(P.ink)
                    .padding(.horizontal, 16).padding(.vertical, 11)
                    .background(P.cream.opacity(0.92), in: Capsule())
                Spacer()
                KorGomb(ikon: "person.crop.circle", hatter: P.cream.opacity(0.92)).accessibilityLabel("Fiók")
            }
            .padding(.horizontal, 16).padding(.top, 66)
        }
    }

    private var pontok: some View {
        HStack(spacing: 0) {
            ForEach(D.pontok, id: \.nev) { PontTarcsa(p: $0, meret: 88) }
        }
        .padding(.vertical, 18).padding(.horizontal, 8)
        .kartya(P.cream)
    }

    // Three photo cards to swipe; each wears its unit's colour. The dots sit under the row, never in a card.
    private var napod: some View {
        VStack(spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    lap(.kaja, "KAJA", "kaja", D.kajaPont) { KajaTartalom(t: .egyseg(.kaja)) }
                    lap(.sport, "SPORT", "sport", D.sportIdo) { SportTartalom(t: .egyseg(.sport), gomb: Egyseg.sport.strong) }
                    lap(.test, "EGÉSZSÉG", "egeszseg", D.egeszseg) { EgeszsegTartalom(t: .egyseg(.test)) }
                }
                .padding(.horizontal, 16)
            }
            CaruselPottyok()
        }
        .padding(.top, 12)
    }

    private func lap<T: View>(_ e: Egyseg, _ nev: String, _ foto: String, _ jobb: String, @ViewBuilder _ t: () -> T) -> some View {
        VStack(spacing: 0) {
            Foto(nev: foto, szin: e.tint).frame(height: 176)
                .overlay(alignment: .topLeading) { Cimke(szoveg: nev, hatter: e.strong, iras: P.cream).padding(12) }
                .overlay(alignment: .topTrailing) { Cimke(szoveg: jobb, hatter: P.cream.opacity(0.94), iras: P.ink).padding(12) }
            t().padding(16).frame(maxWidth: .infinity, minHeight: 170, alignment: .topLeading)
        }
        .frame(width: 312)
        .background(e.tint)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var szokasok: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Cimke(szoveg: "Szokások", hatter: P.brown, iras: P.cream)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(P.ink2)
            }
            SzokasTartalom()
        }
        .padding(18).kartya(P.cream)
    }

    // The one dark brown card of the page: the Rutin, under a strip of its own photo.
    private var rutin: some View {
        VStack(spacing: 0) {
            Foto(nev: "ut", szin: P.brown2).frame(height: 132)
                .overlay { LinearGradient(colors: [P.brown.opacity(0.05), P.brown], startPoint: .top, endPoint: .bottom) }
            RutinTartalom().padding(.horizontal, 20).padding(.bottom, 20).padding(.top, 2)
        }
        .background(P.brown)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var idovonal: some View {
        VStack(spacing: 14) {
            ForEach(D.ido) { IdoSor(e: $0, fotoval: true, meret: 46) }
        }
        .padding(18).kartya(P.cream)
    }
}
