import SwiftUI
import BoopCore
import BoopDesign

// „Most ne tanulj” (mezo-r36n9.319 release 2): the switch row at the foot of the „Mit tud rólam Boop” page, its
// duration sheet with the promise, and the strip shown on the page top and in the chat header while it runs.

struct TudasPauseRow: View {
    @Environment(LearningPauseStore.self) private var pause: LearningPauseStore?
    @State private var choosing = false

    var body: some View {
        if let pause {
            VKCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        VKGlossIcon(symbol: "pause.circle", hue: VK.alvas, size: 22, art: "ikon-memory")
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Most ne tanulj").font(.headline).foregroundStyle(VK.ink)
                            Text(pause.isPaused ? "Szünetel · \(pause.label)" : "Szüneteltetheted, hogy most semmit ne jegyezzek meg.")
                                .font(.footnote).foregroundStyle(VK.ink2).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        Toggle("Most ne tanulj", isOn: Binding(get: { pause.isPaused }, set: { on in
                            if on { choosing = true } else { Task { await pause.resume() } }
                        }))
                        .labelsHidden().tint(VK.alvas).disabled(pause.busy)
                    }
                    if let e = pause.error { Text(e).font(.footnote.weight(.semibold)).foregroundStyle(VK.worse) }
                }
            }
            .sheet(isPresented: $choosing) { TudasPauseSheet() }
        }
    }
}

struct TudasPauseSheet: View {
    @Environment(LearningPauseStore.self) private var pause: LearningPauseStore?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Most ne tanulj").font(.title2.weight(.bold)).foregroundStyle(VK.ink).accessibilityAddTraits(.isHeader)
                Spacer()
                VKCloseButton(symbol: "xmark", label: "Mégse") { dismiss() }
            }
            HStack(alignment: .top, spacing: 12) {
                VKBoopFace(size: 44)
                Text(LearningPauseState.promise).font(.body).foregroundStyle(VK.ink).fixedSize(horizontal: false, vertical: true)
            }
            .padding(16).background(RoundedRectangle(cornerRadius: 20).fill(VK.track))
            Text("Meddig?").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3).accessibilityAddTraits(.isHeader)
            VStack(spacing: 10) {
                ForEach(LearningPauseDuration.allCases) { d in
                    Button {
                        Task { await pause?.start(d); if pause?.error == nil { dismiss() } }
                    } label: {
                        HStack {
                            Text(d.title.prefix(1).uppercased() + d.title.dropFirst()).font(.headline).foregroundStyle(VK.ink)
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(VK.ink3).accessibilityHidden(true)
                        }
                        .padding(.horizontal, 16).frame(minHeight: 56)
                        .background { VKCardBackground(radius: 18) }
                    }
                    .buttonStyle(.plain)
                    .disabled(pause?.busy ?? true)
                }
            }
            if let e = pause?.error { Text(e).font(.footnote.weight(.semibold)).foregroundStyle(VK.worse) }
            Spacer(minLength: 0)
        }
        .padding(20)
        .background(VK.ground.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .vkScheme()
    }
}

/// „Szünetel a tanulás · eddig: …” + one-tap „Újra tanulhatsz”. Shows nothing while learning runs.
struct TudasPauseStrip: View {
    @Environment(LearningPauseStore.self) private var pause: LearningPauseStore?

    var body: some View {
        if let pause, pause.isPaused {
            HStack(spacing: 10) {
                Image(systemName: "pause.fill").font(.caption.weight(.bold)).foregroundStyle(VK.alvas).accessibilityHidden(true)
                Text("Szünetel a tanulás · \(pause.label)").font(.footnote.weight(.semibold)).foregroundStyle(VK.ink)
                    .lineLimit(2).minimumScaleFactor(0.85)
                Spacer(minLength: 4)
                Button("Újra tanulhatsz") { Task { await pause.resume() } }
                    .font(.footnote.weight(.bold)).foregroundStyle(VK.alvas)
                    .disabled(pause.busy)
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(Capsule().fill(VK.alvas.opacity(0.18)))
            .overlay(Capsule().strokeBorder(VK.alvas.opacity(0.35)))
            .accessibilityElement(children: .contain)
        }
    }
}
