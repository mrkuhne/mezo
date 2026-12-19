package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.ChatMemoryItem;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.repository.MemoryJobQuery;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import io.mrkuhne.mezo.feature.people.service.PersonFactService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.feature.people.service.MentionDetectionService;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import java.util.regex.Pattern;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import tools.jackson.databind.ObjectMapper;

/**
 * S8 (mezo-d6ivw.12): the volatile prompt blocks that let the model speak truthfully about memory.
 * {@code [Elfelejtve]} — what the forget pre-screen of THIS turn forgot, so the reply confirms it.
 * {@code [Ebben a beszélgetésben]} — what this conversation learned or proposed, the only
 * items the model may call "megjegyeztem".
 * {@code [Tanulás szünetel]} (mezo-rrjxe) — "Most ne tanulj" is on: the model must not promise to remember.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class ChatMemoryBlocks {

    static final String FORGET_HEADER = "[Elfelejtve]";
    /** mezo-rrjxe: the marker of the learning-pause block. */
    public static final String LEARNING_PAUSED = "[Tanulás szünetel]";
    /** Atlas 2.3 (mezo-r36n9.485.7): the owner asked Boop to remember what he says. */
    public static final String REMEMBER_HEADER = "[Megjegyzést kért]";
    static final String CONVERSATION_HEADER = "[Ebben a beszélgetésben]";
    static final int LINE_MAX_CHARS = 160;
    static final int CONVERSATION_MAX_LINES = 8;
    private static final Pattern CONTROL = Pattern.compile("[\\r\\n\\t\\p{Cc}]+");

    private final TurnMemoryService turnMemoryService;
    private final PromptPersona promptPersona;
    private final LearningPauseService learningPause;
    /** Atlas 1.4 (trust-fence): the stored lines go inside the fence, the app's own instruction stays outside. */
    private final io.mrkuhne.mezo.feature.companion.memory.service.MemoryFence fence;
    /** Atlas 2.3: the explicit-remember switch. */
    private final io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties atlas;
    /** mezo-r36n9.485.29: the remember request may be about a known person (people memory is optional); the honest
     *  follow-up line also asks it whether a person fact came from the previous turn. */
    private final ObjectProvider<PersonFactService> personFacts;
    private final ObjectProvider<MentionDetectionService> mentionDetection;
    /** Atlas 2.3 follow-up (mezo-r36n9.485.29): the honest follow-up line reads the previous turn and its jobs. */
    private final AiMessageRepository messageRepository;
    private final MemoryJobQuery memoryJobs;
    private final ObjectMapper objectMapper;

    /** What this conversation learned or proposed (the turn-memory source), newest first, capped.
     *  "" when nothing — an absent block means there is nothing the model may claim. Fail-open: the
     *  block is optional, the turn is not — any failure logs and yields "". That only holds because
     *  nothing on this read path is a participating {@code @Transactional} method (a throw through
     *  one would mark the turn rollback-only past this catch — the PeopleRecall lesson). */
    public String conversationBlock(UUID userId, UUID conversationId) {
        try {
            return renderConversationBlock(userId, turnMemoryService.promptItems(userId, conversationId));
        } catch (RuntimeException e) {
            log.warn("Conversation memory block skipped for conversation {}: {}", conversationId, e.toString());
            return "";
        }
    }

    private String renderConversationBlock(UUID userId, List<ChatMemoryItem> items) {
        if (items.isEmpty()) {
            return "";
        }
        StringBuilder b = new StringBuilder("\n\n").append(CONVERSATION_HEADER)
                .append(" Amit ebből a beszélgetésből a háttérben megjegyeztél vagy javasoltál — csak ezekről "
                        + "mondhatod, hogy megjegyezted:");
        StringBuilder lines = new StringBuilder();
        items.stream().limit(CONVERSATION_MAX_LINES).forEach(item -> lines.append("\n- ").append(label(item))
                .append(line(item)));
        return promptPersona.render(userId, b.append(fencedLines("Ebben a beszélgetésben", lines)).toString());
    }

    private static String label(ChatMemoryItem item) {
        return switch (item.kind()) {
            case ChatMemoryItem.KIND_FACT_CANDIDATE -> "javaslat, még nem döntött róla: ";
            case ChatMemoryItem.KIND_KNOWLEDGE_FACT -> "megjegyezve, {{NÉV}} jóváhagyta: ";
            default -> "megjegyezve: ";
        };
    }

    /** mezo-rrjxe: "" unless "Most ne tanulj" is on right now; then the honesty block that overrides the
     *  voice's promise of background remembering. Fail-open for the reply (a read failure yields "" and
     *  the learners are gated anyway), fail-closed for learning (the gates read the same service). */
    public String pauseBlock(UUID userId) {
        try {
            if (!learningPause.isPausedAt(userId, Instant.now())) {
                return "";
            }
        } catch (RuntimeException e) {
            log.warn("Learning pause block skipped for user {}: {}", userId, e.toString());
            return "";
        }
        return "\n\n" + LEARNING_PAUSED + "\nA felhasználó szüneteltette a tanulást. Ebből a beszélgetésből "
                + "SEMMIT nem jegyzel meg, és később sem tanulsz belőle. Ne ígérd, hogy megjegyzed. Ha arra kér, "
                + "hogy jegyezz meg valamit, mondd el röviden, hogy most szünetel a tanulás, és két lehetősége "
                + "van: visszakapcsolja a Tudástárban, vagy maga írja be oda. Amit eddig tudsz róla, azt "
                + "ugyanúgy használod.";
    }

    /** "" when the turn was not a forget request (null); a block otherwise. */
    public String forgetBlock(UUID userId, List<ChatMemoryItem> forgotten) {
        if (forgotten == null) {
            return "";
        }
        if (forgotten.isEmpty()) {
            return promptPersona.render(userId, "\n\n" + FORGET_HEADER + " {{NÉV}} azt kérte, ne jegyezz meg "
                    + "valamit, de ebből a beszélgetésből nem volt mit elfelejteni — ezt mondd meg neki őszintén.");
        }
        StringBuilder b = new StringBuilder("\n\n").append(FORGET_HEADER)
                .append(" {{NÉV}} kérésére ezeket most végleg elfelejtetted (erősítsd meg röviden, hogy "
                        + "elfelejtetted — mondd úgy: elfelejtettem, ne úgy: töröltem):");
        StringBuilder lines = new StringBuilder();
        forgotten.forEach(item -> lines.append("\n- ").append(line(item)));
        return promptPersona.render(userId, b.append(fencedLines("Elfelejtve", lines)).toString());
    }

    /** The stored lines ("\n- …" each) as they were while trust-fence is off; inside the fence, on a new line, while on. */
    private String fencedLines(String source, StringBuilder lines) {
        String text = lines.toString();
        return fence.on() ? fence.wrap(source, text).stripTrailing() : text;
    }

    /**
     * Atlas 2.3 (switch {@code explicit-remember}): „jegyezd meg” in this message. The saving runs after the answer, in
     * code — the answer only confirms it briefly, or says in one short line that there was nothing to remember. ""
     * when the switch is off, the message asks nothing of the kind, or learning is paused (the pause block answers).
     */
    public String rememberBlock(UUID userId, String userContent) {
        try {
            if (!atlas.explicitRememberActive() || !RememberIntent.matches(userContent)
                    || learningPause.isPausedAt(userId, Instant.now())) {
                return "";
            }
            // B7: what he asked to remember is itself refused by the evidence gate — the extraction will keep
            // nothing of it, so the reply must not confirm anything
            if (atlas.userOnlyEvidence() && MemoryEvidence.refusesTurn(RememberIntent.scope(userContent))) {
                return "";
            }
        } catch (RuntimeException e) {
            log.warn("Remember block skipped for user {}: {}", userId, e.toString());
            return "";
        }
        String about = rememberedPersonNames(userId, userContent);
        if (!about.isEmpty()) {
            return personRememberBlock(userId, about);
        }
        return promptPersona.render(userId, "\n\n" + REMEMBER_HEADER + "\n{{NÉV}} azt kérte, jegyezd meg, amit "
                + "ebben az üzenetében magáról mond. A mentés a válaszod után, a háttérben történik: a saját, kimondott "
                + "állításait megjegyzed, és a válasz alatt látja, mit („Megjegyeztem”, egy érintéssel visszavonhatja). "
                + "Erősítsd meg egyetlen rövid mondatban, hogy megjegyzed (ha már tudtad, mondd, hogy ezt már tudod). Ha az üzenetében nincs róla szóló, "
                + "megjegyezhető állítás (csak kérdés, más emberről szól, vagy egyszeri esemény), mondd meg egy rövid "
                + "sorban, hogy nem találtad, mit jegyezz meg, és ne állítsd, hogy bármit megjegyeztél.");
    }

    /** The known people the request's scope names, joined ("" = none, people memory off, or the lookup failed: the
     *  ordinary block stays). Fail-open, like the rest of the block. */
    private String rememberedPersonNames(UUID userId, String userContent) {
        try {
            MentionDetectionService detector = mentionDetection.getIfAvailable();
            if (personFacts.getIfAvailable() == null || detector == null) {
                return "";
            }
            return detector.matchActivePersons(userId, RememberIntent.scope(userContent), 3).stream()
                    .map(p -> CONTROL.matcher(p.name()).replaceAll(" ").strip())
                    .collect(java.util.stream.Collectors.joining(", "));
        } catch (RuntimeException e) {
            log.warn("Remember block person lookup skipped for user {}: {}", userId, e.toString());
            return "";
        }
    }

    /** The remember request is about a known person: it goes to that person's memory, which holds five kinds only. */
    private String personRememberBlock(UUID userId, String names) {
        return promptPersona.render(userId, "\n\n" + REMEMBER_HEADER + "\n{{NÉV}} azt kérte, jegyezd meg, amit "
                + "ebben az üzenetében a következő ismerősről mond: " + names + ". Ez az ő emlékébe kerül; a mentés "
                + "a válaszod után, a háttérben történik. Egy ember emlékébe csak ezek kerülhetnek: mit szeret vagy "
                + "nem szeret; milyen a kapcsolat állapota köztetek; milyen rendszeres közös tevékenység van; egy "
                + "fontos dátum; mire érzékeny. Ha amit kér, valamelyikbe belefér, erősítsd meg egyetlen rövid "
                + "mondatban, hogy feljegyezted róla. Ha egyikbe sem fér bele (például egy külső tulajdonság, mint "
                + "a hajszín, vagy egy egyszeri terv), mondd meg egyetlen rövid mondatban, hogy az ilyesmit az "
                + "emberekről egyelőre nem tudod megjegyezni. Amit ugyanebben az üzenetben saját magáról állít, azt "
                + "a szokott módon megjegyzed. Soha ne mondd, hogy {{NÉV}} nem mondott valamit "
                + "magáról, és ne beszélj automatikus mentésről.");
    }

    /** Atlas memória review A3b ({@code forget-v2}): the text of the honesty line when a forget-sounding message forgot nothing. */
    static final String NOT_FORGOTTEN_TEXT = "ebben a körben SEMMIT nem felejtettél el, és ne is állítsd, hogy igen. "
            + "CSAK akkor, ha {{NÉV}} üzenete valóban azt kéri, hogy felejts el valamit, amit korábban mondott: mondd "
            + "meg röviden, hogy most nem felejtettél el semmit, és hogy így kérheti: „Ezt felejtsd el” vagy „Ne "
            + "jegyezd meg”. Ha az üzenet másról szól (étkezés vagy edzés mentése, egy terv elvetése, valaminek az "
            + "elfelejtése a mindennapokban), hagyd figyelmen kívül ezt a sort, és ne említsd.";

    /**
     * Atlas memória review A3b ({@code forget-v2}): the message sounds like a forget request, but none ran this turn —
     * one instruction line (the app's own, outside the data fence) so the model does not claim a forget happened. ""
     * otherwise. Call only when no forget ran (the forgotten list is null).
     */
    public String notForgottenBlock(UUID userId, String userContent) {
        if (!atlas.forgetV2() || !ForgetIntent.soundsLikeForgetRequest(userContent)
                || RememberIntent.matches(userContent)) { // "don't forget that …" asks to remember: no opposite order
            return "";
        }
        return promptPersona.render(userId, "\n\n" + FORGET_HEADER + " " + NOT_FORGOTTEN_TEXT);
    }

    /** Atlas 1.3 (forget-v2): "felejtsd el mindent" — nothing was forgotten; Boop asks which scope is meant. */
    public String forgetScopeBlock(UUID userId) {
        return promptPersona.render(userId, "\n\n" + FORGET_HEADER + " {{NÉV}} azt kérte, felejts el mindent, de nem "
                + "egyértelmű, mire gondol — ezért most SEMMIT nem felejtettél el, és ne is állítsd, hogy igen. Kérdezd "
                + "meg röviden, melyiket szeretné: csak az előző üzenetét (erre elég annyit írnia: „ezt ne jegyezd "
                + "meg”), ezt az egész beszélgetést (a beszélgetés menüjében: Elfelejt és töröl), vagy mindent, amit "
                + "tanultál róla (a Tudás oldalon egyenként vagy együtt törölheti).");
    }

    static String line(ChatMemoryItem item) {
        String text = CONTROL.matcher(item.text()).replaceAll(" ").strip();
        String name = item.who() == null ? "" : CONTROL.matcher(item.who()).replaceAll(" ").strip();
        String who = name.isEmpty() ? "" : name + ": ";
        String full = who + text;
        return full.length() > LINE_MAX_CHARS ? full.substring(0, LINE_MAX_CHARS) + "…" : full;
    }

    /** Atlas 2.3 follow-up (mezo-r36n9.485.29): the header of the honest follow-up line. */
    public static final String REMEMBER_FAILED_HEADER = "[Megjegyzés nem sikerült]";

    static final String REMEMBER_FAILED_TEXT = "{{NÉV}} az előző üzenetében arra kért, hogy jegyezz meg valamit, de "
            + "belőle SEMMIT nem tartottál meg (a mentés nem talált megjegyezhető állítást). Ha az előző válaszod "
            + "azt mondta, hogy megjegyezted, mondd meg röviden a válaszod elején, hogy mégsem sikerült, és kérd meg, "
            + "hogy mondja el még egyszer, egyetlen egyszerű mondatban. Ha az előző válaszodban már megmondtad, hogy "
            + "nem tudod megjegyezni, ne ismételd meg, és ne említsd ezt a sort. Ne állítsd, hogy bármit megjegyeztél.";

    /** How many of the newest rows are looked at to find the previous user message (replies and notes sit between). */
    private static final int PREVIOUS_LOOKUP_ROWS = 6;

    /**
     * Atlas 2.3 follow-up (mezo-r36n9.485.29): the honest line after a „jegyezd meg” that kept nothing. Called while
     * the current message is not yet saved, so the latest user row of the conversation IS the previous message. A block
     * only when that message asked to remember (not forgotten), its fact job is done with a recorded outcome of nothing
     * stored, proposed or already known, its person job is done or absent, and no person fact came from it; "" in
     * every other case — including a job still running, and the current message being a forget request. Never throws.
     */
    public String rememberFailedBlock(UUID userId, UUID conversationId, String currentUserContent) {
        try {
            // he asks again: this turn's remember block answers it — never two opposite orders in one prompt
            if (conversationId == null || !atlas.explicitRememberActive() || !atlas.durableJobs()
                    || RememberIntent.matches(currentUserContent)
                    || ForgetIntent.soundsLikeForgetRequest(currentUserContent)) {
                return "";
            }
            AiMessageEntity previous = messageRepository
                    .findByConversationIdAndCreatedByAndDeletedFalseOrderByCreatedAtDesc(conversationId, userId,
                            PageRequest.of(0, PREVIOUS_LOOKUP_ROWS))
                    .stream().filter(m -> AiMessageEntity.ROLE_USER.equals(m.getRole())).findFirst().orElse(null);
            if (previous == null || previous.isExtractionBlocked() || !RememberIntent.matches(previous.getContent())
                    || !keptNothing(userId, previous.getId())) {
                return "";
            }
        } catch (RuntimeException e) {
            log.warn("Remember-failed block skipped for conversation {}: {}", conversationId, e.toString());
            return "";
        }
        return promptPersona.render(userId, "\n\n" + REMEMBER_FAILED_HEADER + "\n" + REMEMBER_FAILED_TEXT);
    }

    /** The previous request's extraction is finished, recorded nothing kept, and no person fact came from it. */
    private boolean keptNothing(UUID userId, UUID messageId) {
        MemoryJobQuery.Job factJob = memoryJobs.find(MemoryJobs.FACT_EXTRACTION, messageId).orElse(null);
        if (factJob == null || !MemoryJobQuery.DONE.equals(factJob.status())
                || !MemoryTurnOutcome.read(objectMapper, factJob.payload()).map(MemoryTurnOutcome::keptNothing)
                        .orElse(false)) {
            return false;
        }
        MemoryJobQuery.Job personJob = memoryJobs.find(MemoryJobs.PERSON_FACT_EXTRACTION, messageId).orElse(null);
        if (personJob != null && !MemoryJobQuery.DONE.equals(personJob.status())) {
            return false;
        }
        // a person request that was already known, or only withdrew a fact, did something: no „nem sikerült”
        if (personJob != null && !MemoryTurnOutcome.read(objectMapper, personJob.payload())
                .map(MemoryTurnOutcome::keptNothing).orElse(true)) {
            return false;
        }
        PersonFactService people = personFacts.getIfAvailable();
        return people == null || !people.hasFactsFromSource(userId, PersonFactEntity.SOURCE_CHAT_TURN,
                messageId.toString());
    }
}
