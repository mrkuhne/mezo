#if DEBUG
import SwiftUI

/// The kit on one page (`-mentaKit YES`, on the Ma tab): every Menta component with invented content, for the
/// design-system screenshots and as the reference composition for the five pages. Design preview only.
struct MentaKitGallery: View {
    @State private var done = false
    @State private var portions = 1.0
    @State private var range = "het"

    var body: some View {
        MTPage(tab: .ma, marks: marks) {
            MTHero(eyebrow: "például", lead: "Jó reggelt,", title: "ma erős napod lehet.",
                   text: "Jól aludtál, a tegnapi terhelés belefért. Edzés 17:30-kor.", object: "dumbbell") {
                MTPill(title: "Reggeli check-in") {}
            }
            .mtMargin().mtAppear(0)

            HStack(spacing: MT.s3) {
                MTMetricTile(label: "Regeneráció", value: "82", object: "mint") {
                    MTChip(text: "+6", ink: .leaf, symbol: "arrow.up.right")
                }
                MTMetricTile(label: "Terhelés", value: "64", object: "kettlebell", ink: .peach) {
                    MTChip(text: "sávban", ink: .peach)
                }
                MTMetricTile(label: "Alvás", value: "7:40", object: "pillow", ink: .sky) {
                    MTChip(text: "+35 p", ink: .sky, symbol: "arrow.up.right")
                }
            }
            .mtMargin().mtAppear(1)

            MTAtlasNote(eyebrow: "ATLAS ÉSZREVETTE", text: "A késői vacsorák után átlagosan 40 perccel rövidebb a mélyalvásod.",
                        detail: "Az elmúlt 3 hét 9 estéje alapján.", moreTitle: "Miért?", onMore: {}, sample: true)
                .mtMargin().mtAppear(2)

            VStack(alignment: .leading, spacing: MT.s3) {
                MTSectionHead(title: "Mai étkezések", line: "3 rögzítve", more: "Mind", onMore: {}).mtMargin()
                MTRail {
                    MTProductCard(object: "breakfast", title: "Zabkása bogyókkal", line: "07:40 · reggeli", value: "420", unit: "kcal",
                                  chip: MTChip(text: "4,5", ink: .leaf, symbol: "star.fill")) {}
                    MTProductCard(object: "bowl", title: "Csirkés rizstál", line: "12:30 · ebéd", value: "640", unit: "kcal") {}
                    MTProductCard(object: "dinner", title: "Lazac spárgával", line: "terv · vacsora", value: "560", unit: "kcal",
                                  coin: (symbol: "plus", done: done, label: "Megettem", action: { done.toggle() })) {}
                    MTProductCard(object: "snack", title: "Alma, mandula", line: "ötlet", value: "190", unit: "kcal") {}
                }
            }
            .mtAppear(3)

            MTObjectSlab(object: "bowl", objectSize: 120) {
                VStack(alignment: .leading, spacing: MT.s4) {
                    Text("NAPI KERET").font(MT.over).tracking(1.6).foregroundStyle(MT.ink3)
                    MTPriceTag(value: "1 180", unit: "kcal", was: "2 350", delta: MTDelta(text: "maradt", ink: .leaf))
                    MTBar(label: "Fehérje", value: "96 / 150 g", fraction: 0.64, ink: .berry)
                    MTBar(label: "Szénhidrát", value: "140 / 240 g", fraction: 0.58, ink: .sun)
                    MTBar(label: "Zsír", value: "38 / 70 g", fraction: 0.54, ink: .leaf)
                }
            }
            .mtMargin().mtAppear(4)

            VStack(alignment: .leading, spacing: MT.s3) {
                MTSectionHead(title: "Gyors rögzítés").mtMargin()
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: MT.s3), count: 4), spacing: MT.s4) {
                    MTTile(object: "cutlery", title: "Étkezés") {}
                    MTTile(object: "glass", title: "Víz", badge: "5") {}
                    MTTile(object: "scale", title: "Súly") {}
                    MTTile(object: "notebook", title: "Napló") {}
                    MTTile(object: "mask", title: "Alvás") {}
                    MTTile(object: "sneakers", title: "Sport") {}
                    MTTile(object: "pills", title: "Kiegészítő") {}
                    MTTile(object: "camera", title: "Fotó") {}
                }
                .mtMargin()
            }
            .mtAppear(5)

            VStack(alignment: .leading, spacing: MT.s4) {
                HStack {
                    Text("Súly").font(MT.head).foregroundStyle(MT.ink)
                    Spacer()
                    MTSegment(options: [("het", "Hét"), ("ho", "Hónap"), ("ev", "Év")], selection: $range).frame(width: 190)
                }
                MTPriceTag(value: "82,4", unit: "kg", was: "83,1", delta: MTDelta(text: "−0,7 kg", way: .down, ink: .leaf))
                MTSpark(values: [83.4, 83.1, 83.3, 82.9, nil, 82.7, 82.6, 82.4], ink: .leaf, height: 64)
                MTColumns(columns: [("H", 0.5), ("K", 0.8), ("Sze", 0.35), ("Cs", 0.9), ("P", 0.6), ("Szo", nil), ("V", 0.7)]
                    .map { .init(id: $0.0, label: $0.0, fraction: $0.1, on: $0.0 == "V", ink: .peach) })
            }
            .padding(MT.s5).mtMilk().mtMargin().mtAppear(6)

            VStack(alignment: .leading, spacing: MT.s4) {
                MTRow(object: "coffee", title: "Kávé", line: "2 csésze · utolsó 14:10") {
                    MTStepper(text: "\(Int(portions))", label: "Adag", canDown: portions > 0,
                              onDown: { portions -= 1 }, onUp: { portions += 1 })
                }
                MTRule()
                MTRow(object: "sprout", title: "Reggeli nyújtás", line: "12 napos sorozat") {
                    MTCoin(done: done, label: "Megvolt") { done.toggle() }
                }
                MTRule()
                MTRow(symbol: "moon.stars", ink: .plum, title: "Esti lezárás", line: "21:30-tól") {}
            }
            .padding(MT.s5).mtMilk().mtMargin().mtAppear(7)

            VStack(alignment: .leading, spacing: MT.s3) {
                Text("A nap mérlege").font(MT.head).foregroundStyle(MT.ink)
                MTLedger(rows: [.init(label: "Keret", value: "2 350 kcal"),
                                .init(label: "Edzés ráadás", value: "+ 320 kcal", ink: .leaf),
                                .init(label: "Megettél", value: "− 1 490 kcal")],
                         total: .init(label: "Hátravan", value: "1 180 kcal"))
                MTPill(title: "Vacsora rögzítése") {}
                HStack(spacing: MT.s2) {
                    MTPill(title: "Recept", kind: .soft, symbol: nil) {}
                    MTPill(title: "Kamra", kind: .quiet, symbol: nil) {}
                }
            }
            .padding(MT.s5).mtMilk().mtMargin().mtAppear(8)

            MTFold(title: "Részletek", line: "Honnan jön ez a szám?") {
                Text("A regeneráció az alvásból, a nyugalmi pulzusból és a HRV-ből áll össze.")
                    .font(MT.body).foregroundStyle(MT.ink2)
            }
            .mtMargin()

            VStack(spacing: MT.s3) {
                MTSkeletonSlab(lines: 2, tall: true)
                MTEmpty(object: "basket-empty", title: "Ma még nincs étkezés", text: "Az első rögzítés után itt látod a napod.",
                        actionTitle: "Rögzítek egyet") {}
                MTProblem(kind: .offline, text: "Nincs net. A rögzítéseid megvárják.", actionTitle: "Újra") {}
                MTProblem(text: "Nem sikerült betölteni.", actionTitle: "Újra") {}
            }
            .mtMargin()
        }
    }

    private var marks: [String: MTInk] {
        let cal = Calendar.current
        var out: [String: MTInk] = [:]
        for back in [1, 2, 4] {
            if let d = cal.date(byAdding: .day, value: -back, to: Date()) { out[MentaDay.key(d, cal)] = back == 2 ? .peach : .leaf }
        }
        return out
    }
}
#endif
