import SwiftUI
import BoopCore
import BoopDesign

/// **Technika in Porcelán** (row 17): the same parts in the same order as `TechniqueSheet`, from the same
/// `TechniqueSheetState`: the rest line (from the player), the video (our own poster until a tap, then the player),
/// its actions, the stills, the note. Deliberately without the character (`kanon.md` §6: the exercise video). The video
/// is the sheet's one tinted card; its usual actions are round icons, „Megnyitás kint" keeps its word.
extension TechniqueSheet {
    var porcelainFace: some View {
        PCSheetPage("Technika", onClose: { dismissSheet() }) {
            PAloldalOwner(text: state.target.name)
            if let onBack {
                Button(action: onBack) {
                    HStack(spacing: 8) {
                        Image(systemName: "chevron.left").font(.footnote.weight(.bold)).accessibilityHidden(true)
                        Text("Beállítások").font(.system(.subheadline, design: .rounded).weight(.semibold))
                    }
                    .foregroundStyle(PC.ink)
                    .padding(.horizontal, 14).frame(minHeight: 40)
                    .background { PCRaised(radius: 20) }
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(PCPress())
                .accessibilityLabel("Vissza a beállításokhoz")
            }
            if restEnds != nil { PTechniqueRestLine(clock: restClock) }
            pVideo
            pStills
            if let note = state.target.note, !note.isEmpty { pNote(note) }
        }
    }

    // MARK: The video

    @ViewBuilder private var pVideo: some View {
        switch state.shown {
        case .unlinked:
            pQuiet("Ehhez a gyakorlathoz nem menthető videó.")
        case .loading:
            PCWell {
                HStack(spacing: 12) {
                    ProgressView().tint(PC.ink3)
                    Text("Keresem a videót").font(PCFont.body).foregroundStyle(PC.ink)
                }
                .frame(maxWidth: .infinity, minHeight: 60)
            }
            .accessibilityElement(children: .combine)
        case .failed:
            PAloldalRetry(text: "Nem tudtam betölteni a videó adatait.") { Task { await state.retryCatalog() } }
        case .none:
            pEmpty
        case .link:
            PCTile(tint: PAloldal.hue, lead: true) {
                VStack(alignment: .leading, spacing: 14) {
                    if let link = state.playable {
                        pStage(link)
                        if link.provider == .instagram, state.playback.mountsPlayer {
                            Text("Ha nem indul el, nyisd meg kint.").font(PCFont.footnote).foregroundStyle(PC.ink2)
                        }
                    }
                    if state.editing {
                        if let url = state.outsideURL { PAloldalPill(title: "Megnyitás kint", symbol: "arrow.up.right") { openURL(url) } }
                        pEditor
                    } else {
                        pActions
                    }
                    if let problem = state.problem, !state.editing { pProblem(problem) }
                }
            }
        }
    }

    private var pEmpty: some View {
        PCTile(tint: PAloldal.hue, lead: true) {
            VStack(alignment: .leading, spacing: 14) {
                if state.removedLink != nil {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Töröltem a videót").font(PCFont.tile).foregroundStyle(PC.ink)
                        PAloldalPill(title: "Visszavonom", symbol: "arrow.uturn.backward") { Task { await state.undo() } }
                            .disabled(state.saving)
                        if let p = state.undoProblem { pProblem(p) }
                    }
                    .accessibilityElement(children: .contain)
                } else if !state.editing {
                    HStack(spacing: 12) {
                        PCSymbol("camera.fill", size: 34)
                        Text("Még nincs technikavideó").font(PCFont.display(24, .semibold, relativeTo: .title2))
                            .foregroundStyle(PC.ink).lineLimit(2).minimumScaleFactor(0.6)
                    }
                    .accessibilityElement(children: .combine)
                }
                if state.editing {
                    pEditor
                } else if state.canEdit {
                    PCPrimaryButton("Videó hozzáadása", symbol: "plus") { animate { state.startEditing() } }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Our own poster until a tap; then the player, or why it cannot play.
    @ViewBuilder private func pStage(_ link: TechniqueVideoLink) -> some View {
        switch state.playback.state {
        case .poster:
            pPoster(link)
        case .problem(let p):
            switch p {
            case .removed: pMessage("Ez a videó már nem elérhető, vagy privát.", retry: false)
            case .onlyOnYouTube: pMessage("Ezt a videót csak a YouTube-on lehet megnézni.", retry: false)
            case .cannotPlay: pMessage("Nem sikerült lejátszani.", retry: true)
            case .offline: pMessage("A videóhoz internet kell.", retry: true)
            case .login: pMessage("Az Instagram bejelentkezést kér. Itt nem lehet belépni, nyisd meg kint.", retry: false)
            }
        case .loading, .playing:
            let ready = state.playback.state == .playing
            let attempt = state.playback.attempt
            VStack(alignment: .leading, spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.black)
                    player.make(link) { event in
                        if case .outside(let url) = event, attempt == state.playback.attempt { openURL(url) }
                        state.handle(event, attempt: attempt)
                    }
                    .id(attempt)
                    .clipShape(RoundedRectangle(cornerRadius: link.provider == .youtube ? 0 : 20, style: .continuous))
                    if !ready { ProgressView().tint(.white)   // keep-white: on the black video stage
                        .accessibilityLabel("Tölt a videó") }
                }
                .frame(height: stageHeight(link))
                // YouTube's player keeps its own corners.
                if case .loading(true) = state.playback.state {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Lassan töltődik").font(PCFont.body).foregroundStyle(PC.ink)
                        HStack(spacing: 8) {
                            PAloldalPill(title: "Újra") { state.play() }
                            if let url = state.outsideURL { PAloldalPill(title: "Megnyitás kint", symbol: "arrow.up.right") { openURL(url) } }
                        }
                    }
                }
            }
            .task(id: attempt) {
                try? await Task.sleep(for: .seconds(TechniqueSheetTiming.slowAfter))
                if !Task.isCancelled { state.slowTimer(attempt: attempt) }
            }
        }
    }

    private func pPoster(_ link: TechniqueVideoLink) -> some View {
        Button { state.play() } label: {
            VStack(spacing: 14) {
                Image(systemName: "play.fill").font(.system(size: 26, weight: .semibold)).foregroundStyle(PC.onAction)
                    .offset(x: 2)
                    .frame(width: 68, height: 68)
                    .background {
                        Circle().fill(LinearGradient(colors: [PC.actionGlow, PC.action], startPoint: .top, endPoint: .bottom))
                            .shadow(color: PC.action.opacity(0.32), radius: 10, x: 0, y: 6)
                    }
                VStack(spacing: 2) {
                    Text("\(link.provider.displayName)-videó").font(PCFont.tile).foregroundStyle(PC.ink)
                    if link.provider == .youtube {
                        Text("Némítva indul").font(PCFont.footnote).foregroundStyle(PC.ink2)
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 200)
            .background { PCRaised(radius: 20) }
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(PCPress())
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(link.provider == .youtube ? "YouTube-videó lejátszása, némítva indul" : "Instagram-videó lejátszása")
    }

    private func pMessage(_ text: String, retry: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            PCSymbol("camera.fill", size: 26)
            Text(text).font(PCFont.bodyStrong).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
            if retry { PAloldalPill(title: "Újra") { state.play() } }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .leading)
        .background { PCPressed(radius: 20) }
    }

    /// „Megnyitás kint" keeps its word; replacing and removing the video are round icons beside it.
    private var pActions: some View {
        // Side by side while the words fit; at the largest sizes the round icons go under the pill.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { pOutside; Spacer(minLength: 0); pEditButtons }
            VStack(alignment: .leading, spacing: 10) { pOutside; HStack(spacing: 10) { pEditButtons } }
        }
    }

    @ViewBuilder private var pOutside: some View {
        if let url = state.outsideURL { PAloldalPill(title: "Megnyitás kint", symbol: "arrow.up.right") { openURL(url) } }
    }

    @ViewBuilder private var pEditButtons: some View {
        if state.canEdit {
            PCRoundButton("pencil", label: "A videó cseréje", size: 40) { animate { state.stop(); state.startEditing() } }
                .disabled(state.saving).opacity(state.saving ? 0.45 : 1)
            PCRoundButton("trash", label: "A videó törlése", size: 40) { Task { await state.remove() } }
                .disabled(state.saving).opacity(state.saving ? 0.45 : 1)
        }
    }

    // MARK: Add / replace

    private var pEditor: some View {
        @Bindable var state = state
        return VStack(alignment: .leading, spacing: 12) {
            Text(state.savedLink == nil ? "Új videó" : "Másik videó").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
            TextField("", text: $state.draft, prompt: Text("YouTube- vagy Instagram-link").foregroundStyle(PC.ink3), axis: .vertical)
                .lineLimit(1...3)
                .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                .font(PCFont.body).foregroundStyle(PC.ink)
                .padding(14)
                .background { PCPressed(radius: 18) }
                .accessibilityLabel("A videó linkje")
                .onChange(of: state.draft) { state.draftChanged() }
            PasteButton(payloadType: String.self) { values in
                Task { @MainActor in PCHaptics.play(.tap) }
                if let text = values.first { Task { @MainActor in state.paste(text) } }
            }
            .buttonBorderShape(.capsule).tint(PC.action)
            if let problem = state.problem { pProblem(problem) }
            (dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))) {
                PCSecondaryButton("Mégse") { animate { state.cancelEditing() } }
                    .disabled(state.saving).opacity(state.saving ? 0.45 : 1)
                PCPrimaryButton(state.saving ? "Mentem" : "Mentés", symbol: "checkmark") { Task { await state.save() } }
                    .disabled(state.saving || state.draft.isEmpty)
                    .opacity(state.saving || state.draft.isEmpty ? 0.5 : 1)
            }
        }
        .disabled(state.saving)
    }

