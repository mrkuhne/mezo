import SwiftUI
import BoopCore
import BoopDesign

/// **The account and settings sheet in Porcelán** (Átépítés 1 · Keret, `mezo-r36n9.421.10`): who is signed in, „Mit
/// tud rólam Atlas", the noticed movement's switch and sign-out with its confirmation. Settings has
/// no main page, so it wears no area hue (`kanon.md` §9): clear glass on the shared ground, the action colour only.
struct PAccountSheet: View {
    let me: Me
    @Environment(Session.self) private var session
    @Environment(TudasStore.self) private var tudas: TudasStore?
    @Environment(\.dismiss) private var dismiss
    /// „Mozgást észleltem" on Ma (mezo-r36n9.547); off = Atlas never asks.
    @AppStorage(MovementNotifier.switchKey) private var noticeMovement = true
    @State private var askingSignOut = false
    @State private var tudasOpen = false
    @State private var replayOpen = false
    #if DEBUG
    /// THROWAWAY spike (mezo-r36n9.607.1): the Párom row where the build will put it.
    @State private var paromSetup = false
    #endif
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The first run again, on invented data, nothing saved (Átépítés 30 · Belépés és indulás, `mezo-r36n9.421.18`).
    static let replayRowTitle = "Indulás megnézése"

    var body: some View {
        PCSheetPage("A fiókod", scene: "profil", onClose: { dismiss() }) {
            who
            if tudas != nil {
                PCTray {
                    Button { tudasOpen = true } label: {
                        PCShelfRow(symbol: "brain", title: "Mit tud rólam Atlas", line: "Amit megjegyeztem rólad, és hol használom", opens: true)
                    }
                    .buttonStyle(PCPress())
                }
            }
            #if DEBUG
            PCTray {
                Button { paromSetup = true } label: {
                    PCShelfRow(symbol: "heart.circle.fill", title: "Párom", line: "Naponta egy ötlet, a párod ciklusához igazítva", opens: true)
                }
                .buttonStyle(PCPress())
            }
            #endif
            PCTray {
                Button { replayOpen = true } label: {
                    PCShelfRow(symbol: "sunrise", title: Self.replayRowTitle, line: "Az első lépések újra, kitalált adatokkal. Semmi nem mentődik.", opens: true)
                }
                .buttonStyle(PCPress())
            }
            PCTray {
                PCSwitchRow("Mozgás észlelése",
                            line: "Rákérdezek arra a mozgásodra, amit nem rögzítettél, értesítésben is.",
                            symbol: "figure.walk", isOn: $noticeMovement)
            }
            HStack {
                Spacer()
                PCSecondaryButton("Kijelentkezés", destructive: true) { askingSignOut = true }
                Spacer()
            }
            .padding(.top, 6)
        }
        .confirmationDialog("Kijelentkezel?", isPresented: $askingSignOut, titleVisibility: .visible) {
            PCSystemButton("Kijelentkezem", role: .destructive) { session.signOut() }
            PCSystemButton("Mégse", role: .cancel) {}
        }
        .fullScreenCover(isPresented: $tudasOpen) { TudasScreen() }
        .fullScreenCover(isPresented: $replayOpen) { PIndulasReplay(name: me.name) { replayOpen = false } }
        #if DEBUG
        .fullScreenCover(isPresented: $paromSetup) {
            PSSetup(start: 0, onClose: { paromSetup = false },
                    onDone: { UserDefaults.standard.set(true, forKey: "paromMa"); paromSetup = false; dismiss() })
        }
        #endif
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
}
