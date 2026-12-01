import SwiftUI
import WebKit
import SafariServices
import BoopDesign

// THROWAWAY SPIKE (mezo-r36n9.234, spec 2026-11-30-boop-technika-video-design.md §7). Never merge to main.
//
// On this branch `BoopApp` shows ONLY this screen: no Session, no app delegate, no stores, no outbox, no Health, no
// notifications, and every widget / Live Activity / alarm intent does nothing. It reads and writes no app data and
// talks to no Boop server, so it can sit on the phone under the real bundle id. Only a tap on play loads anything
// from YouTube / Instagram. Not inside `#if DEBUG`: the phone install is a Release build.
//
// Simulator: `-tv <scene id>` opens a scene, `-tvStills NO` hides the stills, `-tvY 300` opens the sheet scrolled.

// MARK: - Links (spec §5.2)

struct TVLink: Equatable {
    enum Provider { case youtube, instagram
        var name: String { self == .youtube ? "YouTube" : "Instagram" } }
    let provider: Provider
    /// `watch`, `shorts`, `reel`, `p`, `tv`.
    let kind: String
    let id: String
    var start: Int?

    var url: URL {
        switch provider {
        case .youtube:
            let base = kind == "shorts" ? "https://www.youtube.com/shorts/\(id)" : "https://www.youtube.com/watch?v=\(id)"
            return URL(string: start.map { base + (kind == "shorts" ? "?" : "&") + "t=\($0)" } ?? base)!
        case .instagram: return URL(string: "https://www.instagram.com/\(kind)/\(id)/")!
        }
    }

    enum Parsed: Equatable { case link(TVLink), share, bad }

    static func parse(_ raw: String) -> Parsed {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let c = URLComponents(string: text), let scheme = c.scheme?.lowercased(), scheme == "https" || scheme == "http",
              let host = c.host?.lowercased() else { return .bad }
        let parts = c.path.split(separator: "/").map(String.init)
        func query(_ n: String) -> String? { c.queryItems?.first { $0.name == n }?.value }
        func valid(_ s: String?, _ pattern: String) -> String? {
            guard let s, s.range(of: "^\(pattern)$", options: .regularExpression) != nil else { return nil }
            return s
        }
        let yt = "[A-Za-z0-9_-]{11}"
        let start = (query("t") ?? query("start")).flatMap(seconds)
        switch host {
        case "youtu.be":
            return valid(parts.first, yt).map { .link(TVLink(provider: .youtube, kind: "watch", id: $0, start: start)) } ?? .bad
        case "youtube.com", "www.youtube.com", "m.youtube.com":
            if parts.first == "watch", let id = valid(query("v"), yt) {
                return .link(TVLink(provider: .youtube, kind: "watch", id: id, start: start))
            }
            if parts.count >= 2, ["shorts", "embed", "live"].contains(parts[0]), let id = valid(parts[1], yt) {
                return .link(TVLink(provider: .youtube, kind: parts[0] == "shorts" ? "shorts" : "watch", id: id, start: start))
            }
            return .bad
        case "instagram.com", "www.instagram.com":
            if parts.first == "share" { return .share }
            if parts.count >= 2, let kind = ["reel": "reel", "reels": "reel", "p": "p", "tv": "tv"][parts[0]],
               let id = valid(parts[1], "[A-Za-z0-9_-]+") {
                return .link(TVLink(provider: .instagram, kind: kind, id: id))
            }
            return .bad
        default: return .bad
        }
    }

    /// „90", „90s", „1m30s", „1h2m3s".
    private static func seconds(_ t: String) -> Int? {
        if let n = Int(t) { return n > 0 ? n : nil }
        var total = 0, digits = ""
        for ch in t {
            if ch.isNumber { digits.append(ch); continue }
            guard let n = Int(digits), let unit = ["h": 3600, "m": 60, "s": 1][ch] else { return nil }
            total += n * unit; digits = ""
        }
        return digits.isEmpty && total > 0 ? total : nil
    }
}

// MARK: - Invented content and the scenes

enum TVDemo {
    static let longName = "Egykezes döntött törzsű kábeles evezés semleges fogással"
    static let shortName = "Fekvenyomás"
    static let note = "A lapocka végig hátrahúzva, a könyök kb. 45 fokban."
    static let watch = TVLink(provider: .youtube, kind: "watch", id: "M7lc1UVf-VE")
    static let watchStart = TVLink(provider: .youtube, kind: "watch", id: "lTu5YGNA7yY", start: 20)
    static let shorts = TVLink(provider: .youtube, kind: "shorts", id: "hWbUlkb5Ms4")
    /// Invented: shows the card and the states only. The real public posts are pasted on the phone.
    static let insta = TVLink(provider: .instagram, kind: "reel", id: "PROBA0000")
    static let wrong = "https://www.tiktok.com/@edzo/video/7301234567890"
    static let share = "https://www.instagram.com/share/reel/PROBA0000"
}

struct TVScene: Identifiable, Hashable {
    enum Kind: Hashable { case card(name: String, video: Bool, onPhoto: Bool = false), sheet, block, phone }
    enum Catalog: Hashable { case ready, loading, failed }
    enum Fault: Hashable { case none, offline, removed, embedOff, generic, slow, saveOther, save403 }

