import SwiftUI
import BoopCore
import BoopDesign

/// Every visible string of sign-in and register (Boop, never Mezo — a test checks).
enum AuthCopy {
    static let signInEyebrow = "Boop", signInTitle = "Jó újra látni", signInSub = "Lépj be a Boop-fiókoddal."
    static let registerEyebrow = "Új fiók", registerTitle = "Kezdjük el", registerSub = "A meghívókóddal regisztrálsz."
    static let signIn = "Belépek", register = "Regisztrálok", haveInvite = "Van meghívókódom", haveAccount = "Már van fiókom"
    static let all = [signInEyebrow, signInTitle, signInSub, registerEyebrow, registerTitle, registerSub, signIn, register, haveInvite, haveAccount]
}

/// The top of both auth screens: the wordmark, Boop's face, the eyebrow, a bold title, one line (new look, S6).
private struct AuthHead: View {
    let eyebrow: String, title: String, sub: String, orb: CGFloat
    var body: some View {
        VStack(spacing: 0) {
            Text("boop").font(.system(.title, design: .rounded).weight(.light)).tracking(4).foregroundStyle(VK.ink).padding(.top, 70)
                .accessibilityLabel("Boop")
            PCCheckinFigure("udvozles", height: orb * 1.7) { VKBoopDot(size: orb * 0.62).frame(height: orb) }.padding(.top, PorcelanLook.on ? 14 : 20)
            Text(eyebrow).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2).padding(.top, 20)
            Text(title).font(.largeTitle.weight(.bold)).foregroundStyle(VK.ink).padding(.top, 6)
                .multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
            Text(sub).font(.body).foregroundStyle(VK.ink2).padding(.top, 6).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Sign-in, with a way to register with an invite code.
struct AuthFlow: View {
    @State private var registering = UserDefaults.standard.bool(forKey: "register")
    /// „Új kinézet": the new welcome, registration and sign-in (`Porcelan/Indulas`, mezo-r36n9.421.18). Off = today's.
    @AppStorage(PCLook.key) private var newLook = false
    var body: some View {
        if newLook && PorcelanLook.on { PAuthFlow() }
        else if registering { RegisterView { registering = false } }
        else { SignInView { registering = true } }
    }
}

struct SignInView: View {
    var onRegister: () -> Void
    @Environment(Session.self) private var session
    @State private var form = AuthForm()
    @State private var shown: [AuthForm.Field: String] = [:]
    @State private var serverError: AuthError?
    @State private var busy = false

    var body: some View {
        VKScreen(tone: .ma, onBack: nil) {
            VStack(spacing: 0) {
                AuthHead(eyebrow: AuthCopy.signInEyebrow, title: AuthCopy.signInTitle, sub: AuthCopy.signInSub, orb: 130)
                VStack(alignment: .leading, spacing: 14) {
                    if let serverError { ServerErrorCard(error: serverError) }
                    else if session.loginExpired { LoginExpiredNote() }
                    VKField("E-mail cím", text: $form.email, kind: .email, content: .username, problem: shown[.email])
                    VKField("Jelszó", text: $form.password, kind: .password, content: .password, problem: shown[.password])
                    VKButton(busy ? "Pillanat…" : AuthCopy.signIn) { if !busy { submit() } }.padding(.top, 10)
                    Button(action: onRegister) {
                        Text(AuthCopy.haveInvite).font(.body.weight(.semibold)).foregroundStyle(VK.ink2)
                            .frame(maxWidth: .infinity).frame(height: 44)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 28)
            }
        }
        .onChange(of: form) { old, new in
            if old.email != new.email { shown[.email] = nil }
            if old.password != new.password { shown[.password] = nil }
            if old.invite != new.invite { shown[.invite] = nil }
            if old.name != new.name { shown[.name] = nil }
        }
        .sensoryFeedback(.error, trigger: serverError)
    }

    private func submit() {
        shown = form.problems(register: false)
        serverError = nil
        guard shown.isEmpty else { return }
        busy = true
        Task {
            defer { busy = false }
            do { try await session.signIn(email: form.trimmedEmail, password: form.password) }
            catch let e as AuthError { serverError = e } catch { serverError = .server }
        }
    }
}

struct RegisterView: View {
    var onBack: () -> Void
    @Environment(Session.self) private var session
    @State private var form = AuthForm()
    @State private var shown: [AuthForm.Field: String] = [:]
    @State private var serverError: AuthError?
    @State private var busy = false

    var body: some View {
        VKScreen(tone: .ma, onBack: onBack) {
            VStack(spacing: 0) {
                AuthHead(eyebrow: AuthCopy.registerEyebrow, title: AuthCopy.registerTitle, sub: AuthCopy.registerSub, orb: 96)
                VStack(alignment: .leading, spacing: 14) {
                    if let serverError, !isFieldError(serverError) { ServerErrorCard(error: serverError) }
                    VKField("Meghívókód", text: $form.invite, kind: .code, problem: problem(.invite, "inviteCode"))
                    VKField("A neved", text: $form.name, kind: .name, content: .name, problem: problem(.name, "name"))
                    VKField("E-mail cím", text: $form.email, kind: .email, content: .username, problem: problem(.email, "email"))
                    VKField("Jelszó · legalább 8 karakter", text: $form.password, kind: .password, content: .newPassword, problem: problem(.password, "password"))
                    VKButton(busy ? "Pillanat…" : AuthCopy.register) { if !busy { submit() } }.padding(.top, 10)
                    Button(action: onBack) {
                        Text(AuthCopy.haveAccount).font(.body.weight(.semibold)).foregroundStyle(VK.ink2)
                            .frame(maxWidth: .infinity).frame(height: 44)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 28)
            }
        }
        .onChange(of: form) { old, new in
            if old.email != new.email { shown[.email] = nil }
            if old.password != new.password { shown[.password] = nil }
            if old.invite != new.invite { shown[.invite] = nil }
            if old.name != new.name { shown[.name] = nil }
        }
        .sensoryFeedback(.error, trigger: serverError)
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
    private func isFieldError(_ e: AuthError) -> Bool {
        switch e { case .inviteInvalid, .emailTaken, .field: true; default: false }
    }

    private func submit() {
        shown = form.problems(register: true)
        serverError = nil
        guard shown.isEmpty else { return }
        busy = true
        Task {
            defer { busy = false }
            do { try await session.register(invite: form.trimmedInvite, email: form.trimmedEmail, password: form.password, name: form.trimmedName) }
            catch let e as AuthError { serverError = e } catch { serverError = .server }
        }
    }
}

/// mezo-r36n9.381: why the app is back at sign-in — the login ran out, nothing was lost.
private struct LoginExpiredNote: View {
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            PCSymbol("clock.arrow.circlepath").font(.body).foregroundStyle(VK.ink2).accessibilityHidden(true)
            Text("Lejárt a belépésed. Lépj be újra – minden adatod megvan.")
                .font(.subheadline.weight(.medium)).foregroundStyle(VK.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(VK.track))
        .accessibilityElement(children: .combine)
    }
}

private struct ServerErrorCard: View {
    let error: AuthError
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.circle.fill").font(.body).foregroundStyle(VK.worse).accessibilityHidden(true)
            Text(hungarianText(error)).font(.subheadline.weight(.medium)).foregroundStyle(VK.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(VK.worse.opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(VK.worse.opacity(0.6), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}
