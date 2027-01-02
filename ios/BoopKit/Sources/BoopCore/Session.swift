import Foundation
import Observation
import OpenAPIRuntime
import OpenAPIURLSession
import BoopAPI

public struct Me: Equatable, Sendable {
    public let id: UUID
    public let name: String
    public let email: String
    public let onboarded: Bool
    public let timezone: String

    public init(id: UUID, name: String, email: String, onboarded: Bool, timezone: String) {
        self.id = id
        self.name = name
        self.email = email
        self.onboarded = onboarded
        self.timezone = timezone
    }
}

/// Who is signed in and what the app should show: sign-in, offline, onboarding or the shell.
@MainActor @Observable
public final class Session {
    public enum State: Equatable { case loading, signedOut, offline, needsOnboarding(Me), ready(Me) }

    public private(set) var state: State = .loading
    /// mezo-r36n9.381: the last sign-out happened because the login ran out — the sign-in screen says so.
    public private(set) var loginExpired = false
    /// The authenticated client (token middleware attached); screens share it.
    public let client: Client
    /// The food pictures kept on the phone, one folder per account (`storePhotos(in:)`).
    public let photos: FoodPhotoStore
    @ObservationIgnored private var photosFolder: Task<Void, Never>?
    @ObservationIgnored let tokens: TokenStore
    /// The same transport, base URL and token for the calls decoded by hand (the block builder, mezo-r36n9.83).
    public let raw: RawJSONClient
    @ObservationIgnored let expiry = LoginExpiry()
    @ObservationIgnored private let writes = WriteWatch()

    /// Told after every write that went through, on any thread.
    public func onWrite(_ handler: (@Sendable () -> Void)?) { writes.onWrite(handler) }

    public init(tokens: TokenStore = KeychainTokenStore(), transport: any ClientTransport = makeTransport(), baseURL: URL = BoopConfig.apiBaseURL) {
        self.tokens = tokens
        let photos = FoodPhotoStore()
        self.photos = photos
        let watched = SessionTransport(base: transport, tokens: tokens, expiry: expiry, writes: writes)
        self.client = makeClient(baseURL: baseURL, tokens: tokens, transport: watched, photos: photos)
        self.raw = RawJSONClient(transport: watched, baseURL: baseURL, token: { tokens.read() })
        expiry.onRefused { [weak self] in
            Task { @MainActor in self?.loginRanOut() }
        }
    }

    /// The transport saw the stored login refused — now, or already handled by `loginRanOut` while this call ran.
    private func refusedLogin() -> Bool { expiry.take() || (loginExpired && tokens.read() == nil) }

    /// Any call was refused with the stored login: back to sign-in, with the reason shown there.
    private func loginRanOut() {
        _ = expiry.take()
        guard state != .signedOut, tokens.read() != nil else { return }
        loginExpired = true
        signOut()
    }

    /// The signed-in account's picture folder, nil when signed out. Each call waits for the one before it, so a quick
    /// sign-out and sign-in always ends on the account that came last.
    @discardableResult
    public func storePhotos(in directory: URL?) -> Task<Void, Never> {
        let before = photosFolder
        let task = Task { [photos] in
            await before?.value
            await photos.use(directory: directory)
        }
        photosFolder = task
        return task
    }

    public func bootstrap() async {
        guard tokens.read() != nil else { state = .signedOut; return }
        await loadMe()
    }

    public func retry() async {
        state = .loading
        await bootstrap()
    }

    /// Reloads the account after onboarding finished on the server.
    public func markOnboarded() async { await loadMe() }

    #if DEBUG
    /// Simulator review only (launch argument `-preview onboarding|shell`); not compiled into release builds.
    public func debugPreview(_ name: String) {
        // `-previewKeepWorkout YES`: the same user on every launch, so a running workout is found again.
        let id = UserDefaults.standard.bool(forKey: "previewKeepWorkout")
            ? UUID(uuidString: "00000000-0000-4000-8000-000000000233")! : UUID()
        let me = Me(id: id, name: "Dani", email: "dani@pelda.hu", onboarded: name == "shell", timezone: "Europe/Budapest")
        state = name == "shell" ? .ready(me) : .needsOnboarding(me)
    }
    #endif

    public func signOut() {
        let old = tokens.read()
        tokens.clear()
        storePhotos(in: nil)
        if old != nil { NotificationCenter.default.post(name: .boopSignedOut, object: nil, userInfo: ["token": old as Any]) }
        state = .signedOut
    }

    public func signIn(email: String, password: String) async throws(AuthError) {
        let token: String
        do {
            switch try await client.login(body: .json(.init(email: email, password: password))) {
            case .ok(let ok): token = try ok.body.json.token
            case .unauthorized: throw AuthError.badCredentials
            case .badRequest(let r): throw authError(status: 400, messages: (try? r.body.json) ?? [])
            default: throw AuthError.server
            }
        } catch let e as AuthError { throw e } catch { throw isNetworkFailure(error) ? .offline : .server }
        try store(token)
        loginExpired = false
        await loadMe()
    }

    public func register(invite: String, email: String, password: String, name: String) async throws(AuthError) {
        let token: String
        do {
            let body = Components.Schemas.RegisterRequest(inviteCode: invite, email: email, password: password, name: name, language: .hu)
            switch try await client.register(body: .json(body)) {
            case .ok(let ok): token = try ok.body.json.token
            case .conflict(let r): throw authError(status: 409, messages: (try? r.body.json) ?? [])
            case .badRequest(let r): throw authError(status: 400, messages: (try? r.body.json) ?? [])
            default: throw AuthError.server
            }
        } catch let e as AuthError { throw e } catch { throw isNetworkFailure(error) ? .offline : .server }
        try store(token)
        await loadMe()
    }

    private func store(_ token: String) throws(AuthError) {
        do { try tokens.write(token) } catch { throw .server }
    }

    private func loadMe() async {
        do {
            switch try await client.me() {
            case .ok(let ok):
                let m = try ok.body.json
                let me = Me(id: UUID(uuidString: m.id) ?? UUID(), name: m.name, email: m.email, onboarded: m.onboarded, timezone: m.timezone)
                state = me.onboarded ? .ready(me) : .needsOnboarding(me)
                NotificationCenter.default.post(name: .boopSignedIn, object: nil, userInfo: ["userId": me.id])
            case .unauthorized:
                loginExpired = true
                signOut()
            default:
                if refusedLogin() { loginExpired = true; signOut() } else { state = .offline }
            }
        } catch {
            // the server's bare 401 does not decode as `.unauthorized`; the transport saw it all the same
            if refusedLogin() { loginExpired = true; signOut() } else { state = .offline }
        }
    }
}

public extension Notification.Name {
    /// The account is known (after `me` succeeded: bootstrap, sign-in, register). userInfo `userId: UUID`.
    /// The app delegate listens to register for remote notifications — no UI involved.
    static let boopSignedIn = Notification.Name("io.mrkuhne.boop.signedIn")
    /// Sign-out; userInfo `token: String` is the JWT just cleared, so the delegate can still DELETE the push device.
    static let boopSignedOut = Notification.Name("io.mrkuhne.boop.signedOut")
}
