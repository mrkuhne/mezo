import SwiftUI
import BoopCore
import BoopDesign

// MARK: - Pages 1–2: the welcome, registration and sign-in
//
// The session calls, the local rules (`AuthForm`) and the server answers are the app's; these are the pages. A device
// that has signed in before opens on sign-in, a new one on the welcome.

/// The words of the three pages, in one place (never „Boop", never „Mezo").
enum PAuthCopy {
    static let wordmark = "ATLAS"
    static let promise = "Az alvásod, az evésed, a mozgásod és a súlyod egy helyen."
    static let promiseSub = "Egy társsal, aki egyben látja."
    static let haveInvite = "Meghívóm van"
    static let haveAccount = "Már van fiókom"
    static let registerTitle = "Kezdjük el"
    static let register = "Regisztrálok"
    static let signInTitle = "Jó újra látni"
    static let signIn = "Belépek"
    static let expired = "Lejárt a belépésed. Lépj be újra, minden adatod megvan."
    static let all = [wordmark, promise, promiseSub, haveInvite, haveAccount, registerTitle, register, signInTitle, signIn, expired]
}

/// Has anyone signed in on this device before? It only chooses the first page, and it survives sign-out.
enum PAuthMemory {
    static let key = "atlas.indulas.signedInBefore"
    static var signedInBefore: Bool { UserDefaults.standard.bool(forKey: key) }
    static func remember() { UserDefaults.standard.set(true, forKey: key) }
}

struct PAuthFlow: View {
    enum Page: String { case welcome, register, signin }
    @State private var page: Page
    @State private var forward = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init() {
        var start: Page = PAuthMemory.signedInBefore ? .signin : .welcome
        #if DEBUG
        if let s = UserDefaults.standard.string(forKey: "indulasAuth"), let p = Page(rawValue: s) { start = p }
        #endif
        _page = State(initialValue: start)
    }

    var body: some View {
        ZStack {
            PCGround(lean: .pale)
            Group {
                switch page {
                case .welcome: PWelcomePage(onInvite: { go(.register) }, onAccount: { go(.signin) })
                case .register: PRegisterPage(onBack: { go(.welcome, forward: false) }, onAccount: { go(.signin) })
                case .signin: PSignInPage(onBack: { go(.welcome, forward: false) }, onInvite: { go(.register) })
                }
            }
            .id(page)
            .transition(reduceMotion ? .opacity : .asymmetric(
                insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)))
        }
        .animation(reduceMotion ? PCMotion.fade : PCMotion.navigate, value: page)
        .vkScheme()
    }

    private func go(_ p: Page, forward f: Bool = true) { forward = f; page = p }
}

/// 1 · The promise, before anything is asked.
struct PWelcomePage: View {
    var onInvite: () -> Void
    var onAccount: () -> Void
    var body: some View {
        PCStepPage(nil) {
            PCHeadFigure("udvozles", height: 300, maxWidth: 330, melts: true)
                .frame(maxWidth: .infinity).padding(.top, 4)
            VStack(alignment: .leading, spacing: 12) {
                Text(PAuthCopy.wordmark).font(PCFont.display(15, .semibold, relativeTo: .subheadline)).tracking(5).foregroundStyle(PC.actionText)
                Text(PAuthCopy.promise).font(PCFont.display(31, .semibold, relativeTo: .largeTitle)).foregroundStyle(PC.ink)
                    .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                Text(PAuthCopy.promiseSub).font(.system(.callout)).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
            }
            areas
        } foot: {
            PCStepFoot(PAuthCopy.haveInvite, quiet: PAuthCopy.haveAccount, onQuiet: onAccount, action: onInvite)
        }
    }

    /// The four areas on one line: they belong together.
    private var areas: some View {
        HStack(spacing: 0) {
            ForEach(Array(Self.seats.enumerated()), id: \.offset) { i, seat in
                if i > 0 { Capsule().fill(PC.hairline).frame(height: 2).frame(maxWidth: .infinity) }
                PCGlyphSeat(seat.symbol, hue: seat.hue, size: 50, centered: true)
            }
        }
        .padding(.horizontal, 6)
        .accessibilityElement()
        .accessibilityLabel("Alvás, étkezés, mozgás és súly, összekötve")
    }
    private static let seats: [(symbol: String, hue: PCHue)] = [
        ("bed.double.fill", .lavender), ("fork.knife", .food), ("figure.run", .load), ("scalemass.fill", .sky),
    ]
}

