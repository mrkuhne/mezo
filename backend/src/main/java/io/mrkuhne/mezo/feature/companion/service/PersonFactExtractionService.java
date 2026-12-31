package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import io.mrkuhne.mezo.feature.people.service.MentionDetectionService;
import io.mrkuhne.mezo.feature.people.service.PersonFactService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.logging.AnswerLog;
import io.mrkuhne.mezo.techcore.text.TextFold;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.ObjectMapper;

/**
 * S3 (mezo-d6ivw.3): post-turn személy-tény kinyerés — a {@link FactExtractionService} testvére,
 * de a tények nem a felhasználóról, hanem az ISMERT személyekről szólnak, és a people-tulajdonú
 * {@link PersonFactService} kapun át íródnak (ArchUnit-irány: companion → people).
 *
 * <p>Földelés kódban, nem az LLM-ben: csak olyan tény marad meg, amelynek a neve PONTOSAN EGY
 * aktív személy nevére/aliasára illeszkedik (TextFold: kisbetű + ékezet nélkül) — nulla vagy több találat
 * = eldobás (owner-döntés: sosem találgatunk két hasonló név között). Ismeretlen névből itt nem
 * lesz semmi: az éjszakai jelölt-út ({@code PersonExtractionService}) a chat-szöveget is olvassa,
 * így az új arc felvételi javaslata onnan érkezik.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class PersonFactExtractionService {

    /** A prompt első szava — a fake LLM erre kulcsolja a determinisztikus választ. */
    public static final String PERSON_FACT_MARKER = "SZEMÉLYTÉNY";

    public static final String EXTRACTION_PROMPT = """
            SZEMÉLYTÉNY. A beszélgetés-fordulóból gyűjtsd ki az ISMERT SZEMÉLYEKRŐL szóló tartós tényeket
            — kizárólag azt, amit {{NÉV}} maga állított. NEM {{NÉV}}-ről: róla más gyűjtő gondoskodik.
            Fajták: preference (mit szeret/nem szeret), relationship_state (a kapcsolat mostani állapota),
            shared_activity (közös, ismétlődő tevékenység), important_date (fontos dátum),
            sensitivity (mire érzékeny, mivel bánj óvatosan).
            Tartós tény egy stabil kapcsolati állapot vagy egy ismétlődő minta is („tavasz óta a párom
            a pályán", „hétköznap ritkán ér rá") — akkor is, ha egy érzelmes, személyes történet
            közben hangzik el. Egy tisztán egyszeri eseményt („tegnap felhívott"), kérdést vagy
            feltételezést NE vegyél fel.
            Csak az ISMERT SZEMÉLYEK listáján szereplő nevekhez írj tényt, és a nevet úgy add vissza,
            ahogy a listán szerepel.
            Válaszolj KIZÁRÓLAG egy JSON tömbbel, magyarázat nélkül, pontosan ebben a formában:
            [{"name":"...","kind":"preference","fact":"...","confidence":"low|medium|high"}]
            Ha nincs ilyen tény: []""";

    /** Atlas 2.1 (mezo-r36n9.485.5, switch {@code structured-extraction}): appended only while on (off prompt
     *  byte-identical). The model labels; code drops what is not asserted and caps an unverified quote's confidence. */
    static final String STRUCTURED_ADDENDUM = """

            Minden tényhez add meg ezeket is: "modality": "asserted", ha {{NÉV}} állítja; "hypothetical", ha \
            feltételezés; "quoted", ha mást idéz; "question", ha kérdez; "instruction", ha utasítás. \
            "quote": {{NÉV}} saját szavai, betű szerint kimásolva, amelyeken a tény alapul.
            [{"name":"...","kind":"preference","fact":"...","confidence":"low|medium|high",\
            "modality":"asserted","quote":"..."}]

            Egyszeri terv vagy esemény egyetlen alkalomra („kedden nálam alszik", „holnap találkozunk") NEM \
            tartós tény: shared_activity csak akkor, ha {{NÉV}} szavaiból kiderül, hogy rendszeres („keddenként", \
            „minden héten"). A nevet pontosan úgy írd, ahogy az ISMERT SZEMÉLYEK listán áll, ékezettel együtt.

            Ha kapsz EDDIGI TÉNYEK listát, minden elemnek két további, elhagyható mezője lehet. "replaces": a lista \
            száma, ha {{NÉV}} mostani állítása kijavítja azt a tényt vagy elavulttá teszi. "retract": true, ha {{NÉV}} \
            csak visszavon vagy átigazít valamit, ami maga nem tartós tény — ilyenkor a "fact" üres lehet. Az ELŐZMÉNY \
            csak háttér: belőle új tényt nem veszel fel. Például: az EDDIGI TÉNYEK 1. sora „Zalán — shared_activity — \
            Kedden nálam alszik", {{NÉV}} pedig azt írja: „Bocs, szerdán alszik itt." Válasz: \
            [{"name":"Zalán","kind":"shared_activity","fact":"","replaces":1,"retract":true,"modality":"asserted",\
            "quote":"szerdán alszik itt"}]. A "replaces" csak akkor számít, ha a "quote" {{NÉV}} MOSTANI üzenetéből \
            való, betű szerint. \
            Másik példa: az 1. sor „Zalán — preference — Szereti a tengert", {{NÉV}} azt mondja: „Zalán már nem szereti \
            a tengert." Válasz: [{"name":"Zalán","kind":"preference","fact":"Nem szereti a tengert",\
            "replaces":1,"modality":"asserted","quote":"már nem szereti a tengert"}].""";

    private final CompanionLlm companionLlm;
    private final LlmCallContextHolder llmCallContextHolder;
    private final ObjectMapper objectMapper;
    private final PromptPersona promptPersona;
    // ObjectProvider: a PEOPLE_SWITCH független a COMPANION párostól — kikapcsolva néma no-op.
    private final ObjectProvider<PersonFactService> personFactService;
    private final MessageExtractionGate extractionGate;
    private final TransactionTemplate transactionTemplate;
    /** Atlas 1.3 (forget-v2): a person fact that paraphrases a forgotten one is dropped silently. */
    private final ObjectProvider<ForgetVetoVectors> vetoVectors;
    private final ForgetService forgetService;
    private final FactOwnerLock ownerLock;
    /** Atlas 1.4 (user-only-evidence): Boop's reply out of the transcript, instructions refused in code. */
    private final io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties atlas;
    /** Atlas 2.4 (durable-jobs): the save transaction marks the turn's job done — a replay never saves twice. */
    private final MemoryJobs memoryJobs;
    /** mezo-r36n9.485.29: the linked context reads the previous message and detects named persons (read-only). */
    private final AiMessageRepository messageRepository;
    private final ObjectProvider<MentionDetectionService> mentionDetection;
    private final io.mrkuhne.mezo.feature.auth.service.LearningPauseService learningPause;

    /** Egy kinyert elem, ahogy az LLM visszaadja. */
    record ExtractedPersonFact(String name, String kind, String fact, String confidence, String modality,
                               String quote, Integer replaces, Boolean retract) {}

    /** A fact the model was shown in EDDIGI TÉNYEK: its number is the position in the list + 1. */
    record ListedFact(UUID factId, UUID personId) {}

    static final int FACTS_PER_PERSON = 8;
    static final int FACTS_TOTAL = 20;
    static final int PREVIOUS_MAX_CHARS = 600;

    /** A teljes kinyerés egy commitolt fordulóra; a perzisztált tények számát adja vissza. */
    public int extractFromTurn(UUID userId, UUID userMessageId, String userContent, String assistantContent) {
        return extractFromTurn(userId, userMessageId, userContent, assistantContent, false);
    }

    /** Atlas 2.4 (durable-jobs): {@code strict} — run as a job — makes a failed model call throw (and be retried). */
    public int extractFromTurn(UUID userId, UUID userMessageId, String userContent, String assistantContent,
                               boolean strict) {
        PersonFactService facts = personFactService.getIfAvailable();
        if (facts == null) {
            return 0;
        }
        List<PersonFactService.KnownPerson> known = facts.knownPersons(userId);
        if (known.isEmpty()) {
            return 0;
        }
        String names = known.stream().map(PersonFactService.KnownPerson::name)
                .collect(Collectors.joining(", "));
        boolean userOnly = atlas.userOnlyEvidence();
        if (userOnly && MemoryEvidence.refusesTurn(userContent)) {
            return 0;
        }
        // B7: refused per sentence — the model sees only the user's usable sentences
        String evidence = userOnly ? MemoryEvidence.usableText(userContent) : userContent;
        boolean structured = atlas.structuredExtraction();
        StringBuilder transcript = new StringBuilder(PromptPersona.USER_TURN_LABEL + evidence
                + (userOnly ? "" : "\nBoop: " + assistantContent));
        String scope = atlas.explicitRememberActive() ? RememberIntent.scope(userContent) : "";
        scope = userOnly && !scope.isEmpty() ? MemoryEvidence.usableText(scope) : scope;
        if (!scope.isBlank()) {
            transcript.append("\n\nKIFEJEZETT KÉRÉS: a felhasználó kifejezetten azt kérte, hogy jegyezd meg: «")
                    .append(oneLine(scope)).append("». Amit ez egy ISMERT SZEMÉLYRŐL állít és belefér valamelyik fajtába, "
                            + "azt add vissza akkor is, ha jelentéktelennek tűnik.");
        }
        transcript.append("\n\nISMERT SZEMÉLYEK: ").append(names);
        List<ListedFact> listed = structured ? appendLinkedContext(transcript, facts, known, userId, userMessageId,
                userContent) : List.of();
        String raw;
        try {
            raw = llmCallContextHolder.runWith(
                    LlmCallContext.of(AiFeature.PERSON_FACT_EXTRACTION),
                    () -> companionLlm.complete(promptPersona.render(userId,
                            structured ? EXTRACTION_PROMPT + STRUCTURED_ADDENDUM : EXTRACTION_PROMPT),
                            transcript.toString()));
        } catch (Exception e) {
            log.warn("Person-fact extraction LLM call failed for user {}", userId, e);
            if (strict) {
                throw new SystemRuntimeErrorException(SystemMessage.error("COMPANION_MEMORY_JOB_MODEL_FAILED").build());
            }
            return 0;
        }
        ForgetVetoVectors relearnGuard = vetoVectors.getIfAvailable();
        String asked = atlas.forgetCompleteActive() ? scope : "";
        List<ExtractedPersonFact> parsed = parse(raw);
        List<PersonFactService.PersonFactCapture> captures = parsed.stream()
                .filter(f -> !structured || asserted(f))
                .map(f -> structured ? capped(f, evidence) : f)
                .map(f -> structured ? retiringOnlyOnHisWords(f, evidence) : f)
                .map(f -> asked(resolve(known, f, listed), f, asked))
                .filter(Objects::nonNull)
                .filter(c -> c.text() == null || !userOnly || !MemoryEvidence.refusesCandidate(c.text()))
                .filter(c -> c.text() == null || relearnGuard == null || c.remembered()
                        || !relearnGuard.relearnsAboutPerson(userId, c.text()))
                .toList();
        if (captures.isEmpty()) {
            recordOutcome(userMessageId, new MemoryTurnOutcome(parsed.size(), 0, 0, 0, parsed.size()));
            return 0;
        }
        Map<PersonFactService.PersonFactCapture, List<String>> lifts = new java.util.HashMap<>();
        captures.stream().filter(PersonFactService.PersonFactCapture::remembered)
                .forEach(c -> lifts.put(c, restated(relearnGuard, userId, c.text())));
        // S8 (mezo-d6ivw.12): gate + save in ONE transaction — the gate's FOR SHARE must be held
        // until the capture commits, or a forget could slip in between.
        // Atlas 2.4: and an earlier run of this turn's job that already saved makes a replay save nothing
        Integer saved = transactionTemplate.execute(status -> {
            if (!lifts.isEmpty()) {
                ownerLock.lock(userId); // before the message's and the refusals' row locks (see FactOwnerLock)
            }
            if (extractionGate.isBlocked(userMessageId)
                    || !memoryJobs.firstWrite(MemoryJobs.PERSON_FACT_EXTRACTION, userMessageId)) {
                return 0;
            }
            List<PersonFactEntity> written = facts.capture(userId, PersonFactEntity.SOURCE_CHAT_TURN,
                    userMessageId.toString(), captures, structured);
            lifts.forEach((c, keys) -> {
                if (written.stream().anyMatch(f -> f.getPersonId().equals(c.personId()) && sameText(f, c.text()))) {
                    forgetService.liftVetoes(userId, facts.withoutTextsOfOthers(userId, c.personId(), keys));
                }
            });
            int stored = written.size();
            // what was not stored was already known, vetoed, or a named retraction — the request did something
            recordOutcome(userMessageId, new MemoryTurnOutcome(parsed.size(), stored, 0, captures.size() - stored,
                    parsed.size() - captures.size()));
            return stored;
        });
        return saved == null ? 0 : saved;
    }

    /** mezo-r36n9.485.29: the turn's counts on its PERSON_FACT_EXTRACTION job — the honest follow-up line reads them.
     *  Never fails the extraction. */
    private void recordOutcome(UUID userMessageId, MemoryTurnOutcome outcome) {
        try {
            memoryJobs.recordOutcome(MemoryJobs.PERSON_FACT_EXTRACTION, userMessageId, outcome);
        } catch (RuntimeException e) {
            log.warn("Person-fact outcome of message {} could not be recorded: {}", userMessageId, e.toString());
        }
        log.info("Person-fact extraction outcome for message {}: {}", userMessageId, outcome.describe());
    }

    private static boolean sameText(PersonFactEntity fact, String text) {
        return io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity.factTextVetoKey(fact.getFactText())
                .equals(io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity.factTextVetoKey(text));
    }

    /** The forgotten texts a detail he asked for restates; when they cannot be compared, the word-for-word one. */
    private static List<String> restated(ForgetVetoVectors guard, UUID userId, String text) {
        try {
            if (guard != null) {
                return guard.restated(userId, text);
            }
        } catch (RuntimeException e) {
            log.warn("Forgotten texts could not be compared for user {} — only the exact one is lifted", userId, e);
        }
        return List.of(io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity.factTextVetoKey(text));
    }

    /** mezo-r36n9.485.24: a detail he asked to remember by name (its quote lies in the request) may bring back one he once
     *  made Atlas forget. */
    private static PersonFactService.PersonFactCapture asked(PersonFactService.PersonFactCapture c, ExtractedPersonFact f,
                                                             String scope) {
        boolean named = c != null && c.text() != null && !scope.isBlank() && f.quote() != null && !f.quote().isBlank()
                && StructuredFactGate.quoteFound(f.quote(), scope);
        return named ? new PersonFactService.PersonFactCapture(c.personId(), c.kind(), c.text(), c.confidence(),
                c.replacesFactId(), true) : c;
    }

    /** Atlas 2.1: only the user's own assertion about a person is kept (a missing label counts as asserted). */
    static boolean asserted(ExtractedPersonFact f) {
        return f.modality() == null || f.modality().isBlank()
                || StructuredFactGate.ASSERTED.equals(f.modality().trim().toLowerCase(java.util.Locale.ROOT));
    }

    /** Atlas 2.1: a quote the user did not actually say caps the confidence at medium — it is an inference. */
    static ExtractedPersonFact capped(ExtractedPersonFact f, String userContent) {
        boolean verified = f.quote() != null && !f.quote().isBlank()
                && StructuredFactGate.quoteFound(f.quote(), userContent);
        if (verified || !"high".equals(f.confidence())) {
            return f;
        }
        return new ExtractedPersonFact(f.name(), f.kind(), f.fact(), "medium", f.modality(), f.quote(),
                f.replaces(), f.retract());
    }

    /**
     * Review 2026-12-27, B1 (mezo-r36n9.485.47): a stored fact is retired only on the user's own words. The model's
     * {@code replaces} counts when the item is explicitly labelled asserted AND its quote stands in this message;
     * otherwise the item names nothing to retire — its own text, if it has one, is still kept as a new fact, and a bare
     * retraction does nothing. A retired person fact has no way back, so doubt keeps the old fact.
     */
    static ExtractedPersonFact retiringOnlyOnHisWords(ExtractedPersonFact f, String userContent) {
        if (f.replaces() == null) {
            return f;
        }
        boolean labelled = f.modality() != null
                && StructuredFactGate.ASSERTED.equals(f.modality().trim().toLowerCase(java.util.Locale.ROOT));
        boolean said = f.quote() != null && !f.quote().isBlank() && StructuredFactGate.quoteFound(f.quote(), userContent);
        if (labelled && said) {
            return f;
        }
        log.info("Person-fact replacement ignored — {}", labelled ? "its quote is not in the message" : "no asserted label");
        return new ExtractedPersonFact(f.name(), f.kind(), f.fact(), f.confidence(), f.modality(), f.quote(), null,
                f.retract());
    }

    /** Defensive parse: first '['..last ']' substring — a {@code FactExtractionService.parse} idióma. */
    private List<ExtractedPersonFact> parse(String raw) {
        int start = raw.indexOf('[');
        int end = raw.lastIndexOf(']');
        if (start < 0 || end <= start) {
            return List.of();
        }
        try {
            // item by item: one malformed optional field („replaces”: "1.", „retract”: "igen") names nothing and
            // costs nothing else of the answer
            List<ExtractedPersonFact> items = new ArrayList<>();
            for (tools.jackson.databind.JsonNode n : objectMapper.readTree(raw.substring(start, end + 1))) {
                if (!n.isObject()) {
                    continue;
                }
                tools.jackson.databind.JsonNode replaces = n.path("replaces");
                Integer number = replaces.isIntegralNumber() ? Integer.valueOf(replaces.intValue())
                        : replaces.isString() && replaces.asString().strip().matches("\\d{1,3}")
                                ? Integer.valueOf(replaces.asString().strip()) : null;
                tools.jackson.databind.JsonNode retract = n.path("retract");
                boolean withdrawn = retract.isBoolean() ? retract.booleanValue()
                        : retract.isString() && "true".equalsIgnoreCase(retract.asString().strip());
                items.add(new ExtractedPersonFact(text(n, "name"), text(n, "kind"), text(n, "fact"),
                        text(n, "confidence"), text(n, "modality"), text(n, "quote"), number, withdrawn));
            }
            return items;
        } catch (Exception e) {
            log.warn("Person-fact extraction answer was not parseable JSON — dropping: {}", AnswerLog.describe(raw, e));
            return List.of();
        }
    }

    private static String text(tools.jackson.databind.JsonNode item, String field) {
        tools.jackson.databind.JsonNode value = item.path(field);
        return value.isValueNode() && !value.isNull() ? value.asString() : null;
    }

    private static String oneLine(String text) {
        return text.replaceAll("[\\r\\n\\t\\p{Cc}]+", " ").strip();
    }

    /**
     * Atlas people memory (mezo-r36n9.485.29): the linked context of the structured request — the user's previous
     * message (context only) and the numbered ACTIVE facts of the persons named in this or the previous message, or
     * whose facts were captured from the previous message. Appends nothing when there is nothing; returns the list
     * the numbers refer to. Fail-open: a failed read leaves the request as the unlinked one.
     */
    private List<ListedFact> appendLinkedContext(StringBuilder transcript, PersonFactService facts,
            List<PersonFactService.KnownPerson> known, UUID userId, UUID userMessageId, String userContent) {
        try {
            String previous = null;
            UUID previousId = null;
            if (userMessageId != null) {
                AiMessageEntity current = messageRepository.findById(userMessageId)
                        .filter(m -> userId.equals(m.getCreatedBy())).orElse(null);
                AiMessageEntity before = current == null ? null : messageRepository
                        .findFirstByConversationIdAndRoleAndCreatedByAndDeletedFalseAndCreatedAtLessThanOrderByCreatedAtDesc(
                                current.getConversation().getId(), AiMessageEntity.ROLE_USER, userId,
                                current.getCreatedAt()).orElse(null);
                // a message written while learning was paused is no context either
                if (before != null && !before.isExtractionBlocked()
                        && !learningPause.isPausedRecord(userId, before.getCreatedAt())) {
                    String usable = oneLine(MemoryEvidence.usableText(before.getContent()));
                    if (!usable.isBlank()) {
                        previous = usable.length() > PREVIOUS_MAX_CHARS ? usable.substring(0, PREVIOUS_MAX_CHARS) + "…"
                                : usable;
                        previousId = before.getId();
                    }
                }
            }
            java.util.Set<UUID> people = new java.util.LinkedHashSet<>();
            mentionedIn(userId, userContent, known.size(), people);
            if (previous != null) {
                mentionedIn(userId, previous, known.size(), people);
                facts.bySourceRefs(userId, PersonFactEntity.SOURCE_CHAT_TURN, List.of(previousId.toString()))
                        .forEach(f -> people.add(f.getPersonId()));
            }
            if (previous != null) {
                transcript.append("\n\nELŐZMÉNY (a felhasználó előző üzenete — csak háttér, ebből új tényt nem "
                        + "veszel fel): ").append(previous);
            }
            Map<UUID, String> names = known.stream().collect(
                    Collectors.toMap(PersonFactService.KnownPerson::id, PersonFactService.KnownPerson::name, (a, b) -> a));
            List<ListedFact> listed = new ArrayList<>();
            StringBuilder lines = new StringBuilder();
            for (UUID personId : people) {
                if (!names.containsKey(personId)) {
                    continue; // a candidate / archived person: no facts are written for it
                }
                // a muted fact (include_in_prompt = false) is never sent to a model — here neither
                for (PersonFactEntity f : facts.byPerson(userId, personId).stream()
                        .filter(PersonFactEntity::isIncludeInPrompt).limit(FACTS_PER_PERSON).toList()) {
                    if (listed.size() >= FACTS_TOTAL) {
                        break;
                    }
                    listed.add(new ListedFact(f.getId(), personId));
                    lines.append('\n').append(listed.size()).append(". ").append(names.get(personId)).append(" — ")
                            .append(f.getKind()).append(" — ").append(oneLine(f.getFactText()));
                }
            }
            if (!listed.isEmpty()) {
                transcript.append("\n\nEDDIGI TÉNYEK:").append(lines);
            }
            return listed;
        } catch (RuntimeException e) {
            log.warn("Person-fact linked context skipped for user {}: {}", userId, e.toString());
            return List.of();
        }
    }

    /** The known persons a text names (name or alias, TextFold, at a word start — the mention detector's rule). */
    private void mentionedIn(UUID userId, String text, int max, java.util.Set<UUID> into) {
        MentionDetectionService detector = mentionDetection.getIfAvailable();
        if (detector == null) {
            return;
        }
        detector.matchActivePersons(userId, text, max).forEach(m -> into.add(m.id()));
    }

    /** Pontosan EGY aktív személyre illeszkedő név (név vagy alias, TextFold: kisbetű + ékezet
     *  nélkül — „Dori" = „Dóri") — különben eldobás. S8 óta ugyanaz a szabály, mint az éjszakai
     *  {@code PersonExtractionService.validFacts}-é. A {@code listed} kiegészítés (linked context): egy érvényes
     *  {@code replaces} (listázott szám, ugyanannak a személynek a ténye) a capture-be kerül; üres, de visszavonó
     *  elem ({@code retract} + érvényes {@code replaces}) csak a deaktiválást viszi. */
    private static PersonFactService.PersonFactCapture resolve(
            List<PersonFactService.KnownPerson> known, ExtractedPersonFact f, List<ListedFact> listed) {
        if (f.name() == null) {
            return null;
        }
        String needle = TextFold.fold(f.name().strip());
        List<PersonFactService.KnownPerson> matches = known.stream()
                .filter(p -> TextFold.fold(p.name()).equals(needle)
                        || p.aliases().stream().anyMatch(a -> TextFold.fold(a).equals(needle)))
                .toList();
        if (matches.size() != 1) {
            return null; // 0 = ismeretlen név (jelölt-út dolga), 2+ = kétértelmű — sosem találgatunk
        }
        UUID personId = matches.getFirst().id();
        UUID replaces = null;
        if (f.replaces() != null && f.replaces() >= 1 && f.replaces() <= listed.size()
                && listed.get(f.replaces() - 1).personId().equals(personId)) {
            replaces = listed.get(f.replaces() - 1).factId();
        }
        // „retract” says the corrected value is not to be kept (a one-off moved to another day) — its text is dropped
        boolean storable = f.fact() != null && !f.fact().isBlank() && PersonFactEntity.KINDS.contains(f.kind())
                && !Boolean.TRUE.equals(f.retract());
        if (!storable) {
            // nothing to save: only a named, valid replacement of a withdrawn fact is left to do
            return replaces != null && Boolean.TRUE.equals(f.retract())
                    ? new PersonFactService.PersonFactCapture(personId, f.kind(), null, f.confidence(), replaces)
                    : null;
        }
        return new PersonFactService.PersonFactCapture(personId, f.kind(), f.fact(), f.confidence(), replaces);
    }
}
