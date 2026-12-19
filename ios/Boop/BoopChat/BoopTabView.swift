import SwiftUI
import BoopCore
import BoopDesign

/// How one server chip reads in the "Boop látja · most" strip: a glyph, a headline and a quiet second line. Every word
/// of the server's chip shows — the label always leads; a short value joins it in the headline ("Alvás 6ó 10p"), a
/// phrase goes to the second line before the sub ("Naptár" / "még 2 esemény · következő 14:00").
struct ChipFace: Equatable {
    let glyph: String, title: String, sub: String

    /// The new look's SF Symbol for the glyph (S6).
    var symbol: String {
        switch glyph {
        case "moon-cream": "moon.fill"
        case "ball-sun": "sportscourt.fill"
        case "dumbbell-ink": "dumbbell.fill"
        case "pen-sun": "checkmark.bubble.fill"
        case "bowl-cream": "fork.knife"
        case "star-sun": "star.fill"
        case "clock-ink": "calendar"
        default: "sparkles"
        }
    }

    /// The chip's own hue (§12.2 tint + the drawn icon's colour): the score or area it is about.
    var hue: Color {
        switch glyph {
        case "moon-cream": VK.alvas2
        case "ball-sun", "dumbbell-ink": VK.terheles
        case "bowl-cream": VKHue.kaja.strong
        case "pen-sun": VK.regen
        case "star-sun": VK.terheles2
        default: VK.ink2
        }
    }

    init(glyph: String, title: String, sub: String) { self.glyph = glyph; self.title = title; self.sub = sub }

    init(_ chip: DayChip) {
        glyph = switch chip.key {
        case "sleep": "moon-cream"
        case "session": chip.label.hasPrefix("Röpi") ? "ball-sun" : "dumbbell-ink"
        case "checkins": "pen-sun"
        case "fuel": "bowl-cream"
        case "goal": "star-sun"
        case "calendar": "clock-ink"
        default: "spark-cream"
        }
        switch chip.key {
        case "checkins", "goal", "calendar":
            title = chip.label; sub = [chip.value, chip.sub].compactMap { $0 }.joined(separator: " · ")
        default:
            title = "\(chip.label) \(chip.value)"; sub = chip.sub ?? ""
        }
    }
}

