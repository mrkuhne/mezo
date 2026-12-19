package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import io.mrkuhne.mezo.feature.people.service.PersonFactService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.logging.AnswerLog;
import io.mrkuhne.mezo.techcore.text.TextFold;
import java.util.List;
import java.util.Objects;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.core.type.TypeReference;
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
            "modality":"asserted","quote":"..."}]""";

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
    /** Atlas 1.4 (user-only-evidence): Boop's reply out of the transcript, instructions refused in code. */
    private final io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties atlas;
    /** Atlas 2.4 (durable-jobs): the save transaction marks the turn's job done — a replay never saves twice. */
    private final MemoryJobs memoryJobs;

    /** Egy kinyert elem, ahogy az LLM visszaadja. */
    record ExtractedPersonFact(String name, String kind, String fact, String confidence, String modality,
                               String quote) {}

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
        String transcript = PromptPersona.USER_TURN_LABEL + evidence
                + (userOnly ? "" : "\nBoop: " + assistantContent)
                + "\n\nISMERT SZEMÉLYEK: " + names;
        String raw;
        try {
            raw = llmCallContextHolder.runWith(
                    new LlmCallContext("companion_person_fact_extract", "extract", null, null),
                    () -> companionLlm.complete(promptPersona.render(userId,
                            atlas.structuredExtraction() ? EXTRACTION_PROMPT + STRUCTURED_ADDENDUM : EXTRACTION_PROMPT),
                            transcript));
        } catch (Exception e) {
            log.warn("Person-fact extraction LLM call failed for user {}", userId, e);
            if (strict) {
                throw new SystemRuntimeErrorException(SystemMessage.error("COMPANION_MEMORY_JOB_MODEL_FAILED").build());
            }
            return 0;
        }
        ForgetVetoVectors relearnGuard = vetoVectors.getIfAvailable();
        boolean structured = atlas.structuredExtraction();
        List<PersonFactService.PersonFactCapture> captures = parse(raw).stream()
                .filter(f -> !structured || asserted(f))
                .map(f -> structured ? capped(f, evidence) : f)
                .map(f -> resolve(known, f))
                .filter(Objects::nonNull)
                .filter(c -> !userOnly || !MemoryEvidence.refusesCandidate(c.text()))
                .filter(c -> relearnGuard == null || !relearnGuard.relearns(userId, c.text()))
                .toList();
        if (captures.isEmpty()) {
            return 0;
        }
        // S8 (mezo-d6ivw.12): gate + save in ONE transaction — the gate's FOR SHARE must be held
        // until the capture commits, or a forget could slip in between.
        // Atlas 2.4: and an earlier run of this turn's job that already saved makes a replay save nothing
        Integer saved = transactionTemplate.execute(status -> extractionGate.isBlocked(userMessageId)
                || !memoryJobs.firstWrite(MemoryJobs.PERSON_FACT_EXTRACTION, userMessageId) ? 0
                : facts.capture(userId, PersonFactEntity.SOURCE_CHAT_TURN, userMessageId.toString(), captures).size());
        return saved == null ? 0 : saved;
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
        return new ExtractedPersonFact(f.name(), f.kind(), f.fact(), "medium", f.modality(), f.quote());
    }

    /** Defensive parse: first '['..last ']' substring — a {@code FactExtractionService.parse} idióma. */
    private List<ExtractedPersonFact> parse(String raw) {
        int start = raw.indexOf('[');
        int end = raw.lastIndexOf(']');
        if (start < 0 || end <= start) {
            return List.of();
        }
        try {
            return objectMapper.readValue(raw.substring(start, end + 1), new TypeReference<>() {});
        } catch (Exception e) {
            log.warn("Person-fact extraction answer was not parseable JSON — dropping: {}", AnswerLog.describe(raw, e));
            return List.of();
        }
    }

    /** Pontosan EGY aktív személyre illeszkedő név (név vagy alias, TextFold: kisbetű + ékezet
     *  nélkül — „Dori" = „Dóri") — különben eldobás. S8 óta ugyanaz a szabály, mint az éjszakai
     *  {@code PersonExtractionService.validFacts}-é. */
    private static PersonFactService.PersonFactCapture resolve(
            List<PersonFactService.KnownPerson> known, ExtractedPersonFact f) {
        if (f.name() == null || f.fact() == null || !PersonFactEntity.KINDS.contains(f.kind())) {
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
        return new PersonFactService.PersonFactCapture(
                matches.getFirst().id(), f.kind(), f.fact(), f.confidence());
    }
}
