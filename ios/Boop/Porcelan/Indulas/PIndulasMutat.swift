import SwiftUI
import BoopDesign

// The four „Mit tud Atlas" pages, one at the end of each chapter (owner 2026-12-19: „miket tud majd ami ilyen nagyon
// fascinating az appban … visually stunning … full screen"). Each is a full-screen picture of the person's own world
// (`PCShowPage`) with one live element on its melting edge. Every sentence states what the app really does today:
// the research number is cited; the chat lines are an invented example, marked as one for VoiceOver.

/// 7 · After „Rólad": the cited research finding about sleep and eating.
struct PIMiertPage: View {
    @Bindable var m: IndulasModel
    var body: some View {
        PCShowPage(picture: "pc-ind-hajnal",
                   title: "Kevés alvás után többet eszünk.",
                   text: "Egy rövid éjszaka után az emberek átlagosan 385 kalóriával többet ettek másnap. Ezért nézem egyben az alvásod, az evésed és a mozgásod.",
                   source: "11 laboratóriumi vizsgálat, 172 résztvevő. Al Khatib és társai, 2017.",
                   mark: m.mark, onBack: m.backAction) {
            PIBigNumber(value: "+385", unit: "kcal", label: "egy rövid éjszaka után")
        } foot: {
            PCStepFoot("Tovább") { m.next() }
        }
    }
}

/// 13 · After „A célod": the day is put together from sleep, food and training.
struct PIOsszerakPage: View {
    @Bindable var m: IndulasModel
    var body: some View {
        PCShowPage(picture: "pc-ind-osszerak",
                   title: "Egyben látja a napod.",
                   text: "Az alvásodból, az étkezéseidből és az edzéseidből rakja össze, mi a legjobb ma neked, és ha kell, könnyít.",
                   mark: m.mark, onBack: m.backAction) {
            PIExample {
                PCAtlasNote(text: "Rövid volt az éjszakád, ezért ma könnyebbre vettem az edzésed, és korábbi lefekvést javaslok.")
            }
        } foot: {
            PCStepFoot("Tovább") { m.next() }
        }
    }
}

/// 19 · After „Az adataid": Atlas remembers and recalls.
struct PIEmlekPage: View {
    @Bindable var m: IndulasModel
    var body: some View {
        PCShowPage(picture: "pc-ind-emlek",
                   title: "Emlékszik rád.",
                   text: "Kérdezz bármit, és felidézi, amit korábban mondtál, ettél vagy edzettél, és arra épít.",
                   mark: m.mark, onBack: m.backAction) {
            PIExample {
                PIAsk("Mit ettem a legjobb edzésem előtt?")
                PCAtlasNote(text: "Zabkását banánnal, két órával előtte. Előző éjjel nyolc órát aludtál.")
            }
        } foot: {
            PCStepFoot("Tovább") { m.next() }
        }
    }
}

/// 22 · After Atlas's introduction: plans and routines are built by talking.
struct PIBeszelPage: View {
    @Bindable var m: IndulasModel
    var body: some View {
        PCShowPage(picture: "pc-ind-beszel",
                   title: "Beszélgetésből épít.",
                   text: "Edzéstervet, rutint rakhatsz össze vele pár mondatban, és bármit megkérdezhetsz tőle a napjaidról.",
                   mark: m.mark, onBack: m.backAction) {
            PIExample {
                PIAsk("Rakj össze egy heti háromnapos edzést.")
                PCAtlasNote(text: "Kész a vázlat: hétfő, szerda, péntek. Átnézzük együtt?")
            }
        } foot: {
            PCStepFoot("Tovább") { m.next() }
        }
    }
}

/// An invented example of a talk: read out as one, so nobody takes it for their own data.
struct PIExample<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text("Példa egy beszélgetésre"))
    }
}

/// The person's own line in an example talk: a raised white bubble on the right (Atlas answers with the Atlas mark).
struct PIAsk: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text)
            .font(.system(.callout, weight: .medium)).foregroundStyle(PC.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16).padding(.vertical, 12)
            .background { PCRaised(radius: 20) }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.leading, 48)
    }
}

/// One big number on a raised tile, with what it means beside it.
struct PIBigNumber: View {
    let value: String
    let unit: String
    let label: String
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(value).font(PCFont.display(44, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.action)
            Text(unit).font(.system(.title3, weight: .semibold)).foregroundStyle(PC.action)
            Text(label).font(.system(.callout)).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 18).padding(.vertical, 12)
        .background { PCRaised(radius: PC.tileRadius) }
        .accessibilityElement(children: .combine)
    }
}
