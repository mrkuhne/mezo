import SwiftUI
import BoopCore
import BoopDesign

/// The Technika sheet (spec 2026-11-30 §5.3–§5.7, look §7.1): the technique video — our own card until a tap, then the
/// player — its actions, the stills and the note. One sheet for the player and for the block's exercise settings.
struct TechniqueSheet: View {
    let hue: Hue
    /// Live rest end, read every second; nil in the block (no rest line).
    let restEnds: (@MainActor () -> Date?)?
    let onBack: (() -> Void)?
    /// DEBUG review only: puts the sheet into a state before it is seen.
    let preset: (@MainActor (TechniqueSheetState) async -> Void)?
    @State private var state: TechniqueSheetState
    /// The rest clock lives in its own object: only the rest line redraws each second, not the whole sheet.
    @State private var restClock = TechniqueRestClock()

    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.techniquePlayer) private var player
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(target: TechniqueTarget, videos: TechniqueVideoModel, hue: Hue,
         restEnds: (@MainActor () -> Date?)?, onBack: (() -> Void)?,
         preset: (@MainActor (TechniqueSheetState) async -> Void)? = nil) {
        self.hue = hue; self.restEnds = restEnds; self.onBack = onBack; self.preset = preset
        _state = State(initialValue: TechniqueSheetState(target: target, videos: videos))
    }

    var body: some View {
        NKSheetFrame(hue: hue, eyebrow: state.target.name, title: "Technika") {
            VStack(alignment: .leading, spacing: 30) {
                if let onBack { backButton(onBack) }
                if restEnds != nil { TechniqueRestLineBox(clock: restClock, hue: hue) }
                videoPart
                stillsPart
                if let note = state.target.note, !note.isEmpty { notePart(note) }
            }
        }
        .task {
            if state.target.catalogId != nil { await state.videos.loadCatalog() }
            if let preset { await preset(state) }
        }
        .task(id: restEnds == nil) {
            // The rest end is read live every second, so a skip or +15 s on the Lock Screen shows at once.
            guard let restEnds else { return }
            while !Task.isCancelled {
                restClock.tick(ends: restEnds(), now: Date())
                try? await Task.sleep(for: .seconds(1))
            }
        }
        .onDisappear { state.stop() }
    }

    private func animate(_ change: () -> Void) { withAnimation(reduceMotion ? nil : .snappy(duration: 0.25), change) }

    private func backButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "chevron.left").font(.system(size: 13, weight: .semibold)).accessibilityHidden(true)
                Text("Beállítások").nkFont(15, .medium)
            }
            .foregroundStyle(.white.opacity(0.85)).frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: The video and its actions

    @ViewBuilder private var videoPart: some View {
        switch state.shown {
        case .unlinked:
            quiet("Ehhez a gyakorlathoz nem menthető videó.")
        case .loading:
            HStack(spacing: 12) {
                ProgressView().tint(.white)
                Text("Keresem a videót").nkFont(15).foregroundStyle(.white.opacity(0.8))
            }
            .frame(maxWidth: .infinity, minHeight: 90).nkInnerCard()
            .accessibilityElement(children: .combine)
        case .failed:
            VStack(alignment: .leading, spacing: 12) {
                Text("Nem tudtam betölteni a videó adatait").nkFont(16, .medium).foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                pill("Újra") { Task { await state.retryCatalog() } }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16).nkInnerCard()
        case .none:
            empty
        case .link:
            VStack(alignment: .leading, spacing: 14) {
                if let link = state.playable {
                    stage(link)
                    if link.provider == .instagram, state.playback.mountsPlayer {
                        Text("Ha nem indul el, nyisd meg kint.").nkFont(13).foregroundStyle(.white.opacity(0.75))
                    }
                }
                if state.editing {
                    if let url = state.outsideURL { pill("Megnyitás kint", arrow: true) { openURL(url) } }
                    editor
                } else {
                    actions
                }
                if let problem = state.problem, !state.editing { problemText(problem) }
            }
            .workoutCard(.hero, h: 10, v: 14, hue: hue)
        }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 14) {
            if state.removedLink != nil {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Töröltem a videót").nkFont(17, .medium).foregroundStyle(.white)
                    pill("Visszavonom") { Task { await state.undo() } }
                        .disabled(state.saving)
                    if let p = state.undoProblem { problemText(p) }
                }
                .accessibilityElement(children: .contain)
            } else if !state.editing {
                VStack(alignment: .leading, spacing: 10) {
                    TechniqueVideoGlyph(color: hue.glow, size: 40)
                    // „technikavideó" is one long word: on its own line it shrinks rather than break in the middle.
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Még nincs").nkFont(22, design: .serif).foregroundStyle(.white)
                        Text("technikavideó").nkFont(22, design: .serif).foregroundStyle(.white)
                            .lineLimit(1).minimumScaleFactor(0.5)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            if state.editing { editor } else if state.canEdit {
                primary("Videó hozzáadása") { animate { state.startEditing() } }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .workoutCard(.hero, h: 10, v: 14, hue: hue)
    }

    /// Our own card until a tap; then the player, or why it can't play.
    @ViewBuilder private func stage(_ link: TechniqueVideoLink) -> some View {
        switch state.playback.state {
        case .poster:
            poster(link)
        case .problem(let p):
            switch p {
            case .removed: message("Ez a videó már nem elérhető, vagy privát.", retry: false)
            case .onlyOnYouTube: message("Ezt a videót csak a YouTube-on lehet megnézni.", retry: false)
            case .cannotPlay: message("Nem sikerült lejátszani.", retry: true)
            case .offline: message("A videóhoz internet kell.", retry: true)
            case .login: message("Az Instagram bejelentkezést kér. Itt nem lehet belépni, nyisd meg kint.", retry: false)
            }
        case .loading, .playing:
            let ready = state.playback.state == .playing
            let attempt = state.playback.attempt
            VStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.black)
                    player.make(link) { event in
                        // A link tapped inside the embed leaves the player: it opens outside (spec §5.4).
                        if case .outside(let url) = event, attempt == state.playback.attempt { openURL(url) }
                        state.handle(event, attempt: attempt)
                    }
                        .id(attempt)
                        .clipShape(RoundedRectangle(cornerRadius: link.provider == .youtube ? 0 : 20, style: .continuous))
                    // Until the player is ready there is nothing of it to cover; afterwards nothing is ever over it.
                    if !ready { ProgressView().tint(.white).accessibilityLabel("Tölt a videó") }
                }
                .frame(height: stageHeight(link))
                if case .loading(true) = state.playback.state {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Lassan töltődik").nkFont(14).foregroundStyle(.white.opacity(0.8))
                        HStack(spacing: 8) {
                            pill("Újra") { state.play() }
                            if let url = state.outsideURL { pill("Megnyitás kint", arrow: true) { openURL(url) } }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .task(id: attempt) {
                try? await Task.sleep(for: .seconds(TechniqueSheetTiming.slowAfter))
                if !Task.isCancelled { state.slowTimer(attempt: attempt) }
            }
        }
    }

    private func stageHeight(_ link: TechniqueVideoLink) -> CGFloat {
        if link.provider == .instagram { return state.instaHeight }
        return link.kind == .shorts ? 520 : 210
    }

    private func poster(_ link: TechniqueVideoLink) -> some View {
        Button { state.play() } label: {
            ZStack(alignment: .bottomLeading) {
                PaintedLandscape(hue: hue).opacity(0.55)
                LinearGradient(colors: [NK.ground.opacity(0.15), NK.ground.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 10) {
                    Spacer(minLength: 0)
                    TechniquePlayTriangle().fill(NK.ground).frame(width: 20, height: 22).padding(.leading, 3)
                        .frame(width: 64, height: 64).background(Circle().fill(.white))
                        .frame(maxWidth: .infinity)
                    Spacer(minLength: 0)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(link.provider.displayName)-videó").nkFont(20, design: .serif).foregroundStyle(.white)
                        if link.provider == .youtube {
                            Text("Némítva indul").nkFont(12).foregroundStyle(.white.opacity(0.7))
                        }
                    }
                }
                .padding(16)
            }
            .frame(maxWidth: .infinity, minHeight: 210)
            .fixedSize(horizontal: false, vertical: true)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(link.provider == .youtube ? "YouTube-videó lejátszása, némítva indul" : "Instagram-videó lejátszása")
    }

    private func message(_ text: String, retry: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            TechniqueVideoGlyph(color: .white.opacity(0.6), size: 30)
            Text(text).nkFont(17, .medium).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
            if retry { pill("Újra") { state.play() } }
        }
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .leading)
        .padding(16).nkInnerCard()
    }

    /// Quiet capsules in a row; a column at the accessibility text sizes, where the words no longer fit.
    @ViewBuilder private var actions: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) { actionButtons }
        } else {
            HStack(spacing: 8) { actionButtons }
        }
    }

    @ViewBuilder private var actionButtons: some View {
        if let url = state.outsideURL { pill("Megnyitás kint", arrow: true) { openURL(url) } }
        if state.canEdit {
            pill("Csere") { animate { state.stop(); state.startEditing() } }.disabled(state.saving)
            pill("Törlés") { Task { await state.remove() } }.disabled(state.saving)
        }
    }

    // MARK: Add / replace

    private var editor: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(state.savedLink == nil ? "Új videó" : "Másik videó").nkFont(17, .medium).foregroundStyle(.white)
            TextField("", text: $state.draft, prompt: Text("YouTube- vagy Instagram-link").foregroundStyle(.white.opacity(0.45)), axis: .vertical)
                .lineLimit(1...3)
                .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                .nkFont(15).foregroundStyle(.white)
                .padding(14).nkInnerCard()
                .accessibilityLabel("A videó linkje")
                .onChange(of: state.draft) { state.draftChanged() }
            PasteButton(payloadType: String.self) { values in
                if let text = values.first { Task { @MainActor in state.paste(text) } }
            }
            .buttonBorderShape(.capsule).tint(.white.opacity(0.16))
            if let problem = state.problem { problemText(problem) }
            NKCardActions(primary: NKCardAction(state.saving ? "Mentem" : "Mentés",
                                                enabled: !state.saving && !state.draft.isEmpty) { Task { await state.save() } },
                          quiet: [NKCardAction("Mégse", enabled: !state.saving) { animate { state.cancelEditing() } }])
        }
        .disabled(state.saving)
    }

    // MARK: Stills and note

    @ViewBuilder private var stillsPart: some View {
        let s = state.stills
        if s.start != nil || s.end != nil {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    still("Kiinduló", BoopConfig.mediaURL(s.start))
                    still("Végpont", BoopConfig.mediaURL(s.end))
                }
                Text("A képek a gyakorlattárból jönnek.").nkFont(12).foregroundStyle(.white.opacity(0.5))
            }
        } else {
            NKNoFreshData("Ehhez a gyakorlathoz nincs bemutató kép")
        }
    }

    private func notePart(_ note: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("JEGYZET").nkFont(10, .medium, design: .monospaced).tracking(1.2).foregroundStyle(.white.opacity(0.5))
            Text(note).nkFont(15).foregroundStyle(.white.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14).nkInnerCard()
    }

    private func still(_ label: String, _ url: URL?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            // A filled photo is drawn past its frame; clipping alone still lets it catch taps meant for the buttons
            // above it, so the still takes none.
            NKRemoteBanner(url, hue: hue, height: 128)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .allowsHitTesting(false)
            Text(label.uppercased()).nkFont(9, .medium, design: .monospaced).tracking(1.1)
                .foregroundStyle(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bemutató kép: \(label)")
        .frameProbe("tech.\(label)")
    }

    // MARK: Small parts

    private func problemText(_ text: String) -> some View {
        Text(text).nkFont(14, .medium).foregroundStyle(NK.under).fixedSize(horizontal: false, vertical: true)
    }

    private func quiet(_ text: String) -> some View {
        Text(text).nkFont(16, .medium).foregroundStyle(.white.opacity(0.85))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16).nkInnerCard()
    }

    private func primary(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).nkFont(16, .semibold).foregroundStyle(NK.ground)
                .multilineTextAlignment(.center).padding(.horizontal, 16).padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Capsule().fill(.white))
        }
        .buttonStyle(.plain)
    }

    private func pill(_ title: String, arrow: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title).nkFont(14, .medium).lineLimit(1).fixedSize()
                if arrow {
                    Image(systemName: "arrow.up.right").font(.system(size: 11, weight: .semibold)).accessibilityHidden(true)
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 14).frame(minHeight: 44)
            .background(Capsule().fill(.white.opacity(0.10)).overlay(Capsule().stroke(.white.opacity(0.16))))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

enum TechniqueSheetTiming {
    /// „Lassan töltődik" after this long; the DEBUG review shortens it.
    nonisolated(unsafe) static var slowAfter: Double = 10
}