/// Boop's chat (mezo-r36n9.18, "Az egy AI" slice 1, spike round 3): the day's own conversation by default, separate
/// threads from the list, Napszem beside the conversation's name, answers streaming in word by word with what Boop
/// looked up, remembered and knows about him, his reaction, suggested next questions above the composer, the answer
/// mode, and what the question taught Boop. Without the net a question waits on the phone and goes when it is back.
struct BoopTabView: View {
    /// The way back to the ring (`mezo-r36n9.196`): the chat is a room the ring's centre orb opens. nil = no back button.
    var onBack: (@MainActor @Sendable () -> Void)? = nil
    /// Opens the screen a card points to (mezo-r36n9.407), by its wire name.
    var onScreen: (String) -> Void = { _ in }
    @Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openCapture) private var openCapture
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var input = ""
    @State private var recording = false
    @State private var transcribing = false
    @State private var toast: String?
    @Environment(RutinHub.self) private var rutin: RutinHub?
    @Environment(EvadStore.self) private var evad: EvadStore?
    /// mezo-r36n9.458: „Mélyebben” refusals open the unlock sheet; the 80 % line reads the month's deep answers.
    @Environment(CreditStore.self) private var credit: CreditStore?
    @AppStorage("keretem.warned") private var warnedCycle = ""
    @State private var deepNoteShown: String?
    @State private var rutinLaunch: RutinLaunch?
    /// Boop's Rutin waiting for „Lecseréled a félbehagyott Rutinodat?"
    @State private var rutinWaiting: RutinDraft?
    /// mezo-r36n9.315: the message a search hit opened, lit up for a moment.
    @State private var highlighted: String?
    @State private var drawer = false
    @State private var modeOpen = false
    @State private var settings = false
    // mezo-r36n9.335: the suggestions step aside while he scrolls back
    @State private var followUpScroll = FollowUpVisibility()
    @State private var dragging = false
    /// mezo-r36n9.387: they came back short of the bottom; the chat glides down once his finger lifts.
    @State private var settleToBottom = false
    // mezo-r36n9.313: photos with a question
    @State private var attachOpen = false
    @State private var cameraOpen = false
    @State private var galleryOpen = false
    @State private var photos: [ChatPickedPhoto] = []
    @State private var viewer: PhotoViewing?
    // mezo-r36n9.314: a file with a question
    @State private var file: ChatPickedFile?
    @State private var fileImporterOpen = false
    @State private var fileViewer: FileViewing?
    @State private var previewURL: URL?
    /// The workout editor over the chat (*Módosítom* on an own workout card).
    @State private var workoutEdit: WorkoutEdit?
    @Environment(\.planClient) private var plan
    @FocusState private var typing: Bool

    static let offlineLine = "Nincs net · a kérdésed elküldöm, amint lesz"

    private var chat: ChatStore2? { ritmus?.chatStore }
    /// Átépítés 2 (`mezo-r36n9.421.15`): with the new look's door open the frame draws its Porcelán parts
    /// (`ios/Boop/Porcelan/Chat/`); every state, action and presentation below stays the one shared logic.
    private var porcelain: Bool { PChatDoor.open }

    @Environment(LearningPauseStore.self) private var learningPause: LearningPauseStore?
    /// Room under the top bar; the „Most ne tanulj” strip needs more.
    private var topInset: CGFloat { learningPause?.isPaused == true ? 128 : 76 }

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        if let chat {
                            if chat.messages.isEmpty {
                                if porcelain {
                                    PChatEmpty(greeting: Self.greeting(Date()), drafting: chat.draftingThread,
                                               questions: chat.readyQuestions, busy: chat.answering) { q in Task { await ask(q) } }
                                } else { empty(chat) }
                            } else { conversation(chat) }
                        }
                        Color.clear.frame(height: composerRoom).id("end")
                    }
                    .padding(.horizontal, 16).padding(.top, topInset)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.85), value: chat?.messages.count)
                }
                .defaultScrollAnchor(.bottom)
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                .onScrollGeometryChange(for: ChatScroll.self) { geo in
                    ChatScroll(offset: geo.contentOffset.y,
                               toBottom: geo.contentSize.height + geo.contentInsets.bottom
                                   - geo.contentOffset.y - geo.containerSize.height)
                } action: { _, now in
                    var next = followUpScroll
                    next.scrolled(offset: now.offset, distanceToBottom: now.toBottom, dragging: dragging,
                                  nearBottom: FollowUpVisibility.nearBottom + followUpRoom)
                    guard next != followUpScroll else { return }
                    settleToBottom = next.shown && !followUpScroll.shown && now.toBottom > FollowUpVisibility.nearBottom
                    withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .easeOut(duration: 0.28)) { followUpScroll = next }
                }
                .onScrollPhaseChange { _, phase in
                    // His finger, or the coast of his fling (mezo-r36n9.390: a fast flick is mostly coast).
                    dragging = phase == .interacting || phase == .decelerating
                    // Back near the end: rest on the newest line so the returning suggestions cover nothing.
                    guard phase == .idle, settleToBottom else { return }
                    settleToBottom = false
                    if followUpScroll.shown {
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.3)) { proxy.scrollTo("end", anchor: .bottom) }
                    }
                }
                .refreshable { await chat?.refresh() }
                .background {
                    if porcelain { PCGround(lean: .pale).ignoresSafeArea() } else { VK.ground.ignoresSafeArea() }
                }
                .overlay(alignment: .top) {
                    Group {
                        if porcelain {
                            VStack(spacing: 6) { porcelainTopBar; PChatPauseStrip().padding(.horizontal, 16) }
                        } else {
                            VStack(spacing: 6) { topBar; TudasPauseStrip().padding(.horizontal, 16) }   // „Most ne tanulj” (mezo-r36n9.319)
                        }
                    }
                    .task { await learningPause?.load() }
                }
                .onChange(of: chat?.messages.last?.text) {
                    if chat?.followsEnd != false { proxy.scrollTo("end", anchor: .bottom) }
                }
                .onChange(of: chat?.messages.count) {
                    guard chat?.followsEnd != false else { return }
                    withAnimation { proxy.scrollTo("end", anchor: .bottom) }
                }
                .onChange(of: chat?.focusMessageId) { _, focus in
                    guard let focus else { return }
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(120))
                        if reduceMotion { proxy.scrollTo(focus, anchor: .center) }
                        else { withAnimation(.easeInOut(duration: 0.35)) { proxy.scrollTo(focus, anchor: .center) } }
                        withAnimation(.easeOut(duration: 0.2)) { highlighted = focus }
                        try? await Task.sleep(for: .milliseconds(1500))
                        if highlighted == focus { withAnimation(.easeOut(duration: 0.4)) { highlighted = nil } }
                        if chat?.focusMessageId == focus { chat?.focusMessageId = nil }
                    }
                }
            }
            VStack(spacing: 8) {
                if porcelain {
                    if chat?.hasQueued == true { PChatOfflineLine(text: Self.offlineLine) }
                    PChatComposer(input: $input, modeOpen: $modeOpen, mode: chat?.mode ?? .adaptive, followUps: followUps,
                                  followUpsShown: followUpScroll.shown, busy: chat?.answering == true, recording: recording,
                                  transcribing: transcribing, micAvailable: micAvailable, micUsable: ritmus?.recorder != nil,
                                  typing: $typing, onSend: send, onAsk: { q in Task { await ask(q) } }, onMic: mic,
                                  onPlus: { attachOpen = true }, photos: photos.map(\.image), onRemovePhoto: { photos.remove(at: $0) },
                                  file: file.map(ChatFileShown.init), onRemoveFile: { file = nil })
                } else {
                if chat?.hasQueued == true { OfflineChip(Self.offlineLine) }
                ChatComposer(input: $input, modeOpen: $modeOpen, mode: chat?.mode ?? .adaptive, followUps: followUps,
                             followUpsShown: followUpScroll.shown, busy: chat?.answering == true, recording: recording, transcribing: transcribing,
                             micAvailable: micAvailable, micUsable: ritmus?.recorder != nil, typing: $typing,
                             onSend: send, onAsk: { q in Task { await ask(q) } }, onMic: mic, onPlus: { attachOpen = true },
                             photos: photos.map(\.image), onRemovePhoto: { photos.remove(at: $0) },
                             file: file.map(ChatFileShown.init), onRemoveFile: { file = nil })
                }
            }
            .keepsKeyboard()
            .padding(.bottom, typing ? 8 : 20)
            .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.9), value: followUps)
            if modeOpen, let chat {
                if porcelain {
                    PChatModeMenu(mode: chat.mode, onPick: { chat.mode = $0; modeOpen = false }, onClose: { modeOpen = false })
                } else {
                    ChatModeMenu(mode: chat.mode, onPick: { chat.mode = $0; modeOpen = false }, onClose: { modeOpen = false })
                }
            }
            if drawer, let chat, porcelain {
                PChatDrawer(threads: chat.threads, openId: chat.thread?.id,
                            search: { [chat] q in try await chat.search(q) },
                            onOpen: { t in close { Task { await chat.open(t.id) } } },
                            onOpenHit: { hit in close { Task { await chat.open(hit.conversationId, focus: hit.messageId) } } },
                            onNew: { close { chat.newThread() } },
                            onRename: { t, title in Task { await chat.rename(t.id, to: title) } },
                            onDelete: { t, forget in Task { if !(await chat.delete(t.id, forgetLearned: forget)) { toast = "Nem sikerült törölni" } } },
                            onSettings: { close { settings = true } },
                            onClose: { close {} })
                    .transition(reduceMotion ? .opacity : .move(edge: .leading))
                    .zIndex(3)
            } else if drawer, let chat {
                ChatDrawer(threads: chat.threads, openId: chat.thread?.id,
                           search: { [chat] q in try await chat.search(q) },
                           onOpen: { t in close { Task { await chat.open(t.id) } } },
                           onOpenHit: { hit in close { Task { await chat.open(hit.conversationId, focus: hit.messageId) } } },
                           onNew: { close { chat.newThread() } },
                           onRename: { t, title in Task { await chat.rename(t.id, to: title) } },
                           onDelete: { t, forget in Task { if !(await chat.delete(t.id, forgetLearned: forget)) { toast = "Nem sikerült törölni" } } },
                           onSettings: { close { settings = true } },
                           onClose: { close {} })
                    .transition(reduceMotion ? .opacity : .move(edge: .leading))
                    .zIndex(3)
            }
        }
        .sheet(item: Binding(get: { chat?.creditDenial.map(DenialBox.init) },
                             set: { if $0 == nil { chat?.creditDenial = nil } })) { box in
            CreditUnlockSheet(denial: box.denial, storeEnabled: credit?.overview?.storeEnabled == true,
                              what: "Mélyebben", why: KeretemPage.why(box.denial)) {}
                .presentationDetents([.height(360)])
        }
        .onChange(of: chat?.messages.count) { Task { await credit?.refresh(); markDeepNote() } }
        .sheet(isPresented: $attachOpen) {
            let onCamera: (() -> Void)? = PhotoCapture.cameraAvailable && photos.count < ChatPhotoPrep.maxPerQuestion
                ? { attachOpen = false; cameraOpen = true } : nil
            let onGallery = { attachOpen = false; if roomForPhotos > 0 { galleryOpen = true } else { toast = Self.photoLimitLine } }
            if porcelain {
                PChatAttachSheet(onCamera: onCamera, onGallery: onGallery, onFile: { attachOpen = false; fileImporterOpen = true },
                                 onMeal: { attachOpen = false; openCapture() })
                    .pcSheetStyle([.height(PChatAttachSheet.height(camera: onCamera != nil))])
            } else {
                ChatAttachSheet(onCamera: onCamera, onGallery: onGallery, onFile: { attachOpen = false; fileImporterOpen = true },
                                onMeal: { attachOpen = false; openCapture() })
            }
        }
        .fullScreenCover(isPresented: $cameraOpen) {
            CameraPicker(onPick: { data in cameraOpen = false; addPhotos([data]) }, onCancel: { cameraOpen = false })
                .ignoresSafeArea()
        }
        .photoLibrary(isPresented: $galleryOpen, limit: roomForPhotos) { picked in addPhotos(picked) }
        .fileImporter(isPresented: $fileImporterOpen, allowedContentTypes: ChatFileTypes.all) { result in
            switch result {
            case .success(let url):
                Task {
                    do { file = try await ChatPickedFile.load(url: url) } catch { toast = ChatFileTypes.line(for: error) }
                }
            case .failure: toast = ChatFileTypes.line(for: ChatFileError.unreadable)
            }
        }
        .sheet(item: $fileViewer, onDismiss: {
            if let url = previewURL { ChatFilePreview.removeTemporary(url); previewURL = nil }
        }) { v in
            ChatFilePreview(url: v.url) { fileViewer = nil }.ignoresSafeArea()
        }
        .fullScreenCover(item: $viewer) { v in
            ChatPhotoViewer(photos: v.photos, index: v.index) { viewer = nil }
        }
        .sheet(isPresented: $settings) {
            if let chat, porcelain {
                PChatSettingsSheet(preferences: chat.preferences) { p in Task { await chat.save(p) } }.pcSheetStyle([.large])
            } else if let chat {
                ChatSettingsSheet(preferences: chat.preferences) { p in Task { await chat.save(p) } }.vkSheetStyle([.large])
            }
        }
        .nkToast($toast)
        .fullScreenCover(item: $rutinLaunch) { l in if let rutin { RutinWizardCover(launch: l, hub: rutin) } }
        .fullScreenCover(item: $workoutEdit) { w in
            NavigationStack {
                BlockBuilderPage(model: w.model, initialMode: .napok,
                                 custom: .init(back: { workoutEdit = nil }, onSaved: {}, onDeleted: { workoutEdit = nil }),
                                 onClose: { workoutEdit = nil })
            }
        }
        .confirmationDialog("Lecseréled a félbehagyott Rutinodat?",
                            isPresented: Binding { rutinWaiting != nil } set: { if !$0 { rutinWaiting = nil } },
                            titleVisibility: .visible, presenting: rutinWaiting) { draft in
            Button("Lecserélem", role: .destructive) { if let rutin { rutinLaunch = rutin.chatLaunch(draft) } }
            Button("Folytatom a félbehagyottat") { if let saved = rutin?.saved { rutinLaunch = RutinLaunch(draft: saved) } }
            Button("Mégse", role: .cancel) {}
        } message: { _ in Text("Van egy elkezdett, de el nem fogadott Rutinod. Ha lecseréled, az elvész.") }
        .task {
            await chat?.openDaily()
            #if DEBUG
            switch UserDefaults.standard.string(forKey: "previewOpen") {
            case "chatDrawer": drawer = true
            case "chatSettings": settings = true
            case "chatMode": modeOpen = true
            default: break
            }
            switch UserDefaults.standard.string(forKey: "previewDetail") {
            case "chatAttach": attachOpen = true
            case "chatFilePick": file = ChatFileSamples.lelet; input = "Mit gondolsz erről a leletről?"
            case "chatFileSent": file = ChatFileSamples.lelet; input = "Mit gondolsz erről a leletről?"; send()
            case "chatPhotoPick": addSamples(3); input = "Jó ez így edzés előtt?"
            case "chatPhotoSent":
                for data in ChatPhotoSamples.all.prefix(2).compactMap({ $0.jpegData(compressionQuality: 0.9) }) {
                    if let ready = await ChatPickedPhoto.prepare(data) { photos.append(ready) }
                }
                input = "Jó ez így edzés előtt?"; send()
            case "chatPhotoView":
                if UserDefaults.standard.string(forKey: "previewDetail") == "chatPhotoView" {
                    viewer = PhotoViewing(photos: ChatPhotoSamples.all, index: 0)
                }
            default: break
            }
            #endif
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active { Task { await chat?.refresh() } } }
    }

    private func close(_ then: @escaping () -> Void) {
        withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.9)) { drawer = false }
        then()
    }

    private var composerRoom: CGFloat { 190 + followUpRoom }
    /// The height the suggested questions take above the composer.
    private var followUpRoom: CGFloat { CGFloat(followUps.count) * 52 }

    /// Where the chat is scrolled: the offset and how far it is from resting on the newest line.
    private struct ChatScroll: Equatable { let offset: Double, toBottom: Double }

    /// The newest answer's suggestions, when he wants them and nothing is arriving.
    private var followUps: [String] {
        guard let chat, chat.preferences.followUps, !chat.answering, let last = chat.messages.last, !last.mine,
              last.state == .shown else { return [] }
        return last.followUps
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: 8) {
            if let onBack { round("chevron.left", "Vissza") { onBack() } }
            round("line.3.horizontal", "Beszélgetések") {
                withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.9)) { drawer = true }
            }
            Spacer()
            HStack(spacing: 9) {
                VKBoopFace(size: 28, thinking: chat?.answering == true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink).lineLimit(1)
                    Text(subtitle).font(.caption2).foregroundStyle(VK.ink3).lineLimit(1)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer()
            round("square.and.pencil", "Új beszélgetés") { chat?.newThread() }
                .disabled(chat?.answering == true).opacity(chat?.answering == true ? 0.4 : 1)
            if onBack != nil { Color.clear.frame(width: 44, height: 44) }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 14)
        // the conversation fades out under the bar instead of running into its buttons
        .background {
            LinearGradient(stops: [.init(color: VK.ground, location: 0), .init(color: VK.ground, location: 0.7),
                                   .init(color: VK.ground.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
        }
    }

    private var porcelainTopBar: some View {
        PChatTopBar(title: title, thinking: chat?.answering == true, onBack: onBack.map { back in { back() } },
                    onThreads: { withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.9)) { drawer = true } },
                    onNew: { chat?.newThread() }, newDisabled: chat?.answering == true)
    }

    private var title: String {
        guard let chat else { return porcelain ? "Atlas" : "Boop" }
        if chat.draftingThread { return "Új beszélgetés" }
        guard let t = chat.thread else { return "Ma" }
        return ChatStore2Title.shown(t)
    }

    private var subtitle: String { chat?.answering == true ? "Boop gondolkodik…" : ChatStore2Title.todayLong }

    private func round(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            PCSymbol(symbol).font(.system(size: 16, weight: .semibold)).foregroundStyle(VK.fg)
                .frame(width: 44, height: 44).glassEffect(.regular, in: .circle)
        }
        .buttonStyle(.plain).accessibilityLabel(label)
    }

    // MARK: - Empty

    private func empty(_ chat: ChatStore2) -> some View {
        VStack(spacing: 10) {
            PCCheckinFigure("beszelget", height: 200) { VKBoopFace(size: 96).padding(.bottom, 8) }.padding(.top, 30)
            Text(Self.greeting(Date())).font(.title.weight(.bold)).foregroundStyle(VK.ink)
            Text(chat.draftingThread ? "Új beszélgetés. Miről beszéljünk?" : "Ismerem a napjaidat. Miről beszéljünk?")
                .font(.subheadline).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
            VStack(spacing: 10) {
                ForEach(chat.readyQuestions, id: \.self) { q in
                    Button { Task { await ask(q) } } label: {
                        HStack {
                            Text(q).font(.body.weight(.medium)).foregroundStyle(VK.ink).multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: "arrow.up").font(.system(size: 13, weight: .semibold)).foregroundStyle(VK.ink2)
                        }
                        .padding(.horizontal, 16).frame(minHeight: 52)
                        .background { VKCardBackground(radius: 18) }
                        .vkTint(VK.terheles, at: .leading, strength: 0.12, radius: 18)
                        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(chat.answering)
                }
            }
            .padding(.top, 22)
        }
        .frame(maxWidth: .infinity)
    }

    static func greeting(_ now: Date) -> String {
        switch Calendar.current.component(.hour, from: now) {
        case 4..<10: "Jó reggelt!"
        case 10..<18: "Szia!"
        default: "Jó estét!"
        }
    }

    // MARK: - Boop's action cards

    private func cards(_ m: ChatMessage, _ chat: ChatStore2) -> ChatActionCards? {
        guard !m.actions.isEmpty else { return nil }
        let online = ritmus?.online ?? true
        return ChatActionCards(
            actions: m.actions, busy: chat.busyActions, problems: chat.actionProblems, online: online,
            onConfirm: { list, edited in
                if let card = list.first, card.kind == .questions {
                    // the answers go on as his message: Boop builds the workout from them (mezo-r36n9.449)
                    let words = ChatActionText.answerMessage(edited[card.id] ?? card.payload)
                    Task {
                        await chat.confirm(list, edited: edited, online: ritmus?.online ?? true)
                        // only a card the server took: an expired one would send answers Boop cannot use
                        if chat.actionProblems[card.id] == nil, chat.status(of: card.id) == .done, !chat.answering {
                            _ = await chat.ask(words, online: ritmus?.online ?? true)
                        }
                    }
                } else if let card = list.first, card.kind == .rutin { handOver(card) } else {
                    Task { await chat.confirm(list, edited: edited, online: ritmus?.online ?? true) }
                }
            },
            onUndo: { a in Task { await chat.undo(a, online: ritmus?.online ?? true) } },
            onDismiss: { list in Task { await chat.dismiss(list) } },
            onReopen: { chat.reopen($0) }, onOpen: onScreen,
            onSay: { words in if !chat.answering { Task { _ = await chat.ask(words, online: ritmus?.online ?? true) } } },
            onEdit: { card in editWorkout(card, chat) })
    }

    /// *Módosítom* on an own workout card: the existing workout editor with the card's rows; its *Mentés* confirms the
    /// card with what he set (mezo-r36n9.449). A refusal keeps the editor open.
    private func editWorkout(_ card: ChatAction, _ chat: ChatStore2) {
        guard let plan else { toast = "Most nem tudom megnyitni a szerkesztőt."; return }
        let model = BlockBuilderModel(client: plan, source: .custom(id: nil))
        model.customName = card.payload["name"]?.text ?? ""
        model.seed = ChatActionText.workoutExercises(card.payload)
        model.saveDraft = { name, rows throws(PlanFetchError) in
            let edited = ChatActionText.workoutPayload(card.payload, name: name, rows: rows)
            await chat.confirm([card], edited: [card.id: edited], online: ritmus?.online ?? true)
            // a refusal, or a card the server put away (expired): the editor stays open with the failure line
            if chat.actionProblems[card.id] != nil || chat.status(of: card.id) != .done { throw PlanFetchError.rejected(nil) }
            workoutEdit = nil
        }
        workoutEdit = WorkoutEdit(model: model)
        Task { await model.load() }
    }

    /// „Átnézem a végigvezetőben": the talked-through Rutin opens on the guided flow's summary; only there is it accepted.
    private func handOver(_ card: ChatAction) {
        guard let rutin, let draft = card.rutinDraft(today: RutinHub.today(BoopClock.now())) else {
            toast = "Most nem tudom megnyitni. Kérj új vázlatot."; return
        }
        Task {
            await evad?.load()
            let running = evad?.overview.flatMap { $0.season.status == "active" ? $0.season.id : nil }
            guard evad?.overview == nil && evad?.empty != true || running == card.rutinSeasonId else {
                toast = "Közben változott a Rutinod. Kérj új vázlatot."; return
            }
            rutin.reload()
            if let saved = rutin.saved, saved != draft { rutinWaiting = draft } else { rutinLaunch = rutin.chatLaunch(draft) }
        }
    }

    // MARK: - The conversation

    /// mezo-r36n9.458: „A havi mély válaszaid 80 %-át elhasználtad.” — once per cycle in total (shared with Keretem).
    private var deepNote: String? { deepNoteShown }

    private func markDeepNote() {
        guard deepNoteShown == nil, let o = credit?.overview, o.tier != "FREE", let deep = o.allowance("DEEP_ANSWER"),
              deep.total > 0, Double(deep.used) / Double(deep.total) >= 0.8 else { return }
        let cycle = o.renewsOn ?? ""
        guard warnedCycle != cycle else { return }
        warnedCycle = cycle
        deepNoteShown = "A havi mély válaszaid 80 %-át elhasználtad."
    }

    @ViewBuilder private func conversation(_ chat: ChatStore2) -> some View {
        let newestAnswer = chat.messages.last(where: { !$0.mine })?.id
        ForEach(chat.messages) { m in
            Group {
            if m.mine {
                if porcelain { porcelainMine(m, chat) } else { mine(m, chat) }
            } else if m.state == .streaming {
                if porcelain { PChatRichText(text: m.text, cursor: true) } else { streaming(m.text) }
            } else if porcelain {
                PChatAnswer(message: m, newest: m.id == newestAnswer, stepsOpen: chat.preferences.stepsOpen,
                            learned: chat.turnMemory[m.id], cards: cards(m, chat).map(PChatActionCards.init),
                            onReact: { r in Task { await chat.react(r, to: m.id) } },
                            onHide: { mem, undo in Task { await chat.hide(mem, in: m.id, undo: undo) } },
                            onDecide: { item, yes in Task { await chat.decide(item, accept: yes, answerId: m.id) } },
                            onUndo: { item in Task { await chat.undo(item, answerId: m.id) } },
                            onRetry: { retry(m.id) },
                            onDeepen: { Task { await chat.deepen(messageId: m.id) } },
                            deepening: chat.deepening == m.id,
                            deepNote: m.id == newestAnswer ? deepNote : nil)
                    .transition(.opacity)
            } else {
                ChatAnswerView(message: m, newest: m.id == newestAnswer, stepsOpen: chat.preferences.stepsOpen,
                               learned: chat.turnMemory[m.id], cards: cards(m, chat),
                               onReact: { r in Task { await chat.react(r, to: m.id) } },
                               onHide: { mem, undo in Task { await chat.hide(mem, in: m.id, undo: undo) } },
                               onDecide: { item, yes in Task { await chat.decide(item, accept: yes, answerId: m.id) } },
                               onUndo: { item in Task { await chat.undo(item, answerId: m.id) } },
                               onRetry: { retry(m.id) },
                               onDeepen: { Task { await chat.deepen(messageId: m.id) } },
                               deepening: chat.deepening == m.id,
                               deepNote: m.id == newestAnswer ? deepNote : nil)
                    .transition(.opacity)
            }
            }
            .id(m.id)
            .background {
                if highlighted == m.id {
                    RoundedRectangle(cornerRadius: 16, style: .continuous).fill(porcelain ? PC.actionSoft : VK.terheles.opacity(0.16))
                        .padding(-6).transition(.opacity)
                }
            }
        }
        if chat.answering, chat.messages.last?.state != .streaming {
            if porcelain { PChatLookingUp(names: chat.lookingUp) } else { lookingUp(chat.lookingUp) }
        }
    }

    private func mine(_ m: ChatMessage, _ chat: ChatStore2) -> some View {
        VStack(alignment: .trailing, spacing: 6) {
            if let sent = m.file {
                HStack { Spacer(minLength: 50); ChatFileCard(file: ChatFileShown(sent), onOpen: { openFile(sent, chat) }) }
            }
            if !m.photos.isEmpty {
                HStack {
                    Spacer(minLength: 50)
                    ChatBubblePhotos(ids: m.photos, cache: chat.photos) { shown, i in viewer = PhotoViewing(photos: shown, index: i) }
                }
            }
            if !m.text.isEmpty {
                HStack {
                    Spacer(minLength: 50)
                    Text(m.text).font(.body).foregroundStyle(VK.ink).padding(14)
                        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(VK.fg.opacity(0.12)))
                        .textSelection(.enabled)
                }
            }
            if m.state == .failed, let note = m.failureNote {
                // mezo-r36n9.458: the AI cost fuse — honest words, no retry button (it would fail the same way today)
                Text(note).font(.footnote.weight(.medium)).foregroundStyle(VK.ink2)
                    .frame(minHeight: 44)
                Button { drop(m.id) } label: {
                    Text("Elvetem").font(.footnote.weight(.medium)).foregroundStyle(VK.ink3).frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Elvetem ezt a kérdést")
            } else if m.state == .failed {
                Button { retry(m.id) } label: {
                    Text("Nem sikerült elküldeni · Újra").font(.footnote.weight(.medium)).foregroundStyle(VK.ink2)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Nem sikerült elküldeni, újra")
                Button { drop(m.id) } label: {
                    Text("Elvetem").font(.footnote.weight(.medium)).foregroundStyle(VK.ink3).frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Elvetem ezt a kérdést")
            } else if m.state == .queued {
                Text("Vár a netre").font(.caption).foregroundStyle(VK.ink3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .transition(.opacity.combined(with: .offset(y: 10)))
    }

    /// His question in the Porcelán frame: the file, the photos, the words pressed in, and what became of it.
    private func porcelainMine(_ m: ChatMessage, _ chat: ChatStore2) -> some View {
        VStack(alignment: .trailing, spacing: 6) {
            if let sent = m.file {
                HStack { Spacer(minLength: 50); PChatFileCard(file: ChatFileShown(sent), onOpen: { openFile(sent, chat) }) }
            }
            if !m.photos.isEmpty {
                HStack {
                    Spacer(minLength: 50)
                    ChatBubblePhotos(ids: m.photos, cache: chat.photos, onOpen: { shown, i in viewer = PhotoViewing(photos: shown, index: i) },
                                     porcelain: true)
                }
            }
            if !m.text.isEmpty { PChatMine(text: m.text) }
            if m.state == .failed {
                PChatFailed(note: m.failureNote, onRetry: { retry(m.id) }, onDrop: { drop(m.id) })
            } else if m.state == .queued {
                Text("Vár a netre").font(PCFont.footnote).foregroundStyle(PC.ink3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .transition(.opacity.combined(with: .offset(y: 10)))
    }

    private func lookingUp(_ names: [String]) -> some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small).tint(VK.ink2)
            Text(names.isEmpty ? "Boop gondolkodik…" : "Utánanéz: " + names.map { $0.lowercased() }.joined(separator: ", ") + "…")
                .font(.subheadline.weight(.medium)).foregroundStyle(VK.ink2)
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .background { VKCardBackground(radius: 14) }
        .accessibilityElement(children: .combine)
    }

    private func streaming(_ text: String) -> some View {
        ChatRichText(text: text, cursor: true)
    }

    // MARK: - Asking

    private var micAvailable: Bool { ritmus.map { $0.voiceInputAvailable($0.recorder) } ?? false }

    /// While Boop answers the text stays in the field (send is dimmed); it is cleared only once the question is taken.
    private func send() {
        let text = input
        let shots = photos
        let picked = file
        guard let chat, let ritmus, !chat.answering,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !shots.isEmpty || picked != nil else { return }
        // a photo or file question never waits for the net: they stay in the field
        if picked != nil, !ritmus.online { toast = Self.fileOfflineLine; return }
        if !shots.isEmpty, !ritmus.online { toast = Self.photoOfflineLine; return }
        input = ""
        photos = []
        file = nil
        Task {
            if !(await chat.ask(text, photos: shots.map(\.jpeg), file: picked, online: ritmus.online)) {
                if input.isEmpty { input = text }
                if photos.isEmpty { photos = shots }
                if file == nil { file = picked }
            }
        }
    }

    static let fileOfflineLine = "Fájlt csak nettel tudok elküldeni"

    /// Opens a sent file in the preview (from the phone's copy, else downloaded once).
    private func openFile(_ ref: ChatFileRef, _ chat: ChatStore2) {
        Task {
            guard let data = try? await chat.files.load(ref.id),
                  let url = ChatFilePreview.temporaryURL(name: ref.name, data: data) else {
                toast = "Most nem tudom megnyitni a fájlt"; return
            }
            previewURL = url
            fileViewer = FileViewing(url: url)
        }
    }

    static let photoOfflineLine = "Képet csak nettel tudok elküldeni"
    static let photoLimitLine = "Egy kérdéshez legfeljebb négy kép mehet"
    private var roomForPhotos: Int { max(0, ChatPhotoPrep.maxPerQuestion - photos.count) }

    /// Prepares picked or shot pictures and adds them to the field (at most four in all).
    private func addPhotos(_ raw: [Data]) {
        Task {
            for data in raw where photos.count < ChatPhotoPrep.maxPerQuestion {
                guard let ready = await ChatPickedPhoto.prepare(data) else { toast = "Ezt a képet nem tudtam megnyitni"; continue }
                // two quick picks prepare at once: check the limit again after the wait
                if photos.count < ChatPhotoPrep.maxPerQuestion { photos.append(ready) } else { toast = Self.photoLimitLine }
            }
        }
    }

    @discardableResult
    private func ask(_ text: String) async -> Bool {
        guard let chat, let ritmus else { return false }
        return await chat.ask(text, online: ritmus.online)
    }

    private func retry(_ id: String) {
        guard let chat, let ritmus else { return }
        Task { await chat.retry(id, online: ritmus.online) }
    }

    private func drop(_ id: String) {
        guard let chat else { return }
        Task { await chat.drop(id) }
    }

    /// One tap to talk, one to stop; what was heard fills the field (he sends it).
    private func mic() {
        guard let ritmus, let recorder = ritmus.recorder else { return }
        if !recording {
            guard micAvailable else { toast = RitmusEnvironment.voiceOfflineHint; return }
            Task {
                do { try await recorder.start(); recording = true }
                catch { recording = false; toast = MicCopy.line(for: error) }
            }
            return
        }
        recording = false
        transcribing = true
        Task {
            defer { transcribing = false }
            guard let capture = await recorder.stop() else { return }
            switch await ritmus.heardSpeech(capture, speechDenied: recorder.speechDenied) {
            case .text(let text): input = text
            case .problem(let line): toast = line
            }
        }
    }
}

/// Today's date as the server titles the day's own conversation, and as the top bar shows it.
enum ChatStore2Title {
    static var today: String { format("y. MMMM d.") }
    static var todayLong: String { format("MMM d., EEEE") }
    /// The day's own conversation reads „Ma” today; every other title as it is.
    static func shown(_ t: ChatThread) -> String { t.daily && t.title == today ? "Ma" : t.title }
    private static func format(_ pattern: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "hu")
        f.dateFormat = pattern
        return f.string(from: Date())
    }
}


/// The photos open full screen, and which one.
struct PhotoViewing: Identifiable {
    let id = UUID()
    let photos: [UIImage]
    let index: Int
}

extension BoopTabView {
    /// DEBUG previews: invented sample photos in the field.
    fileprivate func addSamples(_ n: Int) {
        #if DEBUG
        addPhotos(ChatPhotoSamples.all.prefix(n).compactMap { $0.jpegData(compressionQuality: 0.9) })
        #endif
    }
}

/// The workout editor opened from Boop's card.
struct WorkoutEdit: Identifiable {
    let id = UUID()
    let model: BlockBuilderModel
}