    // MARK: Stills and note

    @ViewBuilder private var pStills: some View {
        let s = state.stills
        if s.start != nil || s.end != nil {
            HStack(spacing: 10) {
                pStill("Kiinduló", BoopConfig.mediaURL(s.start))
                pStill("Végpont", BoopConfig.mediaURL(s.end))
            }
        } else {
            pQuiet("Ehhez a gyakorlathoz nincs bemutató kép.")
        }
    }

    private func pStill(_ label: String, _ url: URL?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            NKRemoteBanner(url, hue: hue, height: 128)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .allowsHitTesting(false)
            Text(label).font(PCFont.label).foregroundStyle(PC.ink2)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bemutató kép: \(label)")
        .frameProbe("tech.\(label)")
    }

    private func pNote(_ note: String) -> some View {
        PCWell {
            HStack(alignment: .top, spacing: 12) {
                PCSymbol("book.fill", size: 22)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Jegyzet").font(PCFont.label).foregroundStyle(PC.ink3)
                    Text(note).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Jegyzet: \(note)")
    }

    private func pProblem(_ text: String) -> some View {
        Text(text).font(PCFont.bodyStrong).foregroundStyle(PC.worseText).fixedSize(horizontal: false, vertical: true)
    }

    private func pQuiet(_ text: String) -> some View {
        PCWell {
            Text(text).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// „Pihenő 1:24" or „Lejárt a pihenő" in a rose well; it reads the sheet's own clock, so only it redraws each second.
struct PTechniqueRestLine: View {
    let clock: TechniqueRestClock
    var body: some View {
        switch clock.display {
        case .hidden: EmptyView()
        case .running(let left): line(left)
        case .over: line(0)
        }
    }

    private func line(_ left: Int) -> some View {
        HStack(spacing: 10) {
            PCSymbol("timer", size: 22)
            if left > 0 {
                Text("Pihenő").font(PCFont.bodyStrong).foregroundStyle(PC.ink)
                Spacer(minLength: 8)
                Text("\(left / 60):" + String(format: "%02d", left % 60))
                    .font(PCFont.number(22, .semibold, relativeTo: .title3)).foregroundStyle(PAloldal.hue.text)
            } else {
                Text("Lejárt a pihenő").font(PCFont.bodyStrong).foregroundStyle(PAloldal.hue.text)
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 16).frame(maxWidth: .infinity, minHeight: 52)
        .background { PCPressed(radius: 26) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(left > 0 ? "Pihenő, \(left / 60) perc \(left % 60) másodperc van hátra" : "Lejárt a pihenő")
    }
}