/// 2a · Registration with an invite.
struct PRegisterPage: View {
    var onBack: () -> Void
    var onAccount: () -> Void
    @Environment(Session.self) private var session
    @State private var form = AuthForm()
    @State private var shown: [AuthForm.Field: String] = [:]
    @State private var serverError: AuthError?
    @State private var busy = false
    @FocusState private var typing: Bool

    var body: some View {
        PCStepPage(PAuthCopy.registerTitle, scene: "udvozles", figureShown: !typing, onBack: onBack) {
            PCFieldTray {
                PCField("Meghívókód", text: $form.invite, kind: .code, problem: problem(.invite, "inviteCode"))
                PCField("A neved", text: $form.name, kind: .name, problem: problem(.name, "name"))
                PCField("E-mail cím", text: $form.email, kind: .email, problem: problem(.email, "email"))
                PCField("Jelszó", text: $form.password, kind: .newPassword, prompt: "legalább 8 karakter",
                        problem: problem(.password, "password"), last: true) { submit() }
            }
            .focused($typing)
        } foot: {
            PCStepFoot(PAuthCopy.register, busy: busy, problem: general, quiet: PAuthCopy.haveAccount, onQuiet: onAccount) { submit() }
        }
        .onChange(of: form) { old, new in
            if old.email != new.email { shown[.email] = nil }
            if old.password != new.password { shown[.password] = nil }
            if old.invite != new.invite { shown[.invite] = nil }
            if old.name != new.name { shown[.name] = nil }
        }
        .pcHaptic(.error, trigger: serverError) { _, now in now != nil }
    }

    /// Local rule first, then a server answer for the same field (invite used, e-mail taken, field message).
    private func problem(_ f: AuthForm.Field, _ api: String) -> String? {
        if let p = shown[f] { return p }
        switch serverError {
        case .inviteInvalid? where f == .invite: return hungarianText(.inviteInvalid)
        case .emailTaken? where f == .email: return hungarianText(.emailTaken)
        case .field(let name, let text)? where name == api: return text
        default: return nil
        }
    }
    private var general: String? {
        switch serverError {
        case nil, .inviteInvalid?, .emailTaken?, .field?: nil
        case let e?: hungarianText(e)
        }
    }

    private func submit() {
        shown = form.problems(register: true)
        serverError = nil
        guard shown.isEmpty, !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await session.register(invite: form.trimmedInvite, email: form.trimmedEmail, password: form.password, name: form.trimmedName)
                PAuthMemory.remember()
            } catch let e as AuthError { serverError = e } catch { serverError = .server }
        }
    }
}

/// 2b · Sign-in.
struct PSignInPage: View {
    var onBack: () -> Void
    var onInvite: () -> Void
    @Environment(Session.self) private var session
    @State private var form = AuthForm()
    @State private var shown: [AuthForm.Field: String] = [:]
    @State private var serverError: AuthError?
    @State private var busy = false
    @FocusState private var typing: Bool

    var body: some View {
        PCStepPage(PAuthCopy.signInTitle, scene: "udvozles", figureShown: !typing, onBack: PAuthMemory.signedInBefore ? nil : onBack) {
            if session.loginExpired, serverError == nil {
                PCWell(padding: 16) {
                    HStack(alignment: .top, spacing: 10) {
                        PCSymbol("clock.arrow.circlepath").font(.body).foregroundStyle(PC.ink2).accessibilityHidden(true)
                        Text(PAuthCopy.expired).font(PCFont.body).foregroundStyle(PC.ink).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            PCFieldTray {
                PCField("E-mail cím", text: $form.email, kind: .email, problem: shown[.email])
                PCField("Jelszó", text: $form.password, kind: .password, problem: shown[.password], last: true) { submit() }
            }
            .focused($typing)
        } foot: {
            PCStepFoot(PAuthCopy.signIn, busy: busy, problem: serverError.map { hungarianText($0) }, quiet: PAuthCopy.haveInvite,
                       onQuiet: onInvite) { submit() }
        }
        .onChange(of: form) { old, new in
            if old.email != new.email { shown[.email] = nil }
            if old.password != new.password { shown[.password] = nil }
        }
        .pcHaptic(.error, trigger: serverError) { _, now in now != nil }
    }

    private func submit() {
        shown = form.problems(register: false)
        serverError = nil
        guard shown.isEmpty, !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await session.signIn(email: form.trimmedEmail, password: form.password)
                PAuthMemory.remember()
            } catch let e as AuthError { serverError = e } catch { serverError = .server }
        }
    }
}