    let id: String, title: String
    var kind: Kind = .sheet
    var video: String? = nil            // "yt" | "ig"
    var draft: String? = nil            // the add / replace field is open with this text
    var removed = false
    var rest: Int? = nil                // seconds left when the sheet opens
    var catalog: Catalog = .ready
    var fault: Fault = .none
    var editable = true
    var linked = true

    var link: TVLink? { video == "yt" ? TVDemo.watch : video == "ig" ? TVDemo.insta : nil }

    static let groups: [(String, [TVScene])] = [
        ("Gyakorlatkártya", [
            TVScene(id: "kartya-hosszu", title: "A: külön gomb, hosszú név", kind: .card(name: TVDemo.longName, video: true)),
            TVScene(id: "kartya-hosszu-b", title: "B: a kép a gomb, hosszú név", kind: .card(name: TVDemo.longName, video: true, onPhoto: true)),
            TVScene(id: "kartya-rovid-b", title: "B: a kép a gomb, rövid név", kind: .card(name: TVDemo.shortName, video: true, onPhoto: true)),
            TVScene(id: "kartya-hosszu-nincs", title: "Hosszú név, nincs videó", kind: .card(name: TVDemo.longName, video: false)),
            TVScene(id: "kartya-rovid", title: "A: külön gomb, rövid név", kind: .card(name: TVDemo.shortName, video: true))]),
        ("Technika lap", [
            TVScene(id: "nincs", title: "Még nincs videó"),
            TVScene(id: "youtube", title: "YouTube-videó", video: "yt"),
            TVScene(id: "instagram", title: "Instagram-videó", video: "ig"),
            TVScene(id: "hozzaadas", title: "Hozzáadás", draft: ""),
            TVScene(id: "csere", title: "Csere", video: "yt", draft: TVDemo.shorts.url.absoluteString),
            TVScene(id: "rossz", title: "Csere, rossz link", video: "yt", draft: TVDemo.wrong),
            TVScene(id: "megosztas", title: "Csere, megosztási link", video: "ig", draft: TVDemo.share),
            TVScene(id: "torolve", title: "Törlés után", video: "yt", removed: true)]),
        ("Pihenő közben", [
            TVScene(id: "piheno", title: "Számol a pihenő", video: "yt", rest: 84),
            TVScene(id: "lejar", title: "Öt másodperc múlva lejár", video: "yt", rest: 5),
            TVScene(id: "lejart", title: "Lejárt a pihenő", video: "yt", rest: 0)]),
        ("Állapotok", [
            TVScene(id: "tolt", title: "Tölt a gyakorlattár", catalog: .loading),
            TVScene(id: "tarhiba", title: "Nem töltött be a gyakorlattár", catalog: .failed),
            TVScene(id: "offline", title: "Nincs net", video: "yt", fault: .offline),
            TVScene(id: "lassu", title: "Lassan tölt", video: "yt", fault: .slow),
            TVScene(id: "eltunt", title: "YouTube: már nem elérhető", video: "yt", fault: .removed),
            TVScene(id: "csakott", title: "YouTube: csak ott nézhető", video: "yt", fault: .embedOff),
            TVScene(id: "lejatszas", title: "YouTube: egyéb hiba", video: "yt", fault: .generic),
            TVScene(id: "menteshiba", title: "A mentés nem sikerül", video: "yt", draft: TVDemo.shorts.url.absoluteString, fault: .saveOther),
            TVScene(id: "nemszabad", title: "A mentés nem engedélyezett", video: "yt", draft: TVDemo.shorts.url.absoluteString, fault: .save403),
            TVScene(id: "olvas", title: "Csak nézhető", video: "yt", editable: false),
            TVScene(id: "nincsid", title: "Nem menthető hozzá videó", linked: false)]),
        ("Blokk", [TVScene(id: "blokk", title: "Napok → Beállítások → Technika", kind: .block)]),
        ("A telefonon", [TVScene(id: "telefon", title: "Lejátszási próba", kind: .phone)]),
    ]
    static func find(_ id: String) -> TVScene? { groups.flatMap(\.1).first { $0.id == id } }
}

// MARK: - The menu

