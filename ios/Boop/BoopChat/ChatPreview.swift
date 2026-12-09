#if DEBUG
import Foundation
import BoopCore

/// The chat's simulator states (DEBUG, invented content): `-previewOpen chatEmpty|chatAnswer|chatAsk|chatStream|
/// chatBroken|chatLearn|chatDrawer|chatSettings`. No server: a scripted API and a scripted answer stream.
enum ChatPreview {
    static let today = ChatThread(id: "p-day", title: ChatStore2Title.today, daily: true, web: false, lastAt: Date())
    static let threads = [
        today,
        ChatThread(id: "p-d1", title: "2026. december 8.", daily: true, web: false, lastAt: Date().addingTimeInterval(-86_400)),
        ChatThread(id: "p-t1", title: "Edzésterv tavaszra", daily: false, web: false, lastAt: Date().addingTimeInterval(-5 * 86_400)),
        ChatThread(id: "p-t2", title: "Hiányzó óraadatok", daily: false, web: false, lastAt: Date().addingTimeInterval(-7 * 86_400)),
        ChatThread(id: "p-w1", title: "Fogyás üteme", daily: false, web: true, lastAt: Date().addingTimeInterval(-40 * 86_400)),
    ]
    static let question = "Miért voltam tegnap ilyen fáradt az edzés után?"
    static let answerText = "Tegnap 5 óra 40 percet aludtál, és ebéd után alig ettél szénhidrátot. A naptáradban hat megbeszélés volt délelőtt, a napod így már az edzés előtt nehéz volt. Múlt kedden ugyanez történt: rövid éjszaka, sűrű délelőtt, és az esti edzésen két sorozattal kevesebbet bírtál."

    static var answer: ChatMessage {
        ChatMessage(id: "p-a1", mine: false, text: answerText,
                    sources: [
                        ChatSource(title: "Alvás és pulzus", why: "Mennyit aludtál az edzés előtti éjjel", got: "Tegnap 5 ó 40 p, a heti átlag 7 ó 05 p", domain: "sleep", failed: false),
                        ChatSource(title: "Edzésnapló", why: "Hogy ment maga az edzés", got: "Hát és váll, 14 sorozat a tervezett 16-ból", domain: "training", failed: false),
                        ChatSource(title: "Étkezés", why: "Volt-e elég energia az edzéshez", got: "Szénhidrát 142 g, a cél 260 g", domain: "food", failed: false),
                        ChatSource(title: "Naptár", why: "Mennyire volt sűrű a napod", got: "6 megbeszélés délelőtt", domain: "calendar", failed: false),
                    ],
                    memories: [
                        ChatMemory(id: "p-m1", kind: "daily_summary", label: "napi összefoglaló", gist: "Rövid éjszaka után sűrű délelőtt, az esti edzésen korábban abbahagytad.", occurredOn: "2026-12-01", match: 86, runId: "r", resultId: "x1"),
                        ChatMemory(id: "p-m2", kind: "journal_entry", label: "napló", gist: "Ha délután nem eszel rendesen, az edzés végére elfogy az erőd.", occurredOn: "2026-11-24", match: 78, runId: "r", resultId: "x2"),
                    ],
                    facts: ["Hetente négyszer edzel, este hat után", "Kevés alvás után gyengébb az esti edzésed",
                            "A megbeszélések napján ritkán ebédelsz időben"],
                    followUps: ["Mit egyek ma edzés előtt?", "Hogyan néz ki a holnapi napom?", "Mutasd a múlt keddet"],
                    turnUserMessageId: "p-q1")
    }

    static func api(_ open: String?) -> ChatAPI {
        let answered = ["chatAnswer", "chatLearn", "chatDrawer", "chatSettings", "chatBroken"].contains(open ?? "")
        return ChatAPI(
            threads: { open == "chatEmpty" ? [] : threads },
            create: { title in ChatThread(id: "p-new", title: title ?? ChatStore2Title.today, daily: title == nil, web: false, lastAt: Date()) },
            messages: { id in
                guard answered, id == today.id else { return [] }
                return [ChatMessage(id: "p-q1", mine: true, text: question), answer]
            },
            send: { _, _, _ in answer },
            turnMemory: { _, _ in
                open == "chatLearn" ? TurnMemory(learned: [.init(id: "l1", text: "Anna: kedden úszik", personId: "p1")],
                                                 proposed: [.init(id: "c1", text: "A megbeszélésekkel teli napokon gyengébb az esti edzésed.")])
                    : TurnMemory()
            },
            preferences: { ChatPreferences(personality: .supportive, stepsOpen: false, followUps: true) })
            .withQuestions(["Hogyan aludtam a héten?", "Mennyire lesz nehéz a mai napom?", "Mit egyek edzés előtt?"])
    }

    /// The answer arriving word by word; `chatBroken` stops halfway.
    static func stream(_ open: String?) -> ChatStreamClient {
        ChatStreamClient(baseURL: URL(string: "https://preview.invalid")!, token: { nil }) { _ in
            AsyncThrowingStream { c in
                Task {
                    for tool in ["get_wearable", "get_training_log", "get_calendar"] {
                        c.yield(Data("event: tool\ndata: {\"name\":\"\(tool)\"}\n\n".utf8))
                        try? await Task.sleep(for: .milliseconds(700))
                    }
                    let words = answerText.split(separator: " ")
                    for (i, w) in words.enumerated() {
                        if open == "chatBroken", i == words.count / 2 { c.finish(throwing: ChatStreamError.cut); return }
                        let piece = (i == 0 ? "" : " ") + w
                        let json = String(data: try! JSONEncoder().encode(["text": piece]), encoding: .utf8)!
                        c.yield(Data("event: delta\ndata: \(json)\n\n".utf8))
                        try? await Task.sleep(for: .milliseconds(open == "chatStream" ? 400 : 60))
                    }
                    c.yield(Data("event: done\ndata: {\"id\":\"p-a2\",\"role\":\"assistant\",\"content\":\(String(data: try! JSONEncoder().encode(answerText), encoding: .utf8)!),\"tools\":[{\"name\":\"get_wearable\",\"why\":\"Mennyit aludtál\",\"outcome\":\"5 ó 40 p\"}],\"followUps\":[\"Mit egyek ma edzés előtt?\"],\"turnUserMessageId\":\"p-q2\"}\n\n".utf8))
                    c.finish()
                }
            }
        }
    }
}
#endif
