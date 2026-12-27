import SwiftUI
import BoopCore
import BoopDesign

/// Nap's row for Health + calendar: "Kössük össze…" until connected, then the last arrivals.
/// The flow itself is presented by the page (`connectCover`): presentations attached inside the
/// tab page's scroll content do not present.
struct ConnectCard: View {
    let link: HealthLink
    let onConnect: () -> Void

    var body: some View {
        Group {
            if PorcelanLook.on {
                PConnectRow(link: link, onConnect: onConnect)
            } else if link.connected {
                Button { Task { await link.syncNow() } } label: {
                    VKTagRow(icon: "heart.fill", hue: VK.worse, title: "Beérkezett adatok", tags: tags)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Most frissítem")
            } else {
                Button(action: onConnect) {
                    VKTagRow(icon: "heart.fill", hue: VK.worse, title: "Kössük össze az Egészséget és a naptárat",
                             tags: [VKTag("alvás, mozgás, naptár")], chevron: true)
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// Two chips at most: the counts, then one status (refreshing › failed › calendar refused › last refresh).
    private var tags: [VKTag] { Self.tags(link) }
    @MainActor static func tags(_ link: HealthLink) -> [VKTag] {
        if !link.connected { return [VKTag("alvás, mozgás, naptár")] }
        var out: [VKTag] = []
        if let last = link.sync.totals ?? link.sync.lastSummary {    // everything synced so far (mezo-r36n9.5)
            out.append(VKTag(countsChip(last), warn: last.nights + last.days + last.workouts == 0))
        }
        switch link.sync.phase {
        case .running: out.append(VKTag("frissítem…"))
        case .failed: out.append(VKTag("nem sikerült frissíteni", warn: true))
        default:
            if link.calendarAccess == .denied { out.append(VKTag("naptár: nincs engedély", warn: true)) }
            else if link.sync.calendarFailed { out.append(VKTag("naptár: nem ment át", warn: true)) }
            else if let at = link.sync.lastSyncedAt {
                out.append(VKTag("frissítve \(at.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)))"))
            }
        }
        return out
    }
}

extension View {
    /// Presents the connect flow full screen; attach at page level.
    func connectCover(_ link: HealthLink?, isPresented: Binding<Bool>) -> some View {
        fullScreenCover(isPresented: isPresented) {
            if let link {
                ConnectFlow(link: link, showsBack: true) { isPresented.wrappedValue = false }
                    .environment(\.pcSkin, .ma)   // a flow wears no page's hue (#274)
            }
        }
    }
}
