// 3 · A nap útja — the page is the day's path: a brown line with round photo stations; everything hangs on its time.
import SwiftUI

struct Terv3: View {
    var gorget: CGFloat

    var body: some View {
        Oldal(gorget: gorget) {
            VStack(alignment: .leading, spacing: 14) {
                fej
                if Beallitas.offline { HibaKartya() }
                BoopUzenet(cimMeret: 30).padding(.top, 2)
                TegnapSor().padding(14).kartya(P.beige, sugar: 24, perem: false)
                indulas
                Szakaszcim(cim: "A nap útja", jobb: "most 12:30")
                ut.padding(.top, 4)
                Szakaszcim(cim: "A hosszabb táv")
                RutinTartalom().padding(20).kartya(P.brown, perem: false)
                TanulasTartalom().padding(18).kartya(P.beige, perem: false)
                SzakertoTartalom().padding(18).kartya(P.cream)
            }
            .padding(.horizontal, 16).padding(.top, 8)
        }
    }

    private var fej: some View {
        HStack(spacing: 10) {
            KorGomb(ikon: "calendar").accessibilityLabel("Naptár")
            Text(D.datum).font(.system(size: 20, weight: .bold)).foregroundStyle(P.ink)
            Spacer()
            KorGomb(ikon: "person.crop.circle").accessibilityLabel("Fiók")
        }
    }

    // How the day starts: the three scores, and the health check under them.
    private var indulas: some View {
        VStack(spacing: 16) {
            HStack(spacing: 0) {
                ForEach(D.pontok, id: \.nev) { PontTarcsa(p: $0, meret: 76) }
            }
            Rectangle().fill(P.line).frame(height: 1)
            HStack {
                EgeszsegTartalom(t: .egyseg(.test), gyuru: 52)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(P.ink2)
            }
        }
        .padding(18).kartya(P.cream)
    }

    private var ut: some View {
        VStack(spacing: 0) {
            Allomas(ido: "06:40", cim: "Alvás", reszlet: "7 ó 46 p · ébredés 06:40", egyseg: .test, foto: "alvas") { EmptyView() }
            Allomas(ido: "07:10", cim: "Reggeli check-in", reszlet: "megvolt", egyseg: .naplo, foto: "naplo") { EmptyView() }
            Allomas(ido: "reggel", cim: "Reggeli lánc", reszlet: "2 a 3-ból megvan", egyseg: .ma, ikon: "link") {
                VStack(alignment: .leading, spacing: 12) {
                    Lanc(nev: "Reggeli lánc", lepesek: D.reggeliLanc)
                    Rectangle().fill(P.line).frame(height: 1)
                    SzokasKovetkezo(t: .vilagos)
                }
                .padding(14).kartya(P.beige, sugar: 24, perem: false)
            }
            Allomas(ido: "07:40", cim: "Zabkása áfonyával", reszlet: "410 kcal · 32 g fehérje", egyseg: .kaja, foto: "kaja") { EmptyView() }
            Allomas(ido: "12:30", cim: "Csirke rizzsel", reszlet: "640 kcal · 48 g fehérje", egyseg: .kaja, foto: "kaja2", most: true) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Cimke(szoveg: "KAJA · a mai keret", hatter: Egyseg.kaja.strong, iras: P.cream)
                        Spacer()
                        Text(D.kajaPont).font(.system(size: 12, weight: .bold)).foregroundStyle(Egyseg.kaja.strong)
                    }
                    KajaTartalom(t: .egyseg(.kaja), nagy: 28)
                }
                .padding(14).background(Egyseg.kaja.tint, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
            Allomas(ido: "17:30", cim: "Felsőtest · húzás", reszlet: nil, egyseg: .sport, foto: "sport", kesz: false) {
                VStack(alignment: .leading, spacing: 10) {
                    Cimke(szoveg: "SPORT · még hátravan", hatter: Egyseg.sport.strong, iras: P.cream)
                    SportTartalom(t: .egyseg(.sport), gomb: Egyseg.sport.strong, cimmel: false)
                }
                .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                .background(Egyseg.sport.tint, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
            Allomas(ido: "21:30", cim: "Esti zárás", reszlet: "Még hátravan", egyseg: .naplo, foto: "naplo", kesz: false) {
                Lanc(nev: "Esti lánc", lepesek: D.estiLanc)
                    .padding(14).kartya(P.beige, sugar: 24, perem: false)
            }
            Allomas(ido: "22:30", cim: "Lefekvés", reszlet: "Ma este ekkorra ágyban", egyseg: .test, foto: "alkony", kesz: false, utolso: true) { EmptyView() }
        }
    }
}

/// One station of the day's path: the mark on the line, the time, and what belongs to it.
private struct Allomas<T: View>: View {
    let ido: String
    let cim: String
    let reszlet: String?
    let egyseg: Egyseg
    var foto: String? = nil
    var ikon: String? = nil
    var kesz = true
    var most = false
    var utolso = false
    @ViewBuilder var tartalom: () -> T

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 4) {
                jel
                if !utolso {
                    Fuggoleges()
                        .stroke(P.brown.opacity(kesz ? 0.6 : 0.35),
                                style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: kesz ? [] : [1, 7]))
                        .frame(width: 3).frame(maxHeight: .infinity)
                }
            }
            .frame(width: 56)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(ido).font(.system(size: 13, weight: .semibold, design: .rounded)).monospacedDigit()
                        .foregroundStyle(kesz ? egyseg.strong : P.ink3)
                    if most { Cimke(szoveg: "most", hatter: P.brown, iras: P.cream) }
                    Spacer(minLength: 0)
                }
                .padding(.top, 6)
                Text(cim).font(.system(size: 18, weight: .bold)).foregroundStyle(kesz ? P.ink : P.ink2)
                if let reszlet { Text(reszlet).font(.system(size: 14)).foregroundStyle(P.ink2) }
                tartalom().padding(.top, 4)
            }
            .padding(.bottom, utolso ? 4 : 22)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var jel: some View {
        if let foto {
            Foto(nev: foto, szin: egyseg.tint).frame(width: 56, height: 56).clipShape(Circle())
                .overlay(Circle().stroke(egyseg.strong, lineWidth: 3))
                .saturation(kesz ? 1 : 0.5).opacity(kesz ? 1 : 0.85)
        } else {
            Image(systemName: ikon ?? egyseg.icon).font(.system(size: 20, weight: .semibold)).foregroundStyle(P.cream)
                .frame(width: 56, height: 56).background(egyseg.strong, in: Circle())
        }
    }
}

private struct Fuggoleges: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        return p
    }
}
