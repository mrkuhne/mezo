import SwiftUI
import BoopCore
import BoopDesign

/// **The four switches on the account sheet** (`mezo-r36n9.635.2`, spec 2027-01-02 §3 Package 3): Atlas's own
/// messages with the door to their times, counters and celebrations, Atlas's personality, and the master mute on its
/// own shelf. Each line says in one sentence what the switch does.
struct PAtlasKapcsolok: View {
    /// The two times as the door's line („Reggel 6:40, este 21:15”).
    let times: String
    let onOpenTimes: () -> Void
    @AppStorage(AtlasKapcsolok.messagesKey) private var messages = true
    @AppStorage(AtlasKapcsolok.countersKey) private var counters = true
    @AppStorage(AtlasKapcsolok.personalityKey) private var personality = true
    @AppStorage(AtlasKapcsolok.silenceKey) private var silence = false

    /// What a notification switch says, to the eye and to VoiceOver, while the master mute holds it back.
    static let mutedHint = "Teljes csend alatt szünetel"

    var body: some View {
        PCTray {
            PCSwitchRow("Atlas saját üzenetei",
                        line: "Reggel az összefoglalód, este a nap zárása. Naponta legfeljebb ez a kettő.",
                        symbol: "bell.fill", hint: silence ? Self.mutedHint : nil, isOn: $messages)
                // the master mute wins: the switch keeps its own state, only fainter, and says why
                .opacity(silence ? 0.5 : 1)
            PCRule(inset: 56)
            Button(action: onOpenTimes) {
                PCShelfRow(symbol: "clock.fill", title: "Mikor írjak", line: silence ? Self.mutedHint : messages ? times : "Most nem írok magamtól", opens: true)
            }
            .buttonStyle(PCPress())
            PCRule(inset: 56)
            PCSwitchRow("Számlálók és ünneplés",
                        line: "Sorozatok, napszámlálók, ünneplő animációk. Kikapcsolva is látod, mi van kész ma.",
                        symbol: "flame.fill", isOn: $counters)
            PCRule(inset: 56)
            PCSwitchRow("Atlas személyisége",
                        line: "Köszönés, saját hang, reakciók. Kikapcsolva röviden és tényszerűen írok.",
                        symbol: "message.fill", isOn: $personality)
        }
        PCTray {
            PCSwitchRow("Teljes csend",
                        line: "Semmi nem szól, az emlékeztetőid sem. Az ébresztőid igen.",
                        symbol: "moon.zzz.fill", isOn: $silence)
        }
    }
}
