import SwiftUI
import BoopCore
import BoopDesign

/// **The account and settings sheet in Porcelán** (Átépítés 1 · Keret, `mezo-r36n9.421.10`): `AccountSheet`'s rows,
/// unchanged in what they do — who is signed in, „Mit tud rólam Atlas" (the old Tudás screen, until its own run), the
/// look (Sötét · Világos · Rendszer szerint), the „Új kinézet" switch, and sign-out with its confirmation. Settings has
/// no main page, so it wears no area hue (`kanon.md` §9): white tiles on the shared ground, the action colour only.
struct PAccountSheet: View {
    let me: Me
    @Environment(Session.self) private var session
    @Environment(TudasStore.self) private var tudas: TudasStore?
    @Environment(\.dismiss) private var dismiss
    @AppStorage(VKAppearance.storageKey) private var appearance = VKAppearance.fallback.rawValue
    @AppStorage(PCLook.key) private var newLook = false
    @State private var askingSignOut = false
    @State private var tudasOpen = false
    @State private var replayOpen = false
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The first run again, on invented data, nothing saved (Átépítés 30 · Belépés és indulás, `mezo-r36n9.421.18`).
    static let replayRowTitle = "Indulás megnézése"

    private var current: VKAppearance { VKAppearance(rawValue: appearance) ?? .fallback }

    var body: some View {
        PCSheetPage("A fiókod", scene: "profil", onClose: { dismiss() }) {
            who
            if tudas != nil {
                PCTray {
                    Button { tudasOpen = true } label: {
                        PCShelfRow(symbol: "brain", title: "Mit tud rólam Atlas", line: "Amit megjegyeztem rólad, és hol használom", opens: true)
                    }
                    .buttonStyle(PCPress(tick: false))
                }
            }
            if newLook {
                PCTray {
                    Button { replayOpen = true } label: {
                        PCShelfRow(symbol: "sunrise", title: Self.replayRowTitle, line: "Az első lépések újra, kitalált adatokkal. Semmi nem mentődik.", opens: true)
                    }
                    .buttonStyle(PCPress(tick: false))
                }
            }
            VStack(alignment: .leading, spacing: 12) {
                PCGroupHead("Kinézet")
                PCChoiceTiles(VKAppearance.allCases, selected: current, name: \.label, hint: Self.hint,
                              onPick: { appearance = $0.rawValue }) { option in
                    AppearanceMiniPage(option: option)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                PCSheetNote(Self.footnote(current))
            }
            PCTray {
                PCSwitchRow("Új kinézet",
                            line: newLook ? "Az új arculat látszik. Ami még nincs átépítve, a régi alakjában nyílik."
                                          : "Az Atlas készülő új arculata. Bármikor visszakapcsolhatod.",
                            hint: "Az Atlas új arculata. Kikapcsolva minden a megszokott.",
                            isOn: Binding(get: { newLook }, set: { PCLook.set($0) }))
            }
            HStack {
                Spacer()
                PCSecondaryButton("Kijelentkezés", destructive: true) { askingSignOut = true }
                Spacer()
            }
            .padding(.top, 6)
        }
        .confirmationDialog("Kijelentkezel?", isPresented: $askingSignOut, titleVisibility: .visible) {
            Button("Kijelentkezem", role: .destructive) { session.signOut() }
            Button("Mégse", role: .cancel) {}
        }
        .fullScreenCover(isPresented: $tudasOpen) { TudasScreen() }
        .fullScreenCover(isPresented: $replayOpen) { PIndulasReplay(name: me.name) { replayOpen = false } }
    }

    /// Who is signed in: read, never tapped, so it is pressed in.
    private var who: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                                  : AnyLayout(HStackLayout(spacing: 14))
        return PCWell(padding: PC.tilePadding) {
            layout {
                Text(String(me.name.prefix(1))).font(PCFont.display(24, .semibold, relativeTo: .title2)).foregroundStyle(PC.ink)
                    .frame(width: 54, height: 54)
                    .background { PCRaised(radius: 27) }
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(me.name).font(PCFont.tile).foregroundStyle(PC.ink)
                    Text(me.email).font(PCFont.body).foregroundStyle(PC.ink2)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
        }
    }

    static func footnote(_ a: VKAppearance) -> String {
        switch a {
        case .dark: "Az app mindig sötét."
        case .light: "Az app mindig világos."
        case .system: "Követi a telefonod beállítását: ha a telefon este sötétre vált, az app is."
        }
    }

    static func hint(_ a: VKAppearance) -> String? {
        switch a {
        case .dark: "Az app mindig sötét."
        case .light: "Az app mindig világos."
        case .system: "Követi a telefonod beállítását."
        }
    }
}
