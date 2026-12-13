import SwiftUI
import BoopDesign
import BoopCore

/// „Mi van a termemben” in the Kavics look: the same `GymEditor` (the store is the only truth, every switch saves at
/// once, a failed save puts it back and offers *Újra*), the nine kit kinds as inlaid switches, and the exercises the
/// gym cannot do with *mégis van*. The player's swap sheet keeps the old `GymSheet`.
struct KVEdzesGymSheet: View {
    let store: EdzesStore
    @State private var editor: GymEditor
    @Environment(\.dismiss) private var dismiss

    init(store: EdzesStore) {
        self.store = store
        _editor = State(initialValue: GymEditor(current: { store.gym }, ready: { store.gymLoaded },
                                                 load: { await store.loadGym() },
                                                 save: { await store.saveGym($0) }))
    }

    private var gone: [(id: UUID, name: String)] {
        editor.profile.missing.map { id in (id, missingName(id, in: store.catalog)) }.sorted { $0.name < $1.name }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: KV.s16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Edzés · beállítások").kvLabel(KVHue.clay.ink)
                        Text("Mi van a termemben").font(KVType.title).foregroundStyle(KV.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                    }
                    Spacer(minLength: 8)
                    KVPillButton(title: "Kész", kind: .quiet, hue: .clay) { dismiss() }
                }
                Text("Amíg nem szólsz, mindent elérhetőnek veszek. Amit kikapcsolsz, azt nem ajánlom cserénél — a teljes listából továbbra is választhatod.")
                    .font(KVType.body).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)

                if editor.failed { retryRow("Nem sikerült elmenteni") }
                if editor.loaded || editor.loading { switches }
                else if !editor.failed { retryRow("Most nem érem el a termed beállításait") }
                missing
            }
            .padding(.horizontal, KV.margin)
            .padding(.top, 26)
            .padding(.bottom, KV.s28)
        }
        .scrollIndicators(.hidden)
        .background(KV.ground.ignoresSafeArea())
        .task { await editor.start() }
    }

    private var switches: some View {
        VStack(spacing: 0) {
            ForEach(Array(EquipmentKind.allCases.enumerated()), id: \.element) { i, kind in
                if i > 0 { KVHair().padding(.horizontal, KV.s16) }
                Toggle(isOn: Binding(get: { editor.isOn(kind) },
                                     set: { on in Task { await editor.setKind(kind, on: on) } })) {
                    Text(kind.label).font(KVType.body).foregroundStyle(KV.ink).fixedSize(horizontal: false, vertical: true)
                }
                .toggleStyle(KVSwitchStyle(hue: .clay))
                .disabled(!editor.loaded || editor.loading)
                .padding(.horizontal, KV.s16)
                .frame(minHeight: 56)
            }
        }
        .kvFlat(radius: KV.rCard, tint: KV.surfaceLo)
    }

    private var missing: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Ami konkrétan hiányzik").kvLabel(KV.ink2).accessibilityAddTraits(.isHeader).padding(.top, KV.s12)
                .padding(.bottom, KV.s8)
            VStack(alignment: .leading, spacing: 0) {
                if gone.isEmpty {
                    Text("Még semmi. Ha egy gép nincs meg nálatok, a cserénél az „ehhez nincs eszközöm” gombbal jelezheted — ide kerül.")
                        .font(KVType.callout).foregroundStyle(KV.ink2).fixedSize(horizontal: false, vertical: true)
                        .padding(KV.s16)
                }
                ForEach(Array(gone.enumerated()), id: \.element.id) { i, e in
                    if i > 0 { KVHair().padding(.horizontal, KV.s16) }
                    HStack {
                        Text(e.name).font(KVType.body).foregroundStyle(KV.ink)
                        Spacer(minLength: 8)
                        Button { Task { await editor.restore(e.id) } } label: {
                            Text("mégis van").font(KVType.callout).foregroundStyle(KVHue.clay.ink)
                                .frame(minWidth: 44, minHeight: 44).contentShape(.rect)
                        }
                        .buttonStyle(.kvPress)
                        .accessibilityLabel("\(e.name): mégis van")
                    }
                    .padding(.horizontal, KV.s16)
                    .frame(minHeight: 52)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .kvFlat(radius: KV.rCard, tint: KV.surfaceLo)
        }
    }

    private func retryRow(_ text: String) -> some View {
        KVNotice(text: text, symbol: "exclamationmark.circle", actionTitle: "Újra") { Task { await editor.retry() } }
    }
}

/// A real `Toggle`, drawn as an inlaid groove with a raised thumb; sage-filled when on. VoiceOver still hears a switch.
struct KVSwitchStyle: ToggleStyle {
    var hue: KVHue = .sage
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 12) {
                configuration.label.frame(maxWidth: .infinity, alignment: .leading)
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    KVWellShape(radius: 16, tint: configuration.isOn ? hue.strong : nil)
                    KVRaisedShape(radius: 13, lift: 0.4).frame(width: 26, height: 26).padding(3)
                }
                .frame(width: 54, height: 32)
                .animation(KVMotion.pick(KVMotion.micro, reduce: reduceMotion), value: configuration.isOn)
            }
            .frame(minHeight: 44)
            .contentShape(.rect)
            .opacity(enabled ? 1 : 0.5)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: configuration.isOn)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}
