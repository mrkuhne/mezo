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
    static let answerText = """
    Tegnap 5 óra 40 percet aludtál, és a napod már az edzés előtt nehéz volt.

    ### Mi húzta le az edzést
    - **Rövid éjszaka.** A heti átlagod 7 óra felett van, tegnap ennél jóval kevesebb jutott.
    - **Kevés szénhidrát.** Ebéd után alig ettél, így estére elfogyott az energiád.
    - **Sűrű délelőtt.** Hat megbeszélés volt egymás után.

    Múlt kedden *ugyanez* történt: rövid éjszaka, sűrű délelőtt, és két sorozattal kevesebbet bírtál.
    """

    static var answer: ChatMessage {
        ChatMessage(id: "p-a1", mine: false, text: answerText,
                    sources: [
                        ChatSource(title: "Alvás és pulzus", why: "Mennyit aludtál az edzés előtti éjjel", got: "Tegnap 5 ó 40 p, a heti átlag 7 ó 05 p", domain: "sleep", failed: false),
                        ChatSource(title: "Edzésnapló", why: "Hogy ment maga az edzés", got: "Hát és váll, 14 sorozat a tervezett 16-ból", domain: "training", failed: false),
                        ChatSource(title: "Edzésterv", why: "Mi van a héten a tervben", got: "A heti edzésterv:\nHétfő (felsőtest): Fekvenyomás 3×6-8, Evezés kábelen 3×8-12, Vállból nyomás 2×6-10, Húzódzkodás 3×5-8, Tricepsz letolás 2×10-15\nKedd: röplabda 18:00 edzés (120 perc)\nSzerda (alsótest): Guggolás 3×5-8, Román felhúzás 3×8-10, Kitörés 2×10, Lábhajlítás gépen 2×12-15, Vádli 3×12-20\nCsütörtök: röplabda 18:00 edzés (120 perc)\nPéntek (teljes test): Felhúzás 3×5, Ferde fekvenyomás 3×8-10, Ferde tárogatás 2×10-15, Csuklóhajlítás 2×12-20, Oldalsó plank 2×10-15, Szökdelés 2×5\nSzombat: pihenő\nVasárnap: könnyű séta (40 perc)", domain: "training", failed: false),
                        ChatSource(title: "Receptek", why: "Mi illik a mai vacsorához", got: "Lazac · bulgur · spenót (vacsora, 2 adag): 612 kcal, 41 g fehérje\nHozzávalók:\n250 g lazacfilé\n120 g bulgur\n200 g friss spenót\n1 gerezd fokhagyma\n1 citrom leve\n1 ek olívaolaj\nsó, bors\nElkészítés:\nA bulgurt a kétszeres mennyiségű sós vízben 12 percig főzd.\nA lazacot sózd, borsozd, és bőrös felével lefelé süsd 4 percig.\nFordítsd meg, és még 2 percig süsd.\nA fokhagymát az olajon futtasd meg, add hozzá a spenótot, és hagyd összeesni.\nTálald a bulgurral, a végén csepegtess rá citromlevet.", domain: "food", failed: false),
                        ChatSource(title: "Étkezés", why: "Volt-e elég energia az edzéshez", got: "Szénhidrát 142 g, a cél 260 g", domain: "food", failed: false),
                        ChatSource(title: "Naptár", why: "Mennyire volt sűrű a napod", got: "6 megbeszélés délelőtt", domain: "calendar", failed: false),
                        ChatSource(title: "Emlékeim", why: "Mit beszéltünk korábban a fáradtságról", got: "[Hosszú távú memória]\n- chat_turn|2026-11-27|Felhasználó: múlt héten is fáradt voltam egy workshop után.\nMezo: Akkor a **korai fekvés** segített. [source=ai_message;id=a1;memory_item=b1]\n- checkin_note|2026-11-25|Fáradtan ébredtem, de az edzés jót tett. [source=check_in;id=a2;memory_item=b2]\n- daily_summary|2026-11-24|Sűrű nap, kevés evés délután. [source=daily;id=a3;memory_item=b3]\n- journal_entry|2026-11-20|Workshop után mindig lemerülök. [source=journal;id=a4;memory_item=b4]", domain: "memory", failed: false),
                    ],
                    memories: [
                        ChatMemory(id: "p-m1", kind: "daily_summary", label: "napi összefoglaló", gist: "Rövid éjszaka után sűrű délelőtt, az esti edzésen korábban abbahagytad.", occurredOn: "2026-12-01", match: 86, runId: "r", resultId: "x1", used: attributionUsed(true)),
                        ChatMemory(id: "p-m3", kind: "chat_turn", label: "beszélgetés", gist: "Felhasználó: múlt héten is fáradt voltam egy workshop után.\nMezo: Akkor a **korai fekvés** segített, és másnap könnyebb edzést tartottál.", occurredOn: "2026-11-27", match: 74, runId: "r", resultId: "x3", used: attributionUsed(true)),
                        ChatMemory(id: "p-m2", kind: "journal_entry", label: "napló", gist: "Ha délután nem eszel rendesen, az edzés végére elfogy az erőd.", occurredOn: "2026-11-24", match: 78, runId: "r", resultId: "x2", used: attributionUsed(false)),
                        ChatMemory(id: "p-m4", kind: "weekly_summary", label: "heti összefoglaló", gist: "A héten háromszor edzettél, kétszer aludtál hét óra alatt.", occurredOn: "2026-11-23", match: 61, runId: "r", resultId: "x4", used: attributionUsed(false)),
                    ],
                    facts: ["Kevés alvás után gyengébb az esti edzésed", "A kávé délután rontja az alvásodat", "Futás után rosszabbul alszol", "Az ugrásoknál a térded érzékeny", "A vállad hajlamos a túlterhelésre", "Hétvégén később fekszel", "Sűrű napokon magasabb a nyugalmi pulzusod", "Késő esti képernyőzés után lassabban alszol el", "Hetente négyszer edzel, este hat után", "Kedden és csütörtökön röplabdázol", "A célod az erőnlét megtartása", "A vállból nyomásnál a hatodik ismétlés a legnehezebb", "Bemelegítés nélkül hamar fáradsz", "Laktózt kerülsz", "Reggel szívesebben edzel, ha előtte ettél", "A megbeszélések napján ritkán ebédelsz időben", "Edzés előtt banánt eszel", "Hétköznap nyolckor kezdesz dolgozni", "Szerdánként sok a megbeszélésed", "Hétvégén a családdal vagy", "Szereted, ha röviden válaszolok"],
                    factTopics: ["health", "health", "health", "health", "health", "health", "health", "health", "train", "train", "train", "train", "train", "fuel", "fuel", "fuel", "fuel", "life", "life", "life", ""],
                    council: [
                        ChatCouncilLine(expert: "Alvásszakértő", verdict: "Hat óra alatti éjszaka után az esti edzésed rendre rövidebb lesz."),
                        ChatCouncilLine(expert: "Edző", verdict: "A sűrű napokon a tervezettnél egy-két sorozattal kevesebb is elég."),
                        ChatCouncilLine(expert: "Szkeptikus", verdict: "Két hasonló nap még kevés ahhoz, hogy biztosra mondjuk."),
                        ChatCouncilLine(expert: "Edző", verdict: "A vállad terhelését a héten érdemes egy lépcsővel visszavenni."),
                    ],
                    followUps: ["Mit egyek ma edzés előtt?", "Hogyan néz ki a holnapi napom?", "Mutasd a múlt keddet"],
                    turnUserMessageId: "p-q1", attribution: previewAttribution)
    }

    /// mezo-r36n9.371: `-previewAttribution done|failed|legacy` (default done) picks the after-answer check's state.
    static var previewAttribution: String? {
        let state = UserDefaults.standard.string(forKey: "previewAttribution") ?? "done"
        return state == "legacy" ? nil : state
    }

    static func attributionUsed(_ used: Bool) -> Bool? { previewAttribution == "done" ? used : nil }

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
            .withPreviewPhotos()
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

