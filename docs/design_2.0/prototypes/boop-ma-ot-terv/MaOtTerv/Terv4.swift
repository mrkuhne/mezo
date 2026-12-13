// 4 · Lapozó — a calm white page: Boop speaks openly on top, one big stage of photo cards to swipe,
// the next things to do in a colour-coded queue, the long-running things as four tinted tiles.
import SwiftUI

struct Terv4: View {
    var gorget: CGFloat

    var body: some View {
        Oldal(gorget: gorget, hatter: P.cream) {
            VStack(alignment: .leading, spacing: 16) {
                fej
                if Beallitas.offline { HibaKartya() }
                boop
                gyuruk
                Szakaszcim(cim: "A mai napod", jobb: "lapozz")
            }
            .padding(.horizontal, 16).padding(.top, 8)
            szinpad
            VStack(alignment: .leading, spacing: 14) {
                Szakaszcim(cim: "Most jön", jobb: "3 teendő")
                sor
                Szakaszcim(cim: "Ami hosszabban fut")
                csempek
                TegnapSor().padding(16).kartya(P.beige, perem: false)
                Szakaszcim(cim: "Idővonal", jobb: "7 esemény")
                VStack(spacing: 14) { ForEach(D.ido) { IdoSor(e: $0) } }
                    .padding(18).kartya(P.ground)
            }
            .padding(.horizontal, 16).padding(.top, 18)
        }
    }

    private var fej: some View {
        HStack(spacing: 10) {
            Text(D.datum).font(.system(size: 15, weight: .semibold)).foregroundStyle(P.ink2)
            Spacer()
            KorGomb(ikon: "calendar").accessibilityLabel("Naptár")
            KorGomb(ikon: "person.crop.circle").accessibilityLabel("Fiók")
        }
    }

