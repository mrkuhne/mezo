import SwiftUI
import BoopDesign

/// **Design preview only** of the places the Intelligence programme will fill on Ma (`docs/design_2.0/prototypes/
/// atlas-rose/02-intelligencia-helyek.md`): the hero's one call to action with its „Miért látom ezt?", and a
/// discovery card after Atlas's message. DEBUG builds with `-atlasIntel YES` only; the texts are invented samples,
/// nothing is read from or sent to the server, and a release build never shows them.
enum AtlasIntelPreview {
    static var on: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "atlasIntel")
        #else
        false
        #endif
    }
}

/// The hero's single primary action (Adaptive Dashboard „primary CTA") and its reasons, opening in place.
struct MaIntelAction: View {
    @State private var why = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Rectangle().fill(RZ.hairline).frame(height: 1)
            RZPillButton("Kezdjük a mai edzést", symbol: "figure.strengthtraining.traditional", style: .primary) {}
            Button { withAnimation(RZMotion.component) { why.toggle() } } label: {
                HStack(spacing: 6) {
                    Image(systemName: "sparkle").font(.caption.weight(.bold)).foregroundStyle(RZ.copperText)
                    Text("Miért látom ezt?").font(.footnote.weight(.semibold)).foregroundStyle(RZ.copperText)
                    Image(systemName: "chevron.down").font(.caption2.weight(.bold)).foregroundStyle(RZ.copperText)
                        .rotationEffect(.degrees(why ? 180 : 0))
                }
                .frame(minHeight: 44).contentShape(.rect)
            }
            .buttonStyle(RZPress())
            .accessibilityValue(why ? "nyitva" : "csukva")
            if why {
                VStack(alignment: .leading, spacing: 6) {
                    reason("A regenerációd a szokott sávodban van.")
                    reason("A terved szerint ma felsőtest-nap jön, és délután szabad az időd.")
                    Text("Ez a javaslat a te adataidból készült. A személyre szabást a beállításokban kikapcsolhatod.")
                        .font(.caption).foregroundStyle(RZ.ink3).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .rzWell()
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private func reason(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Circle().fill(RZ.copper).frame(width: 5, height: 5).accessibilityHidden(true)
            Text(text).font(.subheadline).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A discovery (Discoveries „pattern card"): the statement, how strong it is and on how many days, the honest
/// „együttjárás, nem ok" line, four verdicts and one step towards an experiment.
struct MaDiscoveryCard: View {
    @State private var verdict: String?
    private let verdicts = ["Igaz", "Nem igaz", "Nem tudom", "Ne mutasd"]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                RZMedal("point.3.connected.trianglepath.dotted", size: 36, style: .teal)
                Text("ATLAS ÉSZREVETTE").rzLabel(RZ.copperText)
                Spacer(minLength: 0)
                RZTag("felfedező", color: RZ.watch)
            }
            Text("A 22:30 előtti lefekvés utáni reggeleken jobb az energiád.")
                .font(RZType.title).foregroundStyle(RZ.ink).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                RZTag("közepes")
                RZTag("18 napon alapul")
            }
            Text("Ez együttjárás, nem ok: más is állhat mögötte, például a hétvégék.")
                .font(.footnote).foregroundStyle(RZ.ink2).fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { chips }
                VStack(alignment: .leading, spacing: 6) { chips }
            }
            RZPillButton("Kísérlet legyen belőle", symbol: "flask", style: .secondary) {}
        }
        .rzPane()
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var chips: some View {
        ForEach(verdicts, id: \.self) { v in
            RZChip(v, on: verdict == v) { withAnimation(RZMotion.micro) { verdict = verdict == v ? nil : v } }
        }
    }
}
