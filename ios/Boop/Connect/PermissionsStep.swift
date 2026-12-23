import SwiftUI
import BoopCore
import BoopDesign

struct PermissionsStep: View {
    let link: HealthLink
    let showsBack: Bool
    let onSkip: () -> Void
    let onAllowed: () -> Void
    @State private var busy = false

    var body: some View {
        VKFlowFrame(tone: .alvas, crumb: "Első lépések · Összekötés", eyebrow: "Egészség és naptár", title: "Kössük össze",
                    sub: "Ebből tudom, milyen napod lesz.", onBack: showsBack ? onSkip : nil, scene: "osszekotes") {
            VKTagRow(icon: "heart.fill", hue: VK.worse, title: "Apple Egészség", tags: [VKTag("alvás, mozgás, pulzus")])
            VKTagRow(icon: "calendar", hue: VK.alvas2, title: "Naptár", tags: calendarTags(link.calendarAccess))
            if link.calendarAccess == .denied {
                Text("A naptárat itt kapcsolhatod be: Beállítások › Atlas › Naptárak.")
                    .font(.footnote.weight(.medium)).foregroundStyle(VK.worse).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
            }
            VKNote(icon: "sparkles", title: "Egy kérés",
                   line: "Amikor az iPhone megkérdezi, mennyi adatot adjon, a teljeset válaszd — így látom mind a 60 napot.")
            VKButton(busy ? "Pillanat…" : "Engedélyezem") { if !busy { allow() } }.padding(.top, 6)
            Button("Most kihagyom", action: onSkip)
                .font(.body.weight(.semibold)).foregroundStyle(VK.ink2)
                .frame(maxWidth: .infinity).frame(height: 44)
        }
        .task { await link.refreshCalendarAccess() }
    }

    private func allow() {
        busy = true
        Task {
            await link.requestPermissions()
            busy = false
            onAllowed()
        }
    }
}

/// "ma és holnap", plus "nincs engedély" when the calendar was refused (where to fix it is a line below the rows).
func calendarTags(_ access: CalendarAccess) -> [VKTag] {
    var tags = [VKTag("ma és holnap")]
    if access == .denied { tags.append(VKTag("nincs engedély", warn: true)) }
    return tags
}