struct TechnikaSpikeRoot: View {
    @State private var path: [TVScene] = []
    @State private var sheet: TVScene?
    @State private var stills = UserDefaults.standard.object(forKey: "tvStills") as? String != "NO"

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Technikavideó").nkFont(32, design: .serif).foregroundStyle(.white)
                    Text("Próbaváltozat. A tartalom kitalált, és innen semmi nem mentődik.")
                        .nkFont(14).foregroundStyle(.white.opacity(0.7)).fixedSize(horizontal: false, vertical: true)
                    Toggle("Bemutató képekkel", isOn: $stills).nkFont(15).foregroundStyle(.white).tint(Hue.mozgas.glow)
                        .padding(14).nkInnerCard()
                    ForEach(TVScene.groups, id: \.0) { group in
                        NKSectionCard(group.0, hue: .mozgas) {
                            VStack(spacing: 0) {
                                ForEach(group.1) { scene in
                                    Button { open(scene) } label: {
                                        HStack {
                                            Text(scene.title).nkFont(15).foregroundStyle(.white.opacity(0.9))
                                                .multilineTextAlignment(.leading)
                                            Spacer(minLength: 8)
                                            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                                                .foregroundStyle(.white.opacity(0.35)).accessibilityHidden(true)
                                        }
                                        .frame(minHeight: 46).contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                .padding(18)
            }
            .background(NK.ground)
            .toolbarVisibility(.hidden, for: .navigationBar)
            .navigationDestination(for: TVScene.self) { scene in
                switch scene.kind {
                case .card(let name, let video, let onPhoto): TVLiftingPage(name: name, video: video, onPhoto: onPhoto, stills: stills)
                case .block: TVBlockPage(stills: stills)
                case .phone: TVPhonePage()
                case .sheet: EmptyView()
                }
            }
        }
        .sheet(item: $sheet) { TVTechnikaSheet(scene: $0, stills: stills).tvSheet() }
        .preferredColorScheme(.dark)
        .task {
            if let id = UserDefaults.standard.string(forKey: "tv"), let scene = TVScene.find(id) { open(scene) }
        }
    }

    private func open(_ scene: TVScene) {
        if scene.kind == .sheet { sheet = scene } else { path = [scene] }
    }
}

private extension View {
    func tvSheet() -> some View {
        presentationDetents([.large])
            .presentationBackground(NK.ground)
            .presentationCornerRadius(34)
            .presentationDragIndicator(.visible)
    }
}

// MARK: - Marks (drawn on the kit's 64-unit grid: no SF Symbol but chevrons and arrows)

/// A frame with a play triangle: the exercise card's button.
struct TVVideoGlyph: View {
    var color: Color = .white, size: CGFloat = 22
    var body: some View {
        Canvas { ctx, s in
            let k = s.width / 64
            let st = StrokeStyle(lineWidth: 5 * k, lineCap: .round, lineJoin: .round)
            ctx.stroke(Path(roundedRect: CGRect(x: 6 * k, y: 12 * k, width: 52 * k, height: 40 * k), cornerRadius: 12 * k),
                       with: .color(color), style: st)
            var p = Path()
            p.move(to: CGPoint(x: 27 * k, y: 23 * k)); p.addLine(to: CGPoint(x: 41 * k, y: 32 * k))
            p.addLine(to: CGPoint(x: 27 * k, y: 41 * k)); p.closeSubpath()
            ctx.fill(p, with: .color(color)); ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: 2 * k, lineJoin: .round))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct TVPlayTriangle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX + r.width * 0.12, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.12, y: r.maxY)); p.closeSubpath()
        return p
    }
}

// MARK: - 1. The lifting card (a copy of the player's head, scales and button; nothing is logged)

struct TVLiftingPage: View {
    let name: String, video: Bool, onPhoto: Bool, stills: Bool
    @State private var kg = 62.5
    @State private var reps = 10
    @State private var rir = 2
    @State private var open = false
    private let hue = Hue.mozgas

