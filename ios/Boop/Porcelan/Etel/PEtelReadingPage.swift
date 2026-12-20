import SwiftUI
import BoopCore
import BoopDesign

// The Étel page's three readings (Napi pontszám, Minőség, Vércukorhatás) on the Ma score pages' frame
// (`PScoreDetailPage`, `mezo-r36n9.421.12`; row 12, `mezo-r36n9.421.17`): one row of back · ATLAS · „i", the dial on
// its plinth with the scene beside it, the reading's word in a pill and one sentence; how the number is worked out
// moves into the „i" sheet, as on Ma. Pushed under the Étel page, so the page draws its own way back.

/// What a reading's head shows: the dial's value and its words.
struct PEtelReading {
    let title: String
    let scene: String
    let value: Double?
    var valueText: String? = nil
    var unit: String? = nil
    let hue: PCHue
    let word: String
    let sentence: String
    /// The „i" sheet: how the number is worked out, the app's own words.
    let how: String
    /// The glyph beside the sheet's title.
    let symbol: String
}

struct PEtelReadingPage<Content: View>: View {
    let reading: PEtelReading
    let onClose: () -> Void
    @ViewBuilder var content: Content

    @Environment(PCChromeState.self) private var chrome: PCChromeState?
    @State private var info = false
    var body: some View {
        PCPage(tab: .etel) {
            HStack(spacing: 8) {
                PCRoundButton("chevron.left", label: "Vissza", size: 40, action: onClose)
                Spacer(minLength: 8)
                PCWordmark(compact: true)
                Spacer(minLength: 8)
                PCRoundButton("info", label: "Hogyan számolunk?", size: 40) { info = true }
            }
            .frame(height: 48)
        } content: {
            hero
            content
        }
        .sheet(isPresented: $info) {
            PEtelInfoSheet(title: reading.title, symbol: reading.symbol, hue: reading.hue, text: reading.how).pcSheetStyle()
        }
        // it opens and closes with the whole bar, whatever the page under it was scrolled to
        .onAppear { chrome?.folded = false }
        .onDisappear { chrome?.folded = false }
        #if DEBUG
        // stills: `-pEtelInfo YES` opens the explainer with the page, once per launch
        .task {
            if UserDefaults.standard.bool(forKey: "pEtelInfo"), !PEtelInfoStill.shown {
                PEtelInfoStill.shown = true
                try? await Task.sleep(for: .seconds(0.8))
                info = true
            }
        }
        #endif
    }

    private var hero: some View {
        VStack(spacing: 12) {
            Text(reading.title).font(PCFont.group).foregroundStyle(PC.ink).accessibilityAddTraits(.isHeader)
            PCBeside(reading.scene, height: 196, maxWidth: 150) {
                ZStack(alignment: .bottom) {
                    Ellipse().fill(PC.shade(0.10)).frame(width: 210, height: 26).blur(radius: 8).offset(y: 14)
                        .accessibilityHidden(true)
                    PCDial(value: reading.value, hue: reading.hue, size: 200, valueText: reading.valueText, unit: reading.unit,
                           accessibilityName: reading.title)
                }
            }
            .accessibilityElement(children: .contain)
            PCStatusPill(reading.word, hue: reading.hue)
                .accessibilityLabel(reading.word)
            Text(reading.sentence).font(PCFont.body).foregroundStyle(PC.ink2).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }
}

#if DEBUG
/// `-pEtelInfo YES` opens the explainer once per launch (a generic page cannot hold the flag itself).
@MainActor enum PEtelInfoStill { static var shown = false }
#endif

/// What a reading means (its page's „i" button): the glyph in its hue, its name, the explanation as flat text and a
/// close button, on the approved sheet ground — the same sheet as the Ma scores' (`PScoreInfoSheet`), with the
/// Étel page's ground. No scene: the page behind it already has one.
struct PEtelInfoSheet: View {
    let title: String
    let symbol: String
    let hue: PCHue
    let text: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 12) {
                    PCGlyphSeat(symbol, hue: hue, size: 44)
                    Text(title).font(PCFont.display(25, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                        .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    PCRoundButton("xmark", label: "Bezárom", size: 40) { dismiss() }
                }
                ForEach(Array(PScoreInfoSheet.paragraphs(text).enumerated()), id: \.offset) { _, t in
                    Text(t).font(.body).foregroundStyle(PC.ink).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, PC.margin).padding(.top, 26).padding(.bottom, 28)
        }
        .scrollIndicators(.hidden)
        .background { PCGround().ignoresSafeArea() }
        .environment(\.pcSkin, .etel)
    }
}