extension ChatAPI {
    /// Previews: an upload answers with a new id at once (the bytes already sit in the chat's photo cache).
    func withPreviewPhotos() -> ChatAPI {
        var api = self
        api.uploadPhoto = { _, _ in UUID().uuidString.lowercased() }
        api.uploadFile = { _, f in ChatFileRef(id: UUID().uuidString.lowercased(), name: f.name, pages: 4) }
        // mezo-r36n9.315: invented search results (the approved spike's texts); `nincs` finds nothing
        api.search = { q in
            if q.contains("nincs") { return ChatSearchResult(hits: []) }
            let day: (Int) -> Date = { Date().addingTimeInterval(-86_400 * Double($0)) }
            return ChatSearchResult(hits: [
                ChatSearchHit(conversationId: "p-day", conversationTitle: nil, messageId: "p-q1", at: day(12),
                              snippet: "…guggolásnál a jobb térdem belső oldala fáj, főleg a mély pontban. Érdemes kihagynom…",
                              highlights: [[20, 26]], kind: .word),
                ChatSearchHit(conversationId: "p-day", conversationTitle: nil, messageId: "p-a1", at: day(7),
                              snippet: "…a térdemre figyelve a kitörést rövidebb lépéssel csinálnám, és…", highlights: [[3, 9]], kind: .word),
                ChatSearchHit(conversationId: "p-run", conversationTitle: "Futás után", messageId: "p-r1", at: day(57),
                              snippet: "Mit csináljak, ha a lépcsőn lefelé szúr a lábam?", kind: .meaning),
                ChatSearchHit(conversationId: "p-web", conversationTitle: "Futócipő", messageId: "p-w1", at: day(79),
                              snippet: "Lehet, hogy a cipőm miatt fáj a lábam futás után?", kind: .meaning),
            ])
        }
        return api
    }
}
#endif