    var body: some View {
        ZStack {
            NK.ground.ignoresSafeArea()
            RadialGradient(colors: [hue.glow.opacity(0.22), .clear], center: .top, startRadius: 0, endRadius: 420)
                .ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    VStack(spacing: 18) {
                        head
                        HStack(alignment: .top, spacing: 9) {
                            NKGlyph("book-sage", .white.opacity(0.7), size: 15)
                            Text(TVDemo.note).nkFont(13).foregroundStyle(.white.opacity(0.8))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(12).nkInnerCard()
                    }
                    .workoutCard()
                    VStack(spacing: 10) {
                        HStack(spacing: 10) {
                            NKScale(label: "Súly · kg", value: kg, step: 0.5, range: 0...300, hue: hue, tag: "TERV", plan: 62.5,
                                    format: { nkKg($0).replacingOccurrences(of: " kg", with: "") }, onChange: { kg = $0 })
                            NKScale(label: "Ismétlés", value: Double(reps), step: 1, range: 1...60, hue: hue, tag: "TERV", plan: 10,
                                    format: { "\(Int($0))" }, onChange: { reps = Int($0) })
                        }
                        NKInlineStepper(label: "Tartalék · ismétlés", value: "\(rir)", hue: hue,
                                        onDown: { rir = max(0, rir - 1) }, onUp: { rir = min(5, rir + 1) })
                    }
                    Text("Kész · a terv szerint").nkFont(16, .semibold).foregroundStyle(NK.ground)
                        .frame(maxWidth: .infinity, minHeight: 56).background(Capsule().fill(hue.glow))
                }
                .padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 40)
            }
        }
        .sheet(isPresented: $open) {
            TVTechnikaSheet(scene: TVScene(id: "kartyarol", title: "", video: "yt"), stills: stills, name: name).tvSheet()
        }
    }

    private var head: some View {
        HStack(alignment: .top, spacing: 13) {
            if video && onPhoto {
                // B: the 58 pt photo is the button, with a small badge; the name keeps its whole width.
                Button { open = true } label: {
                    NKRemoteThumb(nil, size: 58)
                        .overlay(alignment: .bottomTrailing) {
                            TVPlayTriangle().fill(NK.ground).frame(width: 9, height: 10).padding(.leading, 2)
                                .frame(width: 24, height: 24).background(Circle().fill(.white))
                                .offset(x: 5, y: 5)
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Technikavideó megnyitása")
            } else {
                NKRemoteThumb(nil, size: 58)
            }
            Text(name).nkFont(26, design: .serif).foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if video && !onPhoto {
                Button { open = true } label: {
                    TVVideoGlyph(color: .white, size: 22)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(.white.opacity(0.10)).overlay(Circle().stroke(.white.opacity(0.18))))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Technikavideó megnyitása")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 2–4. The Technika sheet

struct TVTechnikaSheet: View {
    let scene: TVScene
    let stills: Bool
    var name = TVDemo.shortName
    var isBlock = false
    /// The phone check: the real link, the Instagram switch and the event log.
    var probe: TVLink? = nil
    var onBack: (() -> Void)? = nil

    private enum Playing { case off, sheet }
    private enum Trouble { case removed, embedOff, generic }

    @State private var link: TVLink?
    @State private var removedLink: TVLink?
    @State private var editing = false
    @State private var draft = ""
    @State private var problem: String?
    @State private var saving = false
    @State private var playing = Playing.off
    @State private var ready = false
    @State private var slow = false
    @State private var offline = false
    @State private var login = false
    @State private var trouble: Trouble?
    @State private var attempt = 0
    @State private var instaHeight: CGFloat = 620
    @State private var restEnds: Date?
    @State private var catalog = TVScene.Catalog.ready
    @State private var safari = false
    @State private var fullScreen = false
    @State private var log: [String] = []
    @State private var appeared = false
    @State private var scroll = UserDefaults.standard.double(forKey: "tvY")

    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let hue = Hue.mozgas

    var body: some View {
        NKSheetFrame(hue: hue, eyebrow: name, title: "Technika") {
            VStack(alignment: .leading, spacing: 30) {
                if let onBack {
                    Button(action: onBack) {
                        HStack(spacing: 6) {
                            Image(systemName: "chevron.left").font(.system(size: 13, weight: .semibold)).accessibilityHidden(true)
                            Text("Beállítások").nkFont(15, .medium)
                        }
                        .foregroundStyle(.white.opacity(0.85)).frame(minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                if let restEnds { TVRestLine(ends: restEnds, hue: hue) }
                videoPart
                if stills {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) { still("Kiinduló"); still("Végpont") }
                        Text("A képek a gyakorlattárból jönnek.").nkFont(12).foregroundStyle(.white.opacity(0.5))
                    }
                }
                if !isBlock && probe == nil {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("JEGYZET").nkFont(10, .medium, design: .monospaced).tracking(1.2).foregroundStyle(.white.opacity(0.5))
                        Text(TVDemo.note).nkFont(15).foregroundStyle(.white.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14).nkInnerCard()
                }
                if probe != nil { probeLog }
            }
        }
        .environment(\.nkInitialScrollY, scroll)
        .onAppear(perform: start)
        .fullScreenCover(isPresented: $safari) {
            if let link { TVSafari(url: link.url).ignoresSafeArea() }
        }
    }

    private func start() {
        guard !appeared else { return }
        appeared = true
        catalog = scene.catalog
        restEnds = scene.rest.map { Date().addingTimeInterval(Double($0)) }
        link = probe ?? scene.link
        if scene.removed { removedLink = link; link = nil }
        if let d = scene.draft { draft = d; editing = true; if !d.isEmpty, case .link = TVLink.parse(d) {} else if !d.isEmpty { check() } }
        if scene.fault != .none, scene.fault != .saveOther, scene.fault != .save403 { play() }
        if scene.fault == .saveOther || scene.fault == .save403 { save() }
        note("lap megnyitva, webnézet nincs")
    }

    private func animate(_ change: () -> Void) { withAnimation(reduceMotion ? nil : .snappy(duration: 0.25), change) }

    // MARK: The video and its actions

    @ViewBuilder private var videoPart: some View {
        if !scene.linked {
            quiet("Ehhez a gyakorlathoz nem menthető videó.")
        } else if let link {
            VStack(alignment: .leading, spacing: 14) {
                if probe?.provider == .instagram { instaSwitch }
                stage(link)
                if link.provider == .instagram, playing == .sheet {
                    Text("Ha nem indul el, nyisd meg kint.").nkFont(13).foregroundStyle(.white.opacity(0.75))
                }
                if editing {
                    pill("Megnyitás kint", arrow: true) { openURL(link.url) }   // always there for a saved link (§5.4)
                    editor
                } else { actions(link) }
            }
            .workoutCard(.hero, h: 10, v: 14, hue: hue)
        } else {
            switch catalog {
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
                    pill("Újra") { retryCatalog() }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16).nkInnerCard()
            case .ready:
                empty
            }
        }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let removedLink {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Töröltem a videót").nkFont(17, .medium).foregroundStyle(.white)
                    pill("Visszavonom") { animate { link = removedLink; self.removedLink = nil } }
                }
                .accessibilityElement(children: .contain)
            } else if !editing {
                VStack(alignment: .leading, spacing: 10) {
                    TVVideoGlyph(color: hue.glow, size: 40)
                    Text("Még nincs technikavideó").nkFont(22, design: .serif).foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if editing { editor } else if scene.editable {
                primary("Videó hozzáadása") { animate { draft = ""; problem = nil; editing = true } }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .workoutCard(.hero, h: 10, v: 14, hue: hue)
    }

    /// Our own card until a tap; then the player, or why it can't play.
    @ViewBuilder private func stage(_ link: TVLink) -> some View {
        if let trouble {
            let offerRetry = trouble == .generic
            message(trouble == .removed ? "Ez a videó már nem elérhető, vagy privát."
                    : trouble == .embedOff ? "Ezt a videót csak a YouTube-on lehet megnézni."
                    : "Nem sikerült lejátszani.", retry: offerRetry)
        } else if offline {
            message("A videóhoz internet kell.", retry: true)
        } else if login {
            message("Az Instagram bejelentkezést kér. Itt nem lehet belépni, nyisd meg kint.", retry: false)
        } else if playing == .sheet {
            VStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.black)
                    if scene.fault == .slow, probe == nil {
                        EmptyView()     // the slow scene never loads anything
                    } else {
                        TVWebPlayer(link: link, onEvent: handle)
                            .id(attempt)
                            .clipShape(RoundedRectangle(cornerRadius: link.provider == .youtube ? 0 : 20, style: .continuous))
                    }
                    // Until the player is ready there is nothing of it to cover; afterwards nothing is ever over it.
                    if !ready {
                        ProgressView().tint(.white).accessibilityLabel("Tölt a videó")
                    }
                }
                .frame(height: stageHeight(link))
                if slow && !ready {
                    HStack(spacing: 10) {
                        Text("Lassan töltődik").nkFont(14).foregroundStyle(.white.opacity(0.8))
                        Spacer(minLength: 0)
                        pill("Újra") { play() }
                    }
                }
            }
            .task(id: attempt) {
                try? await Task.sleep(for: .seconds(scene.fault == .slow ? 1 : 10))
                if !Task.isCancelled, !ready { slow = true; note("10 mp alatt nem készült el") }
            }
        } else {
            poster(link)
        }
    }

    private func stageHeight(_ link: TVLink) -> CGFloat {
        if link.provider == .instagram { return instaHeight }
        return link.kind == "shorts" ? 520 : 210
    }

    private func poster(_ link: TVLink) -> some View {
        Button { if fullScreen && link.provider == .instagram { safari = true; note("külön ablak megnyitva") } else { play() } } label: {
            ZStack(alignment: .bottomLeading) {
                PaintedLandscape(hue: hue).opacity(0.55)
                LinearGradient(colors: [NK.ground.opacity(0.15), NK.ground.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 10) {
                    Spacer(minLength: 0)
                    TVPlayTriangle().fill(NK.ground).frame(width: 20, height: 22).padding(.leading, 3)
                        .frame(width: 64, height: 64).background(Circle().fill(.white))
                        .frame(maxWidth: .infinity)
                    Spacer(minLength: 0)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(link.provider.name)-videó").nkFont(20, design: .serif).foregroundStyle(.white)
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
            TVVideoGlyph(color: .white.opacity(0.6), size: 30)
            Text(text).nkFont(17, .medium).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
            if retry { pill("Újra") { play() } }
        }
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .leading)
        .padding(16).nkInnerCard()
    }

    /// Three quiet capsules in a row; a column when the words no longer fit.
    private func actions(_ link: TVLink) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { actionButtons(link) }
            VStack(alignment: .leading, spacing: 8) { actionButtons(link) }
        }
    }

    @ViewBuilder private func actionButtons(_ link: TVLink) -> some View {
        pill("Megnyitás kint", arrow: true) { note("megnyitás kint"); openURL(link.url) }
        if scene.editable && probe == nil {
            pill("Csere") { animate { draft = ""; problem = nil; editing = true } }
            pill("Törlés") { remove() }
        }
    }

    // MARK: Add / replace

    private var editor: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(link == nil ? "Új videó" : "Másik videó").nkFont(17, .medium).foregroundStyle(.white)
            TextField("", text: $draft, prompt: Text("YouTube- vagy Instagram-link").foregroundStyle(.white.opacity(0.45)), axis: .vertical)
                .lineLimit(1...3)
                .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                .nkFont(15).foregroundStyle(.white)
                .padding(14).nkInnerCard()
                .accessibilityLabel("A videó linkje")
                .onChange(of: draft) { if !saving { problem = nil } }
            PasteButton(payloadType: String.self) { values in
                if let text = values.first { Task { @MainActor in draft = text; problem = nil } }
            }
            .buttonBorderShape(.capsule).tint(.white.opacity(0.16))
            if let problem {
                Text(problem).nkFont(14, .medium).foregroundStyle(NK.under)
                    .fixedSize(horizontal: false, vertical: true)
            }
            NKCardActions(primary: NKCardAction(saving ? "Mentem" : "Mentés", enabled: !saving && !draft.isEmpty) { save() },
                          quiet: [NKCardAction("Mégse", enabled: !saving) { animate { editing = false; problem = nil } }])
        }
        .disabled(saving)
    }

    /// The sentence under the field; nil for a link we know.
    @discardableResult private func check() -> TVLink? {
        switch TVLink.parse(draft) {
        case .link(let l): problem = nil; return l
        case .share: problem = "Ez megosztási link. Nyisd meg, és onnan másold ki a bejegyzés linkjét."; return nil
        case .bad: problem = "Ez nem YouTube- vagy Instagram-videó linkje."; return nil
        }
    }

    private func save() {
        guard !saving, let new = check() else { return }
        saving = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.8))      // pretends to be the server; nothing is sent
            saving = false
            switch scene.fault {
            case .saveOther: problem = "Nem tudtam elmenteni. Próbáld újra."
            case .save403: problem = "Ennek a gyakorlatnak a videóját nem módosíthatod."
            case .offline: problem = "A mentéshez internet kell."
            default:
                stop()
                animate { link = new; removedLink = nil; editing = false }
            }
        }
    }

    private func remove() {
        stop()
        animate { removedLink = link; link = nil }
    }

    private func retryCatalog() {
        catalog = .loading
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            catalog = .ready
        }
    }

    // MARK: Playback

    private func play() {
        ready = false; slow = false; offline = false; login = false; trouble = nil
        if probe == nil {
            switch scene.fault {
            case .offline: offline = true; return
            case .removed: trouble = .removed; return
            case .embedOff: trouble = .embedOff; return
            case .generic: trouble = .generic; return
            default: break
            }
        }
        attempt += 1
        note("lejátszás kérve")
        playing = .sheet
    }

    private func stop() {
        playing = .off; ready = false; slow = false; offline = false; login = false; trouble = nil
    }

    private func handle(_ event: TVWebEvent) {
        switch event {
        case .ready: ready = true; note("a lejátszó betöltött")
        case .state(let s): note("YouTube állapot: \(s)")
        case .error(let code):
            note("YouTube hiba: \(code)")
            playing = .off
            trouble = code == 100 ? .removed : (code == 101 || code == 150) ? .embedOff : .generic
        case .height(let h): instaHeight = min(max(h, 300), 1100); note("Instagram magasság: \(Int(h))")
        case .offline: note("nincs net"); playing = .off; offline = true
        case .login(let path): note("bejelentkezés letiltva: \(path)"); playing = .off; login = true
        case .outside(let url): note("kifelé vezető link: \(url.host ?? "")"); openURL(url)
        case .blocked(let what): note("letiltva: \(what)")
        case .failed(let what): note("hiba: \(what)"); playing = .off; trouble = .generic
        }
    }

    // MARK: The phone check's own parts (not part of the design)

    private var instaSwitch: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("CSAK A PRÓBÁHOZ").nkFont(10, .medium, design: .monospaced).tracking(1.2).foregroundStyle(.white.opacity(0.5))
            Picker("Hol játssza le", selection: $fullScreen) {
                Text("A lapon").tag(false)
                Text("Külön ablakban").tag(true)
            }
            .pickerStyle(.segmented)
            .onChange(of: fullScreen) { stop() }
        }
    }

    private var probeLog: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("CSAK A PRÓBÁHOZ · MI TÖRTÉNT").nkFont(10, .medium, design: .monospaced).tracking(1.2)
                .foregroundStyle(.white.opacity(0.5))
            ForEach(Array(log.suffix(14).enumerated()), id: \.offset) { _, line in
                Text(line).nkFont(12, design: .monospaced).foregroundStyle(.white.opacity(0.75))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14).nkInnerCard()
    }

    private func note(_ text: String) {
        guard probe != nil else { return }
        log.append("\(Date().formatted(.dateTime.hour().minute().second()))  \(text)")
    }

    // MARK: Small parts

    private func still(_ label: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            NKRemoteBanner(nil, hue: hue, height: 128)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            Text(label.uppercased()).nkFont(9, .medium, design: .monospaced).tracking(1.1)
                .foregroundStyle(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bemutató kép: \(label)")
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

/// „Pihenő 1:24" from an end time, so it is right whatever happened in between. Never over the player.
struct TVRestLine: View {
    let ends: Date, hue: Hue
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = max(0, Int(ends.timeIntervalSince(context.date).rounded(.up)))
            HStack(spacing: 10) {
                PlanMark(.timer, color: hue.glow, size: 20).accessibilityHidden(true)
                if left > 0 {
                    let word = Text("Pihenő").nkFont(15, .medium).foregroundStyle(.white).fixedSize()
                    let time = Text("\(left / 60):" + String(format: "%02d", left % 60))
                        .nkFont(20, .medium, design: .monospaced).foregroundStyle(.white).fixedSize()
                    // One line while it fits; at the largest text the time goes under the word.
                    ViewThatFits(in: .horizontal) {
                        HStack { word; Spacer(minLength: 8); time }
                        VStack(alignment: .leading, spacing: 0) { word; time }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else {
                    Text("Lejárt a pihenő").nkFont(15, .semibold).foregroundStyle(.white)
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(hue.glow.opacity(left > 0 ? 0.14 : 0.30))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(hue.glow.opacity(0.35))))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(left > 0 ? "Pihenő, \(left / 60) perc \(left % 60) másodperc van hátra" : "Lejárt a pihenő")
        }
    }
}

// MARK: - 5. The block (a copy of the day's row and its settings sheet)

struct TVBlockPage: View {
    let stills: Bool
    private enum Sheet: String, Identifiable { case settings, technika; var id: String { "block" } }
    @State private var sheet: Sheet?
    @State private var repMin = 8
    @State private var repMax = 12

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Hétfő").nkFont(30, design: .serif).foregroundStyle(.white)
                if repMin != 8 || repMax != 12 {
                    Text("Nem mentett változás").nkFont(13, .medium).foregroundStyle(planHue.glow)
                }
                Button { sheet = .settings } label: {
                    HStack(spacing: 12) {
                        NKRemoteThumb(nil, size: 48)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(TVDemo.shortName).nkFont(17, .medium).foregroundStyle(.white)
                            Text("3 sorozat · \(repMin)–\(repMax) ismétlés").nkFont(13).foregroundStyle(.white.opacity(0.6))
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.4)).accessibilityHidden(true)
                    }
                    .padding(14).nkGlass(24)
                }
                .buttonStyle(.plain)
            }
            .padding(18)
        }
        .background(NK.ground)
        .task { if UserDefaults.standard.string(forKey: "tvBlokk") == "lap" { sheet = .settings } }
        .sheet(item: $sheet) { which in
            // One sheet whose content switches, so nothing is stacked on the settings.
            Group {
                if which == .settings { settings } else {
                    TVTechnikaSheet(scene: TVScene(id: "blokk-lap", title: "", video: "yt"), stills: stills, isBlock: true,
                                    onBack: { sheet = .settings })
                }
            }
            .tvSheet()
        }
    }

    private var settings: some View {
        NKSheetFrame(hue: planHue, eyebrow: TVDemo.shortName, title: "Beállítások") {
            NKSectionCard("Ismétlés sorozatonként", hue: planHue) {
                HStack(spacing: 10) {
                    DayEditStepper(text: "\(repMin)", label: "Legkevesebb ismétlés",
                                   down: { repMin = max(1, repMin - 1) }, up: { repMin = min(repMax, repMin + 1) })
                    Text("–").nkFont(20, .medium).foregroundStyle(.white.opacity(0.5))
                    DayEditStepper(text: "\(repMax)", label: "Legtöbb ismétlés",
                                   down: { repMax = max(repMin, repMax - 1) }, up: { repMax = min(30, repMax + 1) })
                }
                .padding(.bottom, 4)
            }
            NKSectionCard("Technika", hue: planHue) {
                Button { sheet = .technika } label: {
                    HStack(spacing: 12) {
                        TVVideoGlyph(color: planHue.glow, size: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Videó és képek").nkFont(16, .medium).foregroundStyle(.white)
                            Text("YouTube-videó").nkFont(13).foregroundStyle(.white.opacity(0.6))
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.4)).accessibilityHidden(true)
                    }
                    .frame(minHeight: 48).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Text("A videó rögtön mentődik, a terv mentésétől függetlenül.")
                .nkFont(12).foregroundStyle(.white.opacity(0.55)).fixedSize(horizontal: false, vertical: true)
            Button { sheet = nil } label: {
                Text("Kész").nkFont(16, .semibold).foregroundStyle(NK.ground)
                    .frame(maxWidth: .infinity, minHeight: 54).background(Capsule().fill(.white))
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - The phone check

struct TVPhonePage: View {
    private struct Probe: Identifiable { let id = UUID(); let link: TVLink, rest: Int? }
    @State private var probe: Probe?
    @State private var pasted = ""
    @State private var rest = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Lejátszási próba").nkFont(30, design: .serif).foregroundStyle(.white)
                Text("Nyilvános próbavideók. Addig semmi nem töltődik be, amíg el nem indítod.")
                    .nkFont(14).foregroundStyle(.white.opacity(0.7)).fixedSize(horizontal: false, vertical: true)
                Toggle("Közben menjen egy 30 mp-es pihenő", isOn: $rest).nkFont(15).foregroundStyle(.white)
                    .tint(Hue.mozgas.glow).padding(14).nkInnerCard()
                NKSectionCard("YouTube", hue: .mozgas) {
                    VStack(spacing: 0) {
                        row("Rendes videó", TVDemo.watch)
                        row("Videó 20 mp-től", TVDemo.watchStart)
                        row("Shorts", TVDemo.shorts)
                    }
                }
                NKSectionCard("Bemásolt link", hue: .mozgas) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Az Instagramban egy nyilvános videónál: megosztás, majd link másolása. Utána illeszd be itt.")
                            .nkFont(14).foregroundStyle(.white.opacity(0.75)).fixedSize(horizontal: false, vertical: true)
                        PasteButton(payloadType: String.self) { values in
                            if let text = values.first { Task { @MainActor in pasted = text } }
                        }
                        .buttonBorderShape(.capsule).tint(.white.opacity(0.16))
                        if !pasted.isEmpty {
                            // The whole pasted text: this is what tells us which form Instagram's copy gives.
                            Text(pasted).nkFont(12, design: .monospaced).foregroundStyle(.white.opacity(0.8))
                                .textSelection(.enabled).padding(12).frame(maxWidth: .infinity, alignment: .leading).nkInnerCard()
                            switch TVLink.parse(pasted) {
                            case .link(let l): row("Megnyitás: \(l.provider.name) (\(l.kind))", l)
                            case .share: verdict("Ez megosztási link. Nyisd meg, és onnan másold ki a bejegyzés linkjét.")
                            case .bad: verdict("Ez nem YouTube- vagy Instagram-videó linkje.")
                            }
                        }
                    }
                }
            }
            .padding(18)
        }
        .background(NK.ground)
        .sheet(item: $probe) {
            TVTechnikaSheet(scene: TVScene(id: "proba", title: "", rest: $0.rest), stills: false,
                            name: "Próbavideó", probe: $0.link).tvSheet()
        }
    }

    private func row(_ title: String, _ link: TVLink) -> some View {
        Button { probe = Probe(link: link, rest: rest ? 30 : nil) } label: {
            HStack {
                Text(title).nkFont(15).foregroundStyle(.white.opacity(0.9))
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.35)).accessibilityHidden(true)
            }
            .frame(minHeight: 46).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func verdict(_ text: String) -> some View {
        Text(text).nkFont(14, .medium).foregroundStyle(NK.under).fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - The web players (spec §5.4)

enum TVWebEvent {
    case ready, state(Int), error(Int), height(CGFloat), offline
    case login(String), outside(URL), blocked(String), failed(String)
}

struct TVWebPlayer: UIViewRepresentable {
    let link: TVLink
    let onEvent: (TVWebEvent) -> Void

    /// How the page names the app to YouTube: an https origin built from the bundle id (no such site is contacted).
    private static let origin = "https://io.mrkuhne.boop"

    func makeCoordinator() -> Coordinator { Coordinator(onEvent) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []    // the tap was on our own card; YouTube starts muted
        // A fresh, empty store every time: no login can be carried in or kept, so this really is „without a login".
        config.websiteDataStore = .nonPersistent()
        config.userContentController.add(context.coordinator, name: "boop")
        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .black
        web.scrollView.backgroundColor = .black
        web.scrollView.isScrollEnabled = link.provider == .instagram
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        web.loadHTMLString(link.provider == .youtube ? youtube : instagram, baseURL: URL(string: Self.origin))
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) { context.coordinator.onEvent = onEvent }

    /// Closing, replacing or removing: the sound stops and the page is let go.
    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) {
        web.stopLoading()
        web.navigationDelegate = nil
        web.uiDelegate = nil
        web.configuration.userContentController.removeScriptMessageHandler(forName: "boop")
        web.loadHTMLString("", baseURL: nil)
    }

    private static let head = """
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="referrer" content="strict-origin-when-cross-origin">
    <style>html,body{margin:0;background:#000;height:100%}iframe{border:0;width:100%;height:100%;display:block}</style>
    <script>function say(o){window.webkit.messageHandlers.boop.postMessage(o)}</script>
    """

    private var youtube: String { """
    <!doctype html><html><head>\(Self.head)</head><body><div id="p"></div>
    <script>
    function onYouTubeIframeAPIReady(){ new YT.Player('p',{width:'100%',height:'100%',videoId:'\(link.id)',
      playerVars:{playsinline:1,mute:1,autoplay:1,rel:0,start:\(link.start ?? 0),origin:'\(Self.origin)'},
      events:{onReady:function(e){e.target.mute();e.target.playVideo();say({ready:1})},
              onStateChange:function(e){say({state:e.data})}, onError:function(e){say({error:e.data})}}}) }
    </script>
    <script src="https://www.youtube.com/iframe_api" onerror="say({offline:1})"></script></body></html>
    """ }

    private var instagram: String { """
    <!doctype html><html><head>\(Self.head)</head><body>
    <iframe src="https://www.instagram.com/\(link.kind)/\(link.id)/embed/" allowfullscreen
      allow="autoplay; encrypted-media; fullscreen" onload="say({ready:1})"></iframe>
    <script>window.addEventListener('message',function(e){
      if(e.origin!=='https://www.instagram.com')return;
      try{var d=typeof e.data==='string'?JSON.parse(e.data):e.data;
          if(d&&d.type==='MEASURE'&&d.details&&d.details.height)say({height:d.details.height})}catch(x){} })</script>
    </body></html>
    """ }

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
        var onEvent: (TVWebEvent) -> Void
        private var loadedOwnPage = false
        init(_ onEvent: @escaping (TVWebEvent) -> Void) { self.onEvent = onEvent }

        func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
            // Only our own page talks to us; the sites' frames may not.
            guard message.frameInfo.isMainFrame, let d = message.body as? [String: Any] else { return }
            if d["ready"] != nil { onEvent(.ready) }
            if let s = d["state"] as? Int { onEvent(.state(s)) }
            if let e = d["error"] as? Int { onEvent(.error(e)) }
            if let h = d["height"] as? Double { onEvent(.height(h)) }
            if d["offline"] != nil { onEvent(.offline) }
        }

        func webView(_ web: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
            guard let url = action.request.url else { return .cancel }
            if Self.isLogin(url) { onEvent(.login(url.path)); return .cancel }
            if action.targetFrame == nil { return .allow }          // a new window: decided in `createWebViewWith`
            if action.targetFrame?.isMainFrame == true {
                if !loadedOwnPage { loadedOwnPage = true; return .allow }
                leave(url, tapped: action.navigationType == .linkActivated)
                return .cancel
            }
            if action.navigationType == .linkActivated { leave(url, tapped: true); return .cancel }
            return .allow
        }

        func webView(_ web: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            // WebKit blocks script-opened windows without a touch (`javaScriptCanOpenWindowsAutomatically` is off).
            if let url = action.request.url {
                if Self.isLogin(url) { onEvent(.login(url.path)) } else { leave(url, tapped: true) }
            }
            return nil
        }

        func webView(_ web: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError error: Error) {
            onEvent(.failed(error.localizedDescription))
        }

        func webViewWebContentProcessDidTerminate(_ web: WKWebView) { onEvent(.failed("a webnézet leállt")) }

        private func leave(_ url: URL, tapped: Bool) {
            if tapped, url.scheme == "https" { onEvent(.outside(url)) } else { onEvent(.blocked(url.host ?? url.scheme ?? "?")) }
        }

        /// Instagram's and Google's sign-in pages, in any frame.
        static func isLogin(_ url: URL) -> Bool {
            let host = url.host?.lowercased() ?? "", path = url.path.lowercased()
            if host == "accounts.google.com" { return true }
            let meta = ["instagram.com", "facebook.com"].contains { host == $0 || host.hasSuffix("." + $0) }
            return meta && (path.hasPrefix("/accounts/") || path.hasPrefix("/login") || path.hasPrefix("/challenge"))
        }
    }
}

/// The fallback way for Instagram: Apple's in-app browser. Boop can't see into it.
struct TVSafari: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController { SFSafariViewController(url: url) }
    func updateUIViewController(_ c: SFSafariViewController, context: Context) {}
}