    // No card around Boop: the headline is the page's opening line.
    private var boop: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Text("BOOP").font(.system(size: 11, weight: .bold)).tracking(1.6).foregroundStyle(P.brown)
                    Text("·  \(D.boopIdo)").font(.system(size: 12)).foregroundStyle(P.ink2)
                }
                Text(D.boopCim).font(.system(size: 36, weight: .semibold, design: .serif)).foregroundStyle(P.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(D.boopSzoveg).font(.system(size: 16)).lineSpacing(4).lineLimit(5).foregroundStyle(P.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                Gomb(szoveg: "Beszéljük meg", nyil: true).padding(.top, 4)
            }
            BoopArc(meret: 58)
        }
    }

    // The three scores as one quiet strip of thin rings.
    private var gyuruk: some View {
        HStack(spacing: 0) {
            ForEach(Array(D.pontok.enumerated()), id: \.offset) { i, p in
                if i > 0 { Spacer(minLength: 6) }
                HStack(spacing: 8) {
                    ZStack {
                        Gyuru(ertek: p.ertek, szin: P.brown, vastag: 3.5)
                        Text("\(Int((p.ertek * 100).rounded()))").font(.system(size: 15, weight: .bold, design: .rounded))
                            .monospacedDigit().foregroundStyle(P.ink)
                    }
                    .frame(width: 46, height: 46)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(p.nev).font(.system(size: 13, weight: .semibold)).foregroundStyle(P.ink)
                        Text(p.felirat).font(.system(size: 11)).foregroundStyle(P.ink2)
                    }
                    .lineLimit(1).fixedSize()
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 14)
        .background(P.beige, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    // The stage: tall photo cards, one at a time, the next one peeking in. Dots under the row.
    private var szinpad: some View {
        VStack(spacing: 14) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    lap(.kaja, "KAJA", "kaja", D.kajaPont) { KajaTartalom(t: .egyseg(.kaja)) }
                    lap(.sport, "SPORT", "sport", D.sportIdo) { SportTartalom(t: .egyseg(.sport), gomb: Egyseg.sport.strong) }
                    lap(.test, "EGÉSZSÉG", "egeszseg", D.egeszseg) { EgeszsegTartalom(t: .egyseg(.test)) }
                }
                .scrollTargetLayout()
                .padding(.horizontal, 16)
            }
            .scrollTargetBehavior(.viewAligned)
            CaruselPottyok()
        }
        .padding(.top, 12)
    }

    private func lap<T: View>(_ e: Egyseg, _ nev: String, _ foto: String, _ jobb: String, @ViewBuilder _ t: () -> T) -> some View {
        ZStack(alignment: .bottom) {
            Foto(nev: foto, szin: e.tint)
            t().padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(P.cream.opacity(0.95), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                .padding(10)
        }
        .overlay(alignment: .topLeading) { Cimke(szoveg: nev, hatter: e.strong, iras: P.cream).padding(14) }
        .overlay(alignment: .topTrailing) { Cimke(szoveg: jobb, hatter: P.cream.opacity(0.94), iras: P.ink).padding(14) }
        .frame(width: 340, height: 430)
        .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
    }

    // What is next, whichever area it comes from; the bar on the left says which.
    private var sor: some View {
        VStack(spacing: 10) {
            teendo(.ma, "Szokások · \(D.szokasHorgony)", D.szokasKov) {
                Circle().stroke(P.brown, lineWidth: 2).frame(width: 32, height: 32)
                    .overlay(Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(P.brown.opacity(0.35)))
                    .accessibilityLabel("Kipipálom")
            }
            teendo(.test, "Szakértők · \(D.szakerto) · \(D.szakertoTobb)", D.szakertoKerdes, alul: true) {
                HStack(spacing: 6) {
                    kis("Igen", teli: true, szin: Egyseg.test.strong)
                    kis("Nem", teli: false, szin: Egyseg.test.strong)
                }
            }
            teendo(.kaja, "Heti tanulás · \(D.tanulasHet) · \(D.tanulasSzam) (\(D.tanulasValtas))", D.tanulasCim, alul: true) {
                HStack(spacing: 6) {
                    kis("Megnézem", teli: true, szin: Egyseg.kaja.strong)
                    kis("Rendben", teli: false, szin: Egyseg.kaja.strong)
                }
            }
        }
    }

    private func teendo<T: View>(_ e: Egyseg, _ felso: String, _ cim: String, alul: Bool = false,
                                 @ViewBuilder _ jobb: () -> T) -> some View {
        HStack(spacing: 12) {
            Capsule().fill(e.strong).frame(width: 5)
            VStack(alignment: .leading, spacing: 3) {
                Text(felso).font(.system(size: 12, weight: .medium)).foregroundStyle(P.ink2).lineLimit(1)
                Text(cim).font(.system(size: 16, weight: .semibold)).foregroundStyle(P.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if alul { jobb().padding(.top, 7) }
            }
            Spacer(minLength: 4)
            if !alul { jobb() }
        }
        .padding(.vertical, 14).padding(.leading, 12).padding(.trailing, 14)
        .fixedSize(horizontal: false, vertical: true)
        .kartya(P.ground, sugar: 24)
    }

    private func kis(_ szoveg: String, teli: Bool, szin: Color) -> some View {
        Text(szoveg).font(.system(size: 13, weight: .semibold)).foregroundStyle(teli ? P.cream : szin)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(teli ? szin : .clear, in: Capsule())
            .overlay(Capsule().stroke(szin.opacity(teli ? 0 : 0.5), lineWidth: 1.5))
    }

    private var csempek: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                csempe("Szokások", "link", P.beige, P.brown, "2/3 · 0/3", "reggeli és esti lánc") {
                    HStack(spacing: 5) {
                        ForEach(Array((D.reggeliLanc + D.estiLanc).enumerated()), id: \.offset) { _, k in
                            Circle().fill(k ? P.brown : .clear).overlay(Circle().stroke(P.brown.opacity(k ? 1 : 0.4), lineWidth: 1.5))
                                .frame(width: 13, height: 13)
                        }
                    }
                }
                csempe("Rutin", "flag.fill", P.brown, P.cream, D.suly, "\(D.rutinHet) · \(D.sulyCel)", sotet: true) {
                    SulyGorbe(szin: P.cream, halk: P.cream.opacity(0.6)).frame(height: 30)
                }
            }
            HStack(spacing: 12) {
                csempe("Heti tanulás", "chart.line.uptrend.xyaxis", Egyseg.kaja.tint, Egyseg.kaja.strong, D.tanulasSzam, D.tanulasValtas) {
                    NapPottyok(szin: Egyseg.kaja.strong)
                }
                csempe("Szakértők", "person.2.fill", Egyseg.test.tint, Egyseg.test.strong, "9/12", "jóslat bejött · egy mérés hiányzik") {
                    JoslatPottyok(t: .egyseg(.test))
                }
            }
        }
    }

    private func csempe<T: View>(_ nev: String, _ ikon: String, _ hatter: Color, _ szin: Color, _ szam: String, _ al: String,
                                 sotet: Bool = false, @ViewBuilder _ rajz: () -> T) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: ikon).font(.system(size: 14, weight: .semibold)).foregroundStyle(sotet ? P.brown : P.cream)
                    .frame(width: 34, height: 34).background(sotet ? P.cream : szin, in: Circle())
                Spacer()
                Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .bold)).foregroundStyle(sotet ? P.cream.opacity(0.7) : P.ink2)
            }
            Text(nev).font(.system(size: 14, weight: .semibold)).foregroundStyle(sotet ? P.cream.opacity(0.8) : P.ink2).padding(.top, 4)
            Text(szam).font(.system(size: 26, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(sotet ? P.cream : P.ink)
            Text(al).font(.system(size: 12)).foregroundStyle(sotet ? P.cream.opacity(0.75) : P.ink2).lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            rajz()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .topLeading).frame(height: 200)
        .background(hatter, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
