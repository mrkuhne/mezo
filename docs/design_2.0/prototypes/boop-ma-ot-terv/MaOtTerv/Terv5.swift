// 5 · Napív — a dark brown block on top with the day's arc and the three scores; under it calm bands,
// each with its unit's colour block on the left.
import SwiftUI

struct Terv5: View {
    var gorget: CGFloat

    var body: some View {
        Oldal(gorget: gorget, teteig: true) {
            VStack(spacing: 0) {
                fejBlokk
                VStack(alignment: .leading, spacing: 12) {
                    if Beallitas.offline { HibaKartya() }
                    Szakaszcim(cim: "Idővonal", jobb: "7 esemény")
                }
                .padding(.horizontal, 16).padding(.top, 10)
                idovonal
                VStack(alignment: .leading, spacing: 12) {
                    Szakaszcim(cim: "A mai napod")
                    sav(.kaja, "KAJA", D.kajaPont) { KajaTartalom(t: .egyseg(.kaja), nagy: 26) }
                    sav(.sport, "SPORT", D.sportIdo) { SportTartalom(t: .egyseg(.sport), gomb: Egyseg.sport.strong, cim: 18) }
                    sav(.test, "EGÉSZSÉG", nil) { EgeszsegTartalom(t: .egyseg(.test), gyuru: 54) }
                    Szakaszcim(cim: "Ami hosszabban fut")
                    sav(.ma, "SZOKÁSOK", "2/6", ikon: "link") { SzokasTartalom() }
                    sav(.ma, "RUTIN", D.rutinHet, ikon: "flag.fill") { rutin }
                    sav(.kaja, nil, nil, ikon: "chart.line.uptrend.xyaxis") { TanulasTartalom(t: .egyseg(.kaja)) }
                    sav(.test, nil, nil, ikon: "person.2.fill") { SzakertoTartalom(t: .egyseg(.test), cimke: Egyseg.test.tint) }
                }
                .padding(.horizontal, 16).padding(.top, 8)
            }
        }
    }

    // The dark brown block: a real landscape toned into the brown, the day's arc, Boop inside it, the scores under it.
    private var fejBlokk: some View {
        VStack(spacing: 16) {
            HStack {
                KorGomb(ikon: "calendar", hatter: P.cream.opacity(0.16), iras: P.cream).accessibilityLabel("Naptár")
                Spacer()
                Text(D.datum).font(.system(size: 16, weight: .semibold)).foregroundStyle(P.cream)
                Spacer()
                KorGomb(ikon: "person.crop.circle", hatter: P.cream.opacity(0.16), iras: P.cream).accessibilityLabel("Fiók")
            }
            Napiv()
            Text(D.boopSzoveg).font(.system(size: 15)).lineSpacing(3).lineLimit(5).foregroundStyle(P.cream.opacity(0.82))
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .top, spacing: 14) {
                ForEach(D.pontok, id: \.nev) { p in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 1) {
                            Text("\(Int((p.ertek * 100).rounded()))").font(.system(size: 28, weight: .bold, design: .rounded)).monospacedDigit()
                            Text("%").font(.system(size: 13, weight: .semibold, design: .rounded)).opacity(0.7)
                        }
                        .foregroundStyle(P.cream)
                        Csik(ertek: p.ertek, szin: p.egyseg.kozep, alap: P.cream.opacity(0.2), magas: 5)
                        Text(p.nev).font(.system(size: 13, weight: .semibold)).foregroundStyle(P.cream)
                        Text(p.felirat).font(.system(size: 11)).foregroundStyle(P.cream.opacity(0.68))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
            Rectangle().fill(P.cream.opacity(0.18)).frame(height: 1)
            TegnapSor(t: .sotet)
        }
        .padding(.horizontal, 20).padding(.top, 66).padding(.bottom, 22)
        .background {
            ZStack {
                P.brown
                Foto(nev: "taj", szin: P.brown2).saturation(0.2).opacity(0.55)
                LinearGradient(colors: [P.brown.opacity(0.18), P.brown.opacity(0.66), P.brown.opacity(0.97)], startPoint: .top, endPoint: .bottom)
            }
        }
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 42, bottomTrailingRadius: 42, style: .continuous))
    }

    private var idovonal: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(D.ido) { e in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Circle().fill(e.kesz ? e.egyseg.strong : .clear)
                                .overlay(Circle().stroke(e.egyseg.strong, lineWidth: 1.5)).frame(width: 9, height: 9)
                            Text(e.ido).font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(P.ink2)
                            Spacer(minLength: 0)
                            if e.most { Cimke(szoveg: "most", hatter: P.brown, iras: P.cream) }
                        }
                        Text(e.cim).font(.system(size: 14, weight: .bold)).foregroundStyle(e.kesz ? P.ink : P.ink2).lineLimit(1)
                        Text(e.reszlet).font(.system(size: 12)).foregroundStyle(P.ink2).lineLimit(1)
                    }
                    .padding(12)
                    .frame(width: 176, alignment: .leading)
                    .background(e.kesz ? P.cream : .clear, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(e.kesz ? P.line : P.ink3.opacity(0.7), style: StrokeStyle(lineWidth: e.kesz ? 1 : 1.5, dash: e.kesz ? [] : [4, 4])))
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.top, 10)
    }

    /// One band: the unit's colour block on the left, its content on the right.
    private func sav<T: View>(_ e: Egyseg, _ cim: String?, _ jobb: String?, ikon: String? = nil, @ViewBuilder _ t: () -> T) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: ikon ?? e.icon).font(.system(size: 18, weight: .semibold)).foregroundStyle(P.cream)
                .frame(width: 48).frame(maxHeight: .infinity)
                .background(e.strong, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            VStack(alignment: .leading, spacing: 10) {
                if let cim {
                    HStack {
                        Text(cim).font(.system(size: 11, weight: .bold)).tracking(1.4).foregroundStyle(e.strong)
                        Spacer()
                        if let jobb { Text(jobb).font(.system(size: 12, weight: .bold)).foregroundStyle(P.ink2) }
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(P.ink3)
                    }
                }
                t()
            }
            .padding(.vertical, 6).padding(.trailing, 6)
        }
        .padding(10)
        .fixedSize(horizontal: false, vertical: true)
        .kartya(P.cream, sugar: 28)
    }

    private var rutin: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(D.rutinCim).font(.system(size: 21, weight: .semibold, design: .serif)).foregroundStyle(P.ink)
            HetekUtja()
            HStack(alignment: .bottom, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(D.suly).font(.system(size: 26, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(P.ink)
                    Text(D.sulyCel).font(.system(size: 13)).foregroundStyle(P.ink2)
                }
                SulyGorbe().frame(height: 44)
            }
            Rectangle().fill(P.line).frame(height: 1)
            RutinSzamok(t: .vilagos)
        }
    }
}

