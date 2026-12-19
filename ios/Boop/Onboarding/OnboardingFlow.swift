import SwiftUI
import BoopCore
import BoopDesign

/// First run: profile → first weight → Health → the guided setup from its step 4 (life style, goal, tempo, sleep —
/// profile and weight were just asked, `mezo-r36n9.288.29`) → a short Boop hello, then the shell. Leaving the setup
/// early is fine: the hello still comes, and onboarding completes exactly as before.
struct OnboardingFlow: View {
    let me: Me
    @Environment(Session.self) private var session
    @Environment(HealthLink.self) private var link: HealthLink?
    @Environment(TestadatokStore.self) private var testadatok: TestadatokStore?
    @Environment(SulyStore.self) private var suly: SulyStore?
    @State private var model: OnboardingModel?
    @State private var hello = HelloGate()
    @Environment(RutinHub.self) private var rutin: RutinHub?
    @Environment(\.planClient) private var plan

    /// The sex he has just chosen, until the saved profile is read back: the next steps' pictures follow it.
    @State private var pickedSex: String?
    @Environment(\.pcFigureSex) private var profileSex

    /// „Új kinézet": the new first run (`Porcelan/Indulas`, mezo-r36n9.421.18). Off = today's flow, untouched.
    @AppStorage(PCLook.key) private var newLook = false

    var body: some View {
        if newLook && PorcelanLook.on { PIndulasDoor(me: me) }
        else { steps.environment(\.pcFigureSex, pickedSex ?? profileSex) }
    }

    @ViewBuilder private var steps: some View {
        #if DEBUG
        if let step = UserDefaults.standard.string(forKey: "previewStep") {
            let m = OnboardingModel(client: session.client) {}
            switch step {
            case "weight": WeightStep(model: m)
            case "hello": HelloStep()
            case "connect": if let link { ConnectFlow(link: link) {} } else { Text("no link") }
            case "wizard": if let testadatok { TDWizard(store: testadatok, suly: suly, first: 4) {} } else { Text("no store") }
            default: ProfileStep(model: m, name: me.name) { pickedSex = $0 }
            }
        } else { flow }
        #else
        flow
        #endif
    }

    private var flow: some View {
        Group {
            if let model {
                switch model.step {
                case .loading: ZStack { VK.ground.ignoresSafeArea(); ProgressView().tint(VK.fg) }.vkScheme()
                case .failed:
                    VKScreen(tone: .nodata, onBack: nil) {
                        VStack(spacing: 14) {
                            if PorcelanLook.on {
                                FlowFigure("nincsnet") { VKBoopDot(size: 70).saturation(0.3).opacity(0.8) }
                            } else {   // the shipping screen, as it was
                                Spacer(minLength: 220)
                                VKBoopDot(size: 70).saturation(0.3).opacity(0.8)
                            }
                            Text("Most nem érem el az adataidat.").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink)
                                .multilineTextAlignment(.center).padding(.top, 10).accessibilityAddTraits(.isHeader)
                            Text(onboardingText(model.problem ?? .server)).font(.body).foregroundStyle(VK.ink2).multilineTextAlignment(.center)
                            VKButton("Újra próbálom") { Task { await model.start() } }.padding(.top, 14)
                        }
                    }
                case .profile: ProfileStep(model: model, name: me.name) { pickedSex = $0 }
                case .weight: WeightStep(model: model)
                case .finishing:
                    if let link, hello.connecting || !link.connected, !hello.setup, !hello.showing {
                        // `connected` flips after the permission step; `connecting` keeps the backfill on screen.
                        ConnectFlow(link: link) { hello.setup = true }.onAppear { hello.connecting = true }
                    } else if !hello.showing, RutinFeature.enabled, let rutin, let rutinPlan = plan.orPreview {
                        // With the Rutin on, first run builds the first Rutin (spec §7); leaving it goes on to the hello
                        // and the Ma card offers it again.
                        RTWizard(model: rutin.model(rutin.startLaunch().draft), plan: rutinPlan, startAt: nil,
                                 close: { rutin.reload(); hello.showing = true }, done: { rutin.reload(); hello.showing = true })
                            .vkScheme()
                            .onAppear { hello.setup = true }
                    } else if !hello.showing, let testadatok {
                        // the guided setup from step 4: nothing asked twice; quitting or saving goes on to the hello
                        TDWizard(store: testadatok, suly: suly, first: 4) { hello.showing = true }
                            .onAppear { hello.setup = true }
                    } else {
                        HelloStep().onAppear { hello.showing = true }
                    }
                }
            } else {
                VK.ground.ignoresSafeArea()
            }
        }
        .animation(.easeInOut(duration: 0.3), value: model?.step)
        .onChange(of: model?.problem) { _, p in if p == .unauthorized { session.signOut() } }
        .task {
            guard model == nil else { return }
            let m = OnboardingModel(client: session.client) { [session, hello] in
                while !hello.showing { try? await Task.sleep(for: .milliseconds(200)) }   // Health + calendar first
                try? await Task.sleep(for: .seconds(2.4))     // let the hello moment breathe
                await session.markOnboarded()
            }
            model = m
            await m.start()
        }
    }
}

/// Opens once the hello shows: after the connect flow, or straight away when already connected.
@MainActor @Observable private final class HelloGate { var connecting = false; var setup = false; var showing = false }

/// A full screen's picture where the app's light used to stand alone: the figure melts into the ground at its lower edge.
/// Without a picture (no sex known, accessibility sizes) the light stays.
struct FlowFigure<Fallback: View>: View {
    let scene: String, height: CGFloat, top: CGFloat, fallback: Fallback
    @Environment(\.pcFigureSex) private var sex
    @Environment(\.dynamicTypeSize) private var typeSize
    init(_ scene: String, height: CGFloat = 250, top: CGFloat = 60, @ViewBuilder fallback: () -> Fallback) {
        self.scene = scene; self.height = height; self.top = top; self.fallback = fallback()
    }
    var body: some View {
        let on = PCFigure.shows(scene, sex: sex, typeSize: typeSize)
        Group { if on { PCCheckinFigure(scene, height: height) { fallback } } else { fallback.frame(height: 160).padding(.top, 60) } }
            .padding(.top, top)
            .frame(maxWidth: .infinity)
    }
}

private struct HelloStep: View {
    var body: some View {
        VKScreen(tone: .ma, onBack: nil) {
            VStack(spacing: 0) {
                if PorcelanLook.on { FlowFigure("siker", height: 270, top: 70) { VKBoopDot(size: 120) } }
                else { VKBoopDot(size: 120).frame(height: 200).padding(.top, 90) }   // the shipping screen, as it was
                Text("Minden megvan").font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2).padding(.top, 24)
                Text("Szia, Boop vagyok").font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).padding(.top, 8)
                    .accessibilityAddTraits(.isHeader)
                Text("Innentől én viszem a reggeleidet.").font(.body).foregroundStyle(VK.ink2).padding(.top, 6)
                Text("Holnap reggeltől én kezdem a napod: az alvásodból, a naptáradból és a tervedből mondom meg, mire figyelj. Ez a kis fény vagyok én — itt találsz, ha kérdeznél.")
                    .font(.title3).lineSpacing(3).foregroundStyle(VK.ink.opacity(0.85)).multilineTextAlignment(.center).padding(.top, 20)
                ProgressView().tint(VK.fg).padding(.top, 28)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