/// The day from waking to bedtime as an arc: the done part is bright, the events sit on it in their unit's colour,
/// and Boop's headline lives inside.
private struct Napiv: View {
    private let most = idoArany("12:30")

    var body: some View {
        GeometryReader { g in
            let r = min(g.size.width / 2 - 12, g.size.height - 14)
            let c = CGPoint(x: g.size.width / 2, y: g.size.height - 4)
            let pont: (Double) -> CGPoint = { f in
                let a = Double.pi * (1 + f)
                return CGPoint(x: c.x + r * CGFloat(cos(a)), y: c.y + r * CGFloat(sin(a)))
            }
            ZStack {
                FelIv(kozep: c, sugar: r).stroke(P.cream.opacity(0.22), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                FelIv(kozep: c, sugar: r).trim(from: 0, to: most)
                    .stroke(P.cream, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                ForEach(D.ido) { e in
                    Circle().fill(e.kesz ? e.egyseg.kozep : P.brown)
                        .overlay(Circle().stroke(e.kesz ? P.brown : e.egyseg.kozep, lineWidth: 2))
                        .frame(width: 13, height: 13)
                        .position(pont(idoArany(e.ido)))
                }
                Circle().fill(P.cream).frame(width: 20, height: 20)
                    .shadow(color: P.cream.opacity(0.9), radius: 10)
                    .position(pont(most))
                VStack(spacing: 7) {
                    BoopArc(meret: 34, szin: P.cream, szem: P.brown)
                    Text("BOOP  ·  \(D.boopIdo)").font(.system(size: 11, weight: .bold)).tracking(1.2).foregroundStyle(P.cream.opacity(0.72))
                    Text(D.boopCim).font(.system(size: 25, weight: .semibold, design: .serif)).foregroundStyle(P.cream)
                        .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
                    Gomb(szoveg: "Beszéljük meg", hatter: P.cream, iras: P.brown, nyil: true)
                }
                .frame(width: r * 1.55)
                .position(x: c.x, y: c.y - r * 0.46)
            }
        }
        .frame(height: 206)
        .overlay(alignment: .bottom) {
            HStack {
                Text("06:40 ébredés")
                Spacer()
                Text("lefekvés 22:30")
            }
            .font(.system(size: 11, weight: .medium, design: .rounded)).foregroundStyle(P.cream.opacity(0.62))
            .offset(y: 18)
        }
        .padding(.bottom, 16)
        .accessibilityElement(children: .contain)
    }
}

private struct FelIv: Shape {
    var kozep: CGPoint
    var sugar: CGFloat

    func path(in _: CGRect) -> Path {
        var p = Path()
        p.addArc(center: kozep, radius: sugar, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        return p
    }
}
