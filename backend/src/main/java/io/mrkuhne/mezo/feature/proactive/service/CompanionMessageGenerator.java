package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.techcore.json.ModelJson;
import io.mrkuhne.mezo.feature.boop.repository.BoopBriefRepository;
import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.api.dto.WeightTrendResponse;
import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepLogEntity;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository;
import io.mrkuhne.mezo.feature.biometrics.weight.entity.WeightLogEntity;
import io.mrkuhne.mezo.feature.biometrics.weight.repository.WeightLogRepository;
import io.mrkuhne.mezo.feature.biometrics.weight.service.WeightTrendService;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.entity.DailySummaryEntity;
import io.mrkuhne.mezo.feature.companion.entity.RefsEnvelope;
import io.mrkuhne.mezo.feature.companion.flags.entity.CompanionFlagLogEntity;
import io.mrkuhne.mezo.feature.companion.flags.entity.FlagPayloadEnvelope;
import io.mrkuhne.mezo.feature.companion.flags.repository.CompanionFlagLogRepository;
import io.mrkuhne.mezo.feature.companion.flags.service.FlagKey;
import io.mrkuhne.mezo.feature.companion.memory.dto.ConsumerPolicy;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryContextBlock;
import io.mrkuhne.mezo.feature.companion.reflection.service.ReflectionDigestService;
import io.mrkuhne.mezo.feature.companion.repository.DailySummaryRepository;
import io.mrkuhne.mezo.feature.companion.service.ContextSnapshotAssembler;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.tools.CompanionToolRegistry;
import io.mrkuhne.mezo.feature.companion.tools.ToolCallAudit;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.people.entity.MentionEntity;
import io.mrkuhne.mezo.feature.people.entity.PersonEntity;
import io.mrkuhne.mezo.feature.people.repository.MentionRepository;
import io.mrkuhne.mezo.feature.people.repository.MentionSignal;
import io.mrkuhne.mezo.feature.people.repository.PersonRepository;
import io.mrkuhne.mezo.feature.people.service.PersonAffectTrend;
import io.mrkuhne.mezo.feature.people.service.PersonAffectTrendCalculator;
import io.mrkuhne.mezo.feature.proactive.config.ProactiveProperties;
import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEntity;
import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEnvelope;
import io.mrkuhne.mezo.feature.proactive.repository.CompanionMessageRepository;
import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.logging.AnswerLog;
import java.math.BigDecimal;
import java.time.DayOfWeek;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.interceptor.TransactionAspectSupport;
import tools.jackson.databind.ObjectMapper;

/**
 * Companion-feed morning-kind generator (spec §3): the day's FIRST message, generated before
 * sleep/weight logging — its gather must not carry biometric state at all (a prompt prohibition
 * alone is not enough, so the gather is stripped at the source via {@link
 * ContextSnapshotAssembler#renderWithoutBiometrics}). Same idiom as the other companion-feed
 * generators (pure-code gather -> ONE cheap-tier LLM call -> defensive parse -> bounds-checked ref
 * resolution -> saveAndFlush); no summaries in the window or a broken answer ⇒ NO row (honest
 * absence). Existing row ⇒ returned untouched (idempotent).
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.PROACTIVE_SWITCH},
        havingValue = "true")
public class CompanionMessageGenerator {

    /** Prompt prefix the fake LLM dispatches on — MIRRORED as a literal in FakeCompanionLlm
     *  (a companion→proactive import would be a new package cycle). Keep the two in sync. */
    public static final String MORNING_MARKER = "REGGELI-ELIGAZITAS-FELADAT";

    /** mezo-m4m0: every feed prose template carries {@link PromptPersona#VOICE_HU}'s
     *  informal-register rule. The feed was the only prose family with NO register rule at all
     *  (five non-feed prose prompts already pinned it inline), so its register was model chance —
     *  and one card shipped in formal address between two informal ones. Appended INSIDE the
     *  instruction body: the marker prefix the fake LLM dispatches on must stay byte-identical,
     *  and the strict-JSON contract must stay the LAST instruction. Package-private (the
     *  {@code MemoirGenerator#PROMPT} precedent) so {@code CompanionFeedPromptTest} can pin all
     *  three properties without a Spring context. */
    static final String MORNING_PROMPT = MORNING_MARKER + "\n"
            + "Írj rövid magyar reggeli eligazítást {{NÉV}} számára a mai napra, kizárólag a megadott "
            + "tényadatokból. Ez a nap ELSŐ üzenete, még az alvás és a testsúly rögzítése ELŐTT "
            + "készül: (1) az éjszakai alvásról és a testsúlyról/súlytrendről NE írj — azokról "
            + "külön üzenet szól majd, amint {{NÉV}} rögzítette őket; (2) fókusz: a mai terv "
            + "(edzés, kalóriakeret, gyógyszer) és a hét trendje; (3) zárd 2-3 konkrét, apró "
            + "fókuszponttal; (4) számot vagy adatot kitalálni tilos; (5) gyógyszer adagolására "
            + "vonatkozó változtatást SOHA ne javasolj — az orvosi döntés; (6) az életcéljaira "
            + "támogatóan utalhatsz, de a ha–akkor tervek emlékeztetőit külön "
            + "értesítés viszi — azok szövegét NE ismételd."
            + PromptPersona.VOICE_HU
            + " Válaszolj KIZÁRÓLAG szigorú JSON-nal, markdown nélkül, pontosan ebben a formában: "
            + "{\"eyebrow\": \"egysoros fejléc\", \"body\": [\"bekezdés\", ...], "
            + "\"refIndexes\": [a felhasznált HIVATKOZÁS-JELÖLTEK sorszámai]}";

    /** Morning ref candidates — deliberately NO WeightTrend / Sleep (spec §3). The list is
     *  hardcoded; the DATA behind it is not, so it only ever reaches the model through
     *  {@link #presentCandidates} (mezo-4jux). */
    static final List<CompanionMessageEnvelope.Ref> MORNING_CANDIDATES = List.of(
            new CompanionMessageEnvelope.Ref("Goal", "cél"),
            new CompanionMessageEnvelope.Ref("Workout", "edzés"),
            new CompanionMessageEnvelope.Ref("FuelDay", "mai üzemanyag"),
            new CompanionMessageEnvelope.Ref("Medication", "gyógyszer"));

    /** Prompt prefix the fake LLM dispatches on — MIRRORED as a literal in FakeCompanionLlm
     *  (see {@link #MORNING_MARKER}'s doc for the cycle rationale). */
    public static final String SLEEP_MARKER = "ALVAS-REAKCIO-FELADAT";

    static final String SLEEP_PROMPT = SLEEP_MARKER + "\n"
            + "{{NÉV}} most rögzítette a ma éjszakai alvását. Írj rövid magyar reakciót "
            + "társ-szemszögből, kizárólag a megadott tényadatokból: (1) értékeld a MOST RÖGZÍTETT "
            + "ALVÁS blokk adatait (időtartam, minőség) a cél és a szokásos mintázat tükrében; "
            + "(2) mondd ki, mit jelent ez a mai napra (edzés, fókusz, energia); (3) ha volt már "
            + "MAI KORÁBBI ÜZENET, ne ismételd. Számot kitalálni tilos; gyógyszer-adagolás "
            + "változtatást SOHA ne javasolj."
            + PromptPersona.VOICE_HU
            + " Válaszolj KIZÁRÓLAG szigorú JSON-nal: "
            + "{\"eyebrow\": \"egysoros fejléc\", \"body\": [\"bekezdés\", ...], "
            + "\"refIndexes\": [a felhasznált HIVATKOZÁS-JELÖLTEK sorszámai]}";

    /** Prompt prefix the fake LLM dispatches on — MIRRORED as a literal in FakeCompanionLlm. */
    public static final String WEIGHT_MARKER = "SULY-REAKCIO-FELADAT";

    static final String WEIGHT_PROMPT = WEIGHT_MARKER + "\n"
            + "{{NÉV}} most mérte meg a testsúlyát. Írj rövid magyar reakciót társ-szemszögből, "
            + "kizárólag a megadott tényadatokból: (1) a MOST RÖGZÍTETT MÉRÉS a kiindulópont — a "
            + "trendérték (EWMA) simított szám, a kettőt ne keverd össze, és a mérést nevezd "
            + "mérésnek, a trendet trendnek; (2) helyezd a mérést a heti trend és a cél "
            + "kontextusába; (3) egyetlen mérésből messzemenő következtetést ne vonj le; (4) ha "
            + "volt már MAI KORÁBBI ÜZENET, ne ismételd. Számot kitalálni tilos; gyógyszer-"
            + "adagolás változtatást SOHA ne javasolj."
            + PromptPersona.VOICE_HU
            + " Válaszolj KIZÁRÓLAG szigorú JSON-nal: "
            + "{\"eyebrow\": \"egysoros fejléc\", \"body\": [\"bekezdés\", ...], "
            + "\"refIndexes\": [a felhasznált HIVATKOZÁS-JELÖLTEK sorszámai]}";

    static final List<CompanionMessageEnvelope.Ref> SLEEP_CANDIDATES = List.of(
            new CompanionMessageEnvelope.Ref("Sleep", "ma éjszakai alvás"),
            new CompanionMessageEnvelope.Ref("Goal", "cél"),
            new CompanionMessageEnvelope.Ref("Workout", "mai edzés"));

    static final List<CompanionMessageEnvelope.Ref> WEIGHT_CANDIDATES = List.of(
            new CompanionMessageEnvelope.Ref("WeightTrend", "súlytrend"),
            new CompanionMessageEnvelope.Ref("Goal", "cél"),
            new CompanionMessageEnvelope.Ref("FuelDay", "mai üzemanyag"));

    /**
     * mezo-4jux: per hardcoded candidate, the snapshot literal that introduces THAT source's own
     * datum in the rendered {@link ContextSnapshotAssembler} block — the seam {@link
     * #presentCandidates} reads presence from.
     *
     * <p>Why this exists: the three lists above were offered to the model whole, whatever the
     * snapshot actually contained. So a morning card whose body correctly said "Gyógyszerre
     * vonatkozó adat nincs rögzítve" (the snapshot had honestly rendered {@code [Gyógyszer] nincs
     * adat}) still shipped a "Gyógyszer ×1" chip in its "Amire épült" row. A grounding row that
     * can assert a provenance the snapshot explicitly denied is unfalsifiable — and letting the
     * user audit where a claim came from is its only purpose.
     *
     * <p>The Memory and Pattern refs the morning path appends are already presence-derived: they
     * are built FROM the rows that rendered, so they cannot exist without their source. This map
     * gives the hardcoded lists the SAME property instead of a second mechanism.
     *
     * <p>Every probe starts a line: his own words are folded into the line of their fact, so nothing he writes can
     * start one (mezo-r36n9.585).
     *
     * <p>Keyed by ref kind, so a candidate kind shared across lists ({@code Goal}, {@code
     * FuelDay}) has ONE probe. A kind with no entry here is treated as absent — a new hardcoded
     * candidate must declare where its data renders before it can ever be cited.
     */
    static final Map<String, String> SNAPSHOT_PROBES = Map.of(
            "Goal", "\n- " + StandingType.GOAL.label() + ": ",
            "Workout", "\n- " + StandingType.MESOCYCLE.label() + ": ",
            "FuelDay", "\n[Mai üzemanyag] ",
            "Medication", "\n- " + StandingType.MEDICATION.label() + ": ",
            "Sleep", "\n- Alvás a megelőző éjjel",
            "WeightTrend", "\n- " + StandingType.WEIGHT_TREND.label() + ": ");

    /** Prompt prefix the fake LLM dispatches on — the retired heartbeat generator's original
     *  marker/sentinel ({@code [fake-heartbeat:…]} in {@code FakeCompanionLlm}), reused verbatim
     *  so no new fake-LLM wiring is needed for the window kinds (midday/evening). */
    public static final String WINDOW_MARKER = "NAPKOZBENI-JEGYZET-FELADAT";

    static final String WINDOW_PROMPT = WINDOW_MARKER + "\n"
            + "Írj magyar napközbeni jegyzetet {{NÉV}} számára társ-szemszögből, 2-4 rövid bekezdésben, "
            + "kizárólag a megadott tényadatokból és a te eszközeidből (tool-hívások) származó "
            + "adatokból. Az ABLAK blokk mondja meg a jegyzet fajtáját: "
            + "- déli (nudge): (1) a nap EDDIGI állapota konkrét számokkal (ami már MEGTÖRTÉNT: "
            + "edzés, bevitel a célhoz képest, alvás ha van); (2) mi JÖN MÉG MA (edzés, étkezési "
            + "keret); (3) ha ma még hiányzik egy szokásos napló (check-in, alvás, testsúly), ezt "
            + "mondd ki egy mondatban; (4) 1-2 konkrét, cselekvési szintű fókuszpont a hátralévő "
            + "időre. "
            + "- esti (closing): zárd a napot 1-2 konkrét megfigyeléssel a mai tényleges adataiból "
            + "(mit sikerült, miben maradt el a célhoz képest) + egy rövid tanulság a holnapi napra. "
            + "Szabályok: "
            + "- Konkrét számot CSAK akkor idézhetsz, ha az a megadott pillanatképből vagy egy "
            + "tool-válaszból származik; kitalálni tilos. "
            + "- A pillanatkép „Terv:” kezdetű bejegyzései TERVEK, nem tények: edzést, sportot vagy futást CSAK "
            + "akkor írhatsz megtörténtnek, ha a \"Ma eddig naplózva\" sor vagy egy tool-válasz "
            + "igazolja. Ha nincs igazolva, a nap hátralévő feladataként beszélj róla. "
            + "- Ha a pillanatkép egy adatpontot nem ad meg pontosan (pl. mai edzésterv, "
            + "makró-maradék, alvási fázisok), hívd meg a megfelelő eszközt, mielőtt írsz. "
            + "- Ha van HIDRATÁCIÓ blokk, legfeljebb EGY tárgyilagos mondatot szánj rá a blokk "
            + "számaival; se szemrehányás, se felszólítás, és más blokk számait ne keverd bele. "
            + "- Ha van NAPLÓZÁSI SZOKÁS blokk, a (3) pont NEM alkalmazható úgy, mintha a hiányzó "
            + "napló elmaradt evést vagy tevékenységet jelentene: ez a felhasználó utólag "
            + "rögzít. Legfeljebb EGY semleges mondat lehet róla, szemrehányás és "
            + "felszólítás nélkül. "
            + "- Ha van MAI KORÁBBI ÜZENETEK blokk, annak tartalmát NE ismételd. "
            + "- Gyógyszer adagolására vonatkozó változtatást SOHA ne javasolj — az orvosi döntés. "
            + "- Sima folyószöveg, markdown és felsorolás nélkül."
            + PromptPersona.VOICE_HU;

    /** Emberek S6 (mezo-06o0.8) — a fake LLM erre a prefixre diszpécsel. */
    public static final String PEOPLE_MARKER = "EMBEREK-ESZREVETEL-FELADAT";

    static final String PEOPLE_PROMPT = PEOPLE_MARKER + "\n"
            + "Írj EGYETLEN rövid magyar mondatot {{NÉV}} számára társ-szemszögből az emberi köréről, "
            + "kizárólag a megadott heti összesítésből. "
            + "Szabályok: "
            + "- Pontosan egy mondat, legfeljebb 22 szó, sima folyószöveg. "
            + "- Csak azt állítsd, amit az összesítés kimond; nevet, számot kitalálni tilos. "
            + "- Ha valakinél lefelé fordult a hangulat vagy elhallgatott, azt emeld ki — "
            + "  ez a mondat arra való, hogy {{NÉV}} észrevegye, kire érdemes ránéznie. "
            + "- Ne adj utasítást és ne moralizálj; egy megfigyelés, nem feladat."
            + PromptPersona.VOICE_HU
            + " Válaszolj KIZÁRÓLAG szigorú JSON-nal, markdown nélkül, pontosan ebben a formában: "
            + "{\"eyebrow\": \"egysoros fejléc\", \"body\": [\"a mondat\"], "
            + "\"refIndexes\": [a felhasznált HIVATKOZÁS-JELÖLTEK sorszámai]}";

    // mezo-a64t: display precision belongs to the QUANTITY, not to the call site — a body weight
    // (measurement AND smoothed trend) is one decimal, a weekly rate two. Both bindings live in
    // ToolText.huWeight/huRate, so this reaction message and the snapshot sitting beside it in the
    // same prompt cannot render one figure two ways.

    record ParsedMessage(String eyebrow, List<String> body, List<Integer> refIndexes) {
    }

    private final CompanionMessageRepository companionMessageRepository;
    /** Atlas 4.2 (sensitivity-gate): what a message Atlas starts may carry. */
    private final SensitivityGate gate;
    private final DailySummaryRepository dailySummaryRepository;
    private final ContextSnapshotAssembler contextSnapshotAssembler;
    private final KnowledgeFactService knowledgeFactService;
    private final CompanionLlm companionLlm;
    private final CompanionToolRegistry toolRegistry;
    private final LlmCallContextHolder llmCallContextHolder;
    private final ProactiveProperties properties;
    private final ObjectMapper objectMapper;
    private final SleepLogRepository sleepLogRepository;
    private final WeightLogRepository weightLogRepository;
    private final WeightTrendService weightTrendService;
    private final PersonRepository personRepository;
    private final MentionRepository mentionRepository;
    private final PersonAffectTrendCalculator affectTrendCalculator;
    private final PromptPersona promptPersona;
    private final CompanionFlagLogRepository companionFlagLogRepository;
    private final HydrationShortfallProbe hydrationShortfallProbe;
    private final RetroLoggingProbe retroLoggingProbe;
    /** Reflexió S4 (mezo-eq85.4): the reflection beans are {@code REFLECTION_SWITCH}-gated while
     *  this generator is not, so the digest can only be reached lazily. Absent ⇒ the morning
     *  message is exactly the pre-S4 one. The dependency runs proactive → companion, the direction
     *  ArchUnit's {@code feature_slices_are_cycle_free} allows. */
    private final ObjectProvider<ReflectionDigestService> reflectionDigestService;
    /** Memória mindenhol S7 (mezo-eq85.7): same lazy idiom as {@link #reflectionDigestService} —
     *  the memory-platform beans are {@code COMPANION_SWITCH}-gated while this generator is not
     *  (it also runs with companion off), so the bean can be absent. Absent ⇒ every message ships
     *  exactly as it did pre-S7, with no {@code [Hosszú távú memória]} block. */
    private final ObjectProvider<MemoryContextBlock> memoryContextBlock;
    private final ObjectProvider<FeedGenerationService> contextualFeed;
    /** Emlékezet S5 (mezo-d6ivw.5): the proactive apropó matcher — plain (ungated) bean, guards
     *  its own kinds internally so every caller here stays dumb about which kinds qualify. */
    private final ProactiveMemoryBlock proactiveMemoryBlock;
    private final BoopBriefRepository boopBriefRepository;

    /**
     * Generates (or returns the existing) morning message for one day. Returns null when there
     * is no narrative memory in the window or the answer is unusable — the caller renders honest
     * absence.
     */
    @Transactional
    public CompanionMessageEntity generateMorning(UUID userId, LocalDate date) {
        CompanionMessageEntity existing = companionMessageRepository
                .findByCreatedByAndMessageDateAndKind(userId, date, CompanionMessageEntity.KIND_MORNING)
                .orElse(null);
        if (existing != null) {
            return existing;
        }
        List<DailySummaryEntity> past = dailySummaryRepository
                .findByCreatedByAndSummaryDateGreaterThanEqualOrderBySummaryDateDesc(
                        userId, date.minusDays(properties.feed().pastDays()));
        Optional<ProactiveMemoryBlock.Apropo> apropo =
                proactiveMemoryBlock.apropo(userId, date, CompanionMessageEntity.KIND_MORNING);
        if (contextualFeed.getIfAvailable() != null) {
            if (!hasSomethingToSay(userId, date)) return null;
            String facts = past.stream().filter(p -> !p.getSummaryDate().isAfter(date))
                    .map(p -> FeedDays.head(p.getSummaryDate(), date) + gate.startedByAtlas(userId, p))
                    .collect(Collectors.joining("\n"));
            var digest = reflectionDigest(userId, date);
            CompanionMessageEntity generated = generateContextual(userId, date, "morning",
                    facts + missedWorkoutsBlock(userId, date) + apropo.map(ProactiveMemoryBlock.Apropo::block).orElse("")
                            + (digest == null ? "" : "\nÉszrevétel: " + digest.sentence()));
            if (generated != null) {
                apropo.ifPresent(a -> proactiveMemoryBlock.recordUse(
                        userId, date, CompanionMessageEntity.KIND_MORNING, a));
            }
            return generated;
        }
        if (past.isEmpty()) {
            log.debug("No daily summaries for {} in the {}-day window before {} — no morning message",
                    userId, properties.feed().pastDays(), date);
            return null;
        }
        StringBuilder payload = new StringBuilder();
        String snapshot = contextSnapshotAssembler.renderWithoutBiometrics(userId, date);
        payload.append(snapshot);
        // mezo-4jux: seeded from the SNAPSHOT's presence, so a source that rendered as absent is
        // never offered — the model cannot cite what it was not given.
        List<CompanionMessageEnvelope.Ref> candidates =
                new ArrayList<>(presentCandidates(MORNING_CANDIDATES, snapshot));
        payload.append(knowledgeFactService.renderPromptBlock(userId));
        apropo.ifPresent(a -> payload.append(a.block()));
        payload.append("\n\nKORÁBBI NAPOK (legfrissebb elöl):\n");
        for (DailySummaryEntity summary : past) {
            String narrative = gate.startedByAtlas(userId, summary);
            if (narrative.isBlank()) {
                continue; // Atlas 4.2: nothing of that day belongs in a message Atlas starts
            }
            payload.append("- ").append(FeedDays.head(summary.getSummaryDate(), date))
                    .append(narrative).append('\n');
            candidates.add(new CompanionMessageEnvelope.Ref(
                    "Memory", summary.getSummaryDate().toString()));
        }
        payload.append(missedWorkoutsBlock(userId, date));
        ReflectionDigestService.Digest digest = reflectionDigest(userId, date);
        if (digest != null) {
            payload.append("\n\nÉSZREVÉTEL (egy mondatban utalj rá, ha illik a napba):\n")
                    .append(digest.sentence());
            candidates.add(new CompanionMessageEnvelope.Ref("Pattern", digest.title()));
        }
        String lastDay = past.stream().map(p -> gate.startedByAtlas(userId, p)).filter(n -> !n.isBlank())
                .findFirst().orElse("");
        String morningQuery = whatTheMorningIsAbout(snapshot) + "\n" + firstChars(lastDay, 300);
        MemoryContextBlock.Rendered mem =
                memoryBlock(userId, date, morningQuery, CompanionMessageEntity.KIND_MORNING, null);
        payload.append(mem.block());
        candidates.addAll(memoryRefCandidates(mem));
        payload.append("\nHIVATKOZÁS-JELÖLTEK (a refIndexes ezekre mutat):\n");
        for (int i = 0; i < candidates.size(); i++) {
            CompanionMessageEnvelope.Ref ref = candidates.get(i);
            payload.append(i).append(": [").append(ref.kind()).append("] ")
                    .append(ref.label()).append('\n');
        }

        String answer = llmCallContextHolder.runWith(
                LlmCallContext.of(AiFeature.MESSAGE, "morning"),
                () -> companionLlm.complete(promptPersona.render(userId, MORNING_PROMPT),
                        gate.startedByAtlas(payload.toString())));
        ParsedMessage parsed = parse(answer, CompanionMessageEntity.KIND_MORNING);
        if (parsed == null || parsed.eyebrow() == null || parsed.eyebrow().isBlank()
                || parsed.body() == null || parsed.body().isEmpty()) {
            log.warn("Unusable morning-message answer for {} on {} — no row persisted", userId, date);
            return null;
        }
        List<CompanionMessageEnvelope.Ref> resolvedRefs =
                new ArrayList<>(resolveRefs(parsed.refIndexes(), candidates));
        // mezo-d6ivw.5: code decides provenance, not the model — the apropó ref is appended
        // unconditionally when an apropó fired, regardless of whether the model's own
        // refIndexes cited it.
        apropo.ifPresent(a -> {
            if (!resolvedRefs.contains(a.ref())) {
                resolvedRefs.add(a.ref());
            }
        });
        CompanionMessageEntity message = new CompanionMessageEntity();
        message.setCreatedBy(userId);
        message.setMessageDate(date);
        message.setKind(CompanionMessageEntity.KIND_MORNING);
        message.setContent(new CompanionMessageEnvelope(parsed.eyebrow(), parsed.body(), resolvedRefs));
        message.setGeneratedAt(Instant.now().truncatedTo(ChronoUnit.MICROS));
        CompanionMessageEntity saved = companionMessageRepository.saveAndFlush(message);
        apropo.ifPresent(a -> proactiveMemoryBlock.recordUse(userId, date, CompanionMessageEntity.KIND_MORNING, a));
        return saved;
    }

    /**
     * Writes the day's morning message again in place of the one there (mezo-r36n9.595); null, with the old one kept,
     * when no new one could be made. The old one is gone before the call, so the model is not told it already said this.
     */
    @Transactional
    public CompanionMessageEntity regenerateMorning(UUID userId, LocalDate date) {
        companionMessageRepository
            .findByCreatedByAndMessageDateAndKind(userId, date, CompanionMessageEntity.KIND_MORNING)
            .ifPresent(companionMessageRepository::delete);
        companionMessageRepository.flush();
        CompanionMessageEntity made = generateMorning(userId, date);
        if (made == null) {
            TransactionAspectSupport.currentTransactionStatus().setRollbackOnly();
        }
        return made;
    }

    /**
     * Reflexió S4 (mezo-eq85.4, spec §6): what last night decided about the user's own hypotheses,
     * as one deterministic sentence — or null when Reflexió is off, the night decided nothing, or
     * the digest could not be built. Null is ALWAYS an acceptable answer here: the morning message
     * is the product, the digest is a garnish, so a digest failure must never cost the user their
     * briefing. {@link ReflectionDigestService#digestEntryFor} runs in its OWN {@code REQUIRES_NEW}
     * transaction and swallows its own failures, so a broken digest can neither mark THIS method's
     * transaction rollback-only nor poison its session; this catch is the second belt, for
     * anything that still escapes (bean lookup, proxy creation, the inner commit).
     */
    private ReflectionDigestService.Digest reflectionDigest(UUID userId, LocalDate date) {
        ReflectionDigestService service = reflectionDigestService.getIfAvailable();
        if (service == null) {
            return null;
        }
        try {
            return service.digestEntryFor(userId, date).orElse(null);
        } catch (Exception e) {
            log.warn("Reflection digest unavailable for {} on {} — morning message ships without it",
                    userId, date, e);
            return null;
        }
    }

    /**
     * S4 (bd mezo-d58h.4, spec §4 row 3): a live {@code missed_workouts} raise as a FACT block for
     * the morning briefing — "no more blind cheering". Reads the raise's OWN frozen payload
     * (append-only flag log), never re-deriving the rule, and only inside the same lookback window
     * the briefing already uses for daily summaries, so an ancient raise cannot keep scolding.
     * Package-private: {@code CompanionMessageMissedWorkoutsIT} asserts it directly rather than
     * trying to read prompt text back out of a scripted answer.
     */
    String missedWorkoutsBlock(UUID userId, LocalDate date) {
        Instant windowStart = date.minusDays(properties.feed().pastDays())
                .atStartOfDay(ZoneId.systemDefault()).toInstant();
        return companionFlagLogRepository
                .findFirstByCreatedByAndFlagKeyAndDeletedFalseOrderByCreatedAtDesc(
                        userId, FlagKey.MISSED_WORKOUTS)
                .filter(row -> !row.getCreatedAt().isBefore(windowStart))
                .map(CompanionFlagLogEntity::getPayload)
                .map(FlagPayloadEnvelope::missedWorkouts)
                .filter(Objects::nonNull)
                .map(mw -> "\nKIMARADT EDZÉSEK (tény — ne dicsérj vakon, de ne is szidj):\n"
                        + "- leghosszabb kihagyott sorozat: " + mw.longestMissedRun()
                        + " egymást követő tervezett nap\n"
                        + (mw.missedDays() == null || mw.missedDays().isEmpty()
                                ? ""
                                : "- kimaradt napok: " + String.join(", ", mw.missedDays()) + "\n"))
                .orElse("");
    }

    /**
     * Generates (or returns the existing) sleep-reaction message for one day. The freshly logged
     * sleep row IS the grounding event — no daily-summary window gate. Returns null when there is
     * no fresh sleep log (latest log missing, or not dated today/yesterday) or the answer is
     * unusable — the caller renders honest absence.
     */
    @Transactional
    public CompanionMessageEntity generateSleepReaction(UUID userId, LocalDate date) {
        CompanionMessageEntity existing = companionMessageRepository
                .findByCreatedByAndMessageDateAndKind(userId, date, CompanionMessageEntity.KIND_SLEEP)
                .orElse(null);
        if (existing != null) {
            return existing;
        }
        SleepLogEntity sleep = sleepLogRepository
                .findFirstByCreatedByAndDeletedFalseOrderByDateDesc(userId).orElse(null);
        if (sleep == null || !sleep.getDate().isAfter(date.minusDays(2))) {
            log.debug("No fresh sleep log for {} on {} — no sleep-reaction message", userId, date);
            return null;
        }
        if (contextualFeed.getIfAvailable() != null) {
            return generateContextual(userId, date, "sleep", "");
        }
        String snapshot = contextSnapshotAssembler.render(AiFeature.MESSAGE, userId, date);
        List<CompanionMessageEnvelope.Ref> candidates =
                new ArrayList<>(presentCandidates(SLEEP_CANDIDATES, snapshot));
        StringBuilder payload = new StringBuilder();
        payload.append(snapshot);
        payload.append(knowledgeFactService.renderPromptBlock(userId));
        payload.append(earlierMessagesBlock(userId, date));
        // mezo-b6zt: the quality scale is the CONTRACT's 1..10 (api/feature/sleep/sleep.yml) and
        // what the FE selector offers. The "/5" that stood here turned a quality of 8 into the
        // impossible "8/5", and the model echoed "a minőségét 8/5-re értékelted" back to the user.
        String sleepLine = ToolText.num(sleep.getDurationH()) + " h"
                + (sleep.getQuality() != null ? ", minőség " + ToolText.sleepQuality(sleep.getQuality()) : "")
                + (sleep.getAwakenings() != null ? ", ébredések: " + sleep.getAwakenings() : "");
        payload.append("\n\nMOST RÖGZÍTETT ALVÁS (").append(sleep.getDate()).append("): ").append(sleepLine);
        String sleepQuery = "alvás " + sleepLine + freeTextSuffix(sleep.getNotes());
        MemoryContextBlock.Rendered mem = memoryBlock(
                userId, date, sleepQuery, CompanionMessageEntity.KIND_SLEEP, null);
        payload.append(mem.block());
        candidates.addAll(memoryRefCandidates(mem));
        appendCandidates(payload, candidates);

        String answer = llmCallContextHolder.runWith(
                LlmCallContext.of(AiFeature.MESSAGE, "sleep"),
                () -> companionLlm.complete(promptPersona.render(userId, SLEEP_PROMPT),
                        gate.startedByAtlas(payload.toString())));
        ParsedMessage parsed = parse(answer, CompanionMessageEntity.KIND_SLEEP);
        if (parsed == null || parsed.eyebrow() == null || parsed.eyebrow().isBlank()
                || parsed.body() == null || parsed.body().isEmpty()) {
            log.warn("Unusable sleep-reaction answer for {} on {} — no row persisted", userId, date);
            return null;
        }
        CompanionMessageEntity message = new CompanionMessageEntity();
        message.setCreatedBy(userId);
        message.setMessageDate(date);
        message.setKind(CompanionMessageEntity.KIND_SLEEP);
        message.setContent(new CompanionMessageEnvelope(
                parsed.eyebrow(), parsed.body(), resolveRefs(parsed.refIndexes(), candidates)));
        message.setGeneratedAt(Instant.now().truncatedTo(ChronoUnit.MICROS));
        return companionMessageRepository.saveAndFlush(message);
    }

    /**
     * Generates (or returns the existing) weight-reaction message for one day. The freshly logged
     * weigh-in IS the grounding event — no daily-summary window gate. Returns null when there is
     * no weigh-in dated exactly {@code date}, or the answer is unusable — the caller renders
     * honest absence.
     */
    @Transactional
    public CompanionMessageEntity generateWeightReaction(UUID userId, LocalDate date) {
        CompanionMessageEntity existing = companionMessageRepository
                .findByCreatedByAndMessageDateAndKind(userId, date, CompanionMessageEntity.KIND_WEIGHT)
                .orElse(null);
        if (existing != null) {
            return existing;
        }
        WeightLogEntity weight = weightLogRepository
                .findFirstByCreatedByAndDeletedFalseOrderByDateDescCreatedAtDesc(userId).orElse(null);
        if (weight == null || !weight.getDate().equals(date)) {
            log.debug("No today's weigh-in for {} on {} — no weight-reaction message", userId, date);
            return null;
        }
        if (contextualFeed.getIfAvailable() != null) {
            return generateContextual(userId, date, "weight", "");
        }
        String snapshot = contextSnapshotAssembler.render(AiFeature.MESSAGE, userId, date);
        List<CompanionMessageEnvelope.Ref> candidates =
                new ArrayList<>(presentCandidates(WEIGHT_CANDIDATES, snapshot));
        StringBuilder payload = new StringBuilder();
        payload.append(snapshot);
        payload.append(knowledgeFactService.renderPromptBlock(userId));
        payload.append(earlierMessagesBlock(userId, date));
        WeightTrendResponse trend = weightTrendService.computeTrend(userId);
        // mezo-a64t: these three figures are the ones the model QUOTES BACK, so they render with
        // ToolText.huNum (Hungarian comma, fixed precision), not the locale-independent, unrounded
        // ToolText.num every parse-only payload uses. The card read "A mai mérésed 83.3 kg volt …
        // a heti súlytrended (83.694 kg) alatt van, ami heti -0.244 kg-os csökkenést mutat":
        // decimal POINTS inside Hungarian prose and a raw EWMA at gram precision. Precision is
        // per QUANTITY — a weight 1 decimal, a weekly rate 2 — never per call site.
        String trendLine = ToolText.huWeight(weight.getWeightKg()) + " kg"
                + (trend.getLatestTrendKg() != null
                        ? "; trendérték (EWMA, simított): "
                                + ToolText.huWeight(trend.getLatestTrendKg()) + " kg" : "")
                + (trend.getWeeklyRateKgPerWeek() != null
                        ? ", heti " + ToolText.huRate(trend.getWeeklyRateKgPerWeek()) + " kg" : "");
        payload.append("\n\nMOST RÖGZÍTETT MÉRÉS (").append(weight.getDate()).append("): ").append(trendLine);
        String weightQuery = "súly " + trendLine + freeTextSuffix(weight.getNote());
        MemoryContextBlock.Rendered mem = memoryBlock(
                userId, date, weightQuery, CompanionMessageEntity.KIND_WEIGHT, null);
        payload.append(mem.block());
        candidates.addAll(memoryRefCandidates(mem));
        appendCandidates(payload, candidates);

        String answer = llmCallContextHolder.runWith(
                LlmCallContext.of(AiFeature.MESSAGE, "weight"),
                () -> companionLlm.complete(promptPersona.render(userId, WEIGHT_PROMPT),
                        gate.startedByAtlas(payload.toString())));
        ParsedMessage parsed = parse(answer, CompanionMessageEntity.KIND_WEIGHT);
        if (parsed == null || parsed.eyebrow() == null || parsed.eyebrow().isBlank()
                || parsed.body() == null || parsed.body().isEmpty()) {
            log.warn("Unusable weight-reaction answer for {} on {} — no row persisted", userId, date);
            return null;
        }
        CompanionMessageEntity message = new CompanionMessageEntity();
        message.setCreatedBy(userId);
        message.setMessageDate(date);
        message.setKind(CompanionMessageEntity.KIND_WEIGHT);
        message.setContent(new CompanionMessageEnvelope(
                parsed.eyebrow(), parsed.body(), resolveRefs(parsed.refIndexes(), candidates)));
        message.setGeneratedAt(Instant.now().truncatedTo(ChronoUnit.MICROS));
        return companionMessageRepository.saveAndFlush(message);
    }

    /**
     * Generates (or returns the existing) window message (midday/evening) for one day. Ported
     * from the retired heartbeat generator: same window prompt and summary-emptiness gate, but the
     * "MAI BRIEFING" dedupe block is replaced by {@link #earlierMessagesBlock} (which now covers
     * morning/sleep/weight/midday), and the flat prose answer is wrapped as a
     * {@link CompanionMessageEnvelope} with a code-set eyebrow (no JSON parse, no refs). Returns
     * null when there is no daily summary in the window or the answer is blank — honest absence.
     */
    @Transactional
    public CompanionMessageEntity generateWindow(UUID userId, LocalDate date, String kind) {
        CompanionMessageEntity existing = companionMessageRepository
                .findByCreatedByAndMessageDateAndKind(userId, date, kind)
                .orElse(null);
        if (existing != null) {
            return existing;
        }
        List<DailySummaryEntity> past = dailySummaryRepository
                .findByCreatedByAndSummaryDateGreaterThanEqualOrderBySummaryDateDesc(
                        userId, date.minusDays(properties.feed().pastDays()));
        Optional<ProactiveMemoryBlock.Apropo> apropo = proactiveMemoryBlock.apropo(userId, date, kind);
        if (contextualFeed.getIfAvailable() != null) {
            if (!hasSomethingToSay(userId, date)) return null;
            String facts = past.stream().filter(p -> !p.getSummaryDate().isAfter(date))
                    .map(p -> FeedDays.head(p.getSummaryDate(), date) + gate.startedByAtlas(userId, p))
                    .collect(Collectors.joining("\n"));
            CompanionMessageEntity generated = generateContextual(userId, date, kind,
                    facts + hydrationBlock(userId, date, LocalTime.now()) + batchLoggerBlock(userId, date)
                            + apropo.map(ProactiveMemoryBlock.Apropo::block).orElse(""));
            if (generated != null) {
                apropo.ifPresent(a -> proactiveMemoryBlock.recordUse(userId, date, kind, a));
            }
            return generated;
        }
        if (past.isEmpty()) {
            log.debug("No daily summaries for {} in the {}-day window before {} — no {} message",
                    userId, properties.feed().pastDays(), date, kind);
            return null;
        }
        DailySummaryEntity latest = past.getFirst();
        boolean evening = CompanionMessageEntity.KIND_EVENING.equals(kind);
        String window = evening ? "este (closing)" : "dél (nudge)";
        String eyebrow = evening ? "Napzárás" : "Napközi jegyzet";
        MemoryContextBlock.Rendered mem = memoryBlock(
                userId, date, firstChars(latest.getNarrative(), 300), kind, null);
        String payload = contextSnapshotAssembler.render(AiFeature.MESSAGE, userId, date)
                + knowledgeFactService.renderPromptBlock(userId)
                + "\n\nUTOLSÓ NAPI ÖSSZEFOGLALÓ:\n- " + FeedDays.head(latest.getSummaryDate(), date)
                + gate.startedByAtlas(userId, latest)
                + earlierMessagesBlock(userId, date)
                + hydrationBlock(userId, date, LocalTime.now())
                + batchLoggerBlock(userId, date)
                + apropo.map(ProactiveMemoryBlock.Apropo::block).orElse("")
                + mem.block()
                + "\n\nABLAK: " + window;

        ToolCallAudit audit = toolRegistry.newTurnAudit();
        String answer = llmCallContextHolder.runWith(
                LlmCallContext.of(AiFeature.MESSAGE, kind),
                () -> companionLlm.complete(promptPersona.render(userId, WINDOW_PROMPT), gate.startedByAtlas(payload),
                        toolRegistry.callbacks(audit), startedByAtlas(toolRegistry.toolContext(userId, audit))));
        if (answer == null || answer.isBlank()) {
            log.warn("Unusable {} answer for {} on {} — no row persisted", kind, userId, date);
            return null;
        }
        RefsEnvelope toolRefs = audit.toRefsEnvelope();
        List<CompanionMessageEnvelope.Ref> refs = new ArrayList<>(toolRefs == null
                ? List.<CompanionMessageEnvelope.Ref>of()
                : toolRefs.refs().stream()
                        .map(r -> new CompanionMessageEnvelope.Ref(r.kind(), r.id()))
                        .toList());
        refs.addAll(memoryRefCandidates(mem));
        apropo.ifPresent(a -> {
            if (!refs.contains(a.ref())) {
                refs.add(a.ref());
            }
        });
        CompanionMessageEntity message = new CompanionMessageEntity();
        message.setCreatedBy(userId);
        message.setMessageDate(date);
        message.setKind(kind);
        message.setContent(new CompanionMessageEnvelope(eyebrow, List.of(answer.strip()), refs));
        message.setGeneratedAt(Instant.now().truncatedTo(ChronoUnit.MICROS));
        CompanionMessageEntity saved = companionMessageRepository.saveAndFlush(message);
        apropo.ifPresent(a -> proactiveMemoryBlock.recordUse(userId, date, kind, a));
        return saved;
    }

    /**
     * Round 2 S2 (bd mezo-d58h.7.2, spec §12): the training-day hydration shortfall as a FACT
     * block for the midday/evening window prompt — so the note can mention water while it can
     * still be drunk. Deterministic numbers from {@link HydrationShortfallProbe}; "" when there is
     * no shortfall, which is the normal case. The clock is a parameter for the reason the probe
     * documents. Package-private: the IT asserts it directly rather than reading prompt text back
     * out of a scripted answer (the {@link #missedWorkoutsBlock} precedent).
     */
    String hydrationBlock(UUID userId, LocalDate date, LocalTime now) {
        return hydrationShortfallProbe.evaluate(userId, date, now)
                .filter(s -> s.loggedMl() > 0) // nothing logged is not nothing drunk (mezo-r36n9.574)
                .map(s -> "\n\nHIDRATÁCIÓ (edzésnap, tény — ne szidj, csak tedd láthatóvá):\n"
                        + "- ma eddig naplózva: " + s.loggedMl() + " ml (napi cél: "
                        + s.dailyTargetMl() + " ml)\n"
                        + "- a nap eddig eltelt részére arányosan kb. " + s.proRatedTargetMl()
                        + " ml jönne ki\n"
                        + "- ha szóba hozod, EGY tárgyilagos mondat legyen, szemrehányás és "
                        + "felszólítás nélkül\n")
                .orElse("");
    }

    /**
     * Round 2 S3 (bd mezo-d58h.7.3, spec §9): the batch-logging habit as a FACT block for the
     * midday/evening window prompt — so an empty half-day stops reading as "nem evett". Numbers
     * from {@link RetroLoggingProbe}; "" when the user writes the day as it happens, which is the
     * normal case.
     *
     * <p>This block exists to CONSTRAIN the model, not only to inform it: {@code WINDOW_PROMPT}
     * rule (3) tells the midday note to name a missing log, and for a reconstructing user that
     * instruction is precisely the harm the spec names. The counter-instruction therefore travels
     * with the fact, in both places.
     *
     * <p>The spec scopes item (9) to the midday prompt; it is deliberately given to the EVENING
     * window too. The closing note is asked for "miben maradt el" from today's actual data, which
     * on a batch logger's day is still empty at 19:00 — gating the fact to midday would knowingly
     * leave the identical defect live four hours later.
     *
     * <p>Best-effort: a failing fact block must never take the window message down.
     * Package-private, the {@link #hydrationBlock} precedent — the IT asserts it directly instead
     * of reading prompt text back out of a scripted answer.
     */
    String batchLoggerBlock(UUID userId, LocalDate date) {
        try {
            return retroLoggingProbe.evaluate(userId, date)
                    .map(b -> "\n\nNAPLÓZÁSI SZOKÁS (a beírásról szól, nem az evésről):\n"
                            + "- az elmúlt " + b.windowDays() + " nap " + b.totalMeals()
                            + " étkezéséből " + b.retroMeals() + " (" + b.retroPct()
                            + "%) utólag, nem aznap került be\n"
                            + "- ma eddig " + b.mealsLoggedToday() + " étkezés van beírva\n"
                            + "- a felhasználó utólag szokta beírni az étkezéseit (ezt ő teszi, nem te); "
                            + "vízre, check-inre és edzésre ebből ne következtess; "
                            + "a mai hiányos napló nem jelent kihagyott evést\n"
                            + "- ha egyáltalán szóba hozod, EGY semleges mondat legyen, szemrehányás és "
                            + "felszólítás nélkül\n")
                    .orElse("");
        } catch (Exception e) {
            log.warn("Retro-logging probe failed for {} on {}: {}", userId, date, e.getMessage());
            return "";
        }
    }

    /**
     * Round 2 S2 (bd mezo-d58h.7.2, spec §12): the ~15:00 training-day hydration checkpoint —
     * round 2's ONE intraday signal, because water cannot be caught up at 22:00. Emits a row ONLY
     * when {@link HydrationShortfallProbe} reports a shortfall; no shortfall ⇒ null ⇒ no row, which
     * is the normal case, not a failure.
     *
     * <p><b>Legacy path is LLM-free</b> (the {@code intervention}/{@code setup} config-text
     * precedent): the message is three numbers and one sentence, it must never drift in tone, and
     * a per-hour-shaped job is the wrong place to spend a model call. The template lives in
     * {@code mezo.proactive.hydration.checkpoint-template}. The contextual path uses the shared
     * reasoned generator after the same probe; this template remains its failure fallback.
     *
     * <p>Idempotent: an existing row for the day is returned untouched — the (created_by,
     * message_date, kind) partial unique index means at most one checkpoint per user per day.
     */
    @Transactional
    public CompanionMessageEntity generateHydrationCheckpoint(UUID userId, LocalDate date) {
        return generateHydrationCheckpoint(userId, date, LocalTime.now());
    }

    /** Clock-explicit variant — the tested one (see {@link HydrationShortfallProbe}'s javadoc). */
    @Transactional
    CompanionMessageEntity generateHydrationCheckpoint(UUID userId, LocalDate date, LocalTime now) {
        CompanionMessageEntity existing = companionMessageRepository
                .findByCreatedByAndMessageDateAndKind(userId, date, CompanionMessageEntity.KIND_HYDRATION)
                .orElse(null);
        if (existing != null) {
            return existing;
        }
        HydrationShortfallProbe.Shortfall shortfall =
                hydrationShortfallProbe.evaluate(userId, date, now).orElse(null);
        if (shortfall == null) {
            log.debug("No hydration shortfall for {} on {} at {} — no checkpoint message",
                    userId, date, now);
            return null;
        }
        if (contextualFeed.getIfAvailable() != null) {
            var generated = generateContextual(userId, date, "hydration", hydrationBlock(userId, date, now));
            if (generated != null) return generated;
        }
        ProactiveProperties.Hydration cfg = properties.hydration();
        String body = cfg.checkpointTemplate()
                .replace("{logged}", String.valueOf(shortfall.loggedMl()))
                .replace("{prorated}", String.valueOf(shortfall.proRatedTargetMl()))
                .replace("{target}", String.valueOf(shortfall.dailyTargetMl()));
        CompanionMessageEntity message = new CompanionMessageEntity();
        message.setCreatedBy(userId);
        message.setMessageDate(date);
        message.setKind(CompanionMessageEntity.KIND_HYDRATION);
        var content = new CompanionMessageEnvelope(cfg.checkpointEyebrow(), List.of(body), List.of());
        if (contextualFeed.getIfAvailable() != null) content = content.withTrace(
                new io.mrkuhne.mezo.feature.proactive.entity.FeedGenerationTrace(1, Instant.now(), List.of(),
                        List.of(), null, List.of(), "hydration_template_fallback"));
        message.setContent(content);
        message.setGeneratedAt(Instant.now().truncatedTo(ChronoUnit.MICROS));
        return companionMessageRepository.saveAndFlush(message);
    }

    /**
     * Emberek S6 (mezo-06o0.8): a hét emberi képéről szóló egymondatos megfigyelés. Adat-kapu:
     * e heti említés nélkül NINCS LLM-hívás és nincs sor — az Emberek hub ilyenkor a
     * determinisztikus tartalék-mondatot mutatja (Task 3), nem üres sávot.
     *
     * <p>A payload SZÁNDÉKOSAN már aggregált (személyenként egy sor), nem nyers említés-lista:
     * a modellnek nem kell — és nem is szabad — idézeteket újraértelmeznie, csak a heti képet
     * megfogalmaznia. A hét hétfő-alapú (UTC), konzisztensen a
     * {@link PersonAffectTrendCalculator}-ral: a {@code date} hetének hétfőjétől a következő
     * hétfőig tartó félig-nyitott ablak.
     */
    @Transactional
    public CompanionMessageEntity generatePeopleObservation(UUID userId, LocalDate date) {
        CompanionMessageEntity existing = companionMessageRepository
                .findByCreatedByAndMessageDateAndKind(userId, date, CompanionMessageEntity.KIND_PEOPLE)
                .orElse(null);
        if (existing != null) {
            return existing;
        }
        LocalDate monday = date.with(DayOfWeek.MONDAY);
        Instant weekStart = monday.atStartOfDay(ZoneOffset.UTC).toInstant();
        Instant weekEnd = monday.plusDays(7).atStartOfDay(ZoneOffset.UTC).toInstant();
        List<MentionEntity> weekMentions = mentionRepository
                .findByCreatedByAndTsGreaterThanEqualAndTsLessThanAndDeletedFalse(userId, weekStart, weekEnd);
        if (weekMentions.isEmpty()) {
            log.debug("No mentions this week for {} on {} — no people-observation message", userId, date);
            return null;
        }
        List<PersonEntity> persons = personRepository
                .findAllByCreatedByAndDeletedFalseOrderByNameAsc(userId).stream()
                .filter(p -> "active".equals(p.getStatus()))
                .toList();
        Map<UUID, List<MentionSignal>> allByPerson = mentionRepository.findSignals(userId).stream()
                .collect(Collectors.groupingBy(MentionSignal::personId));
        Map<UUID, Long> weekCountByPerson = weekMentions.stream()
                .collect(Collectors.groupingBy(MentionEntity::getPersonId, Collectors.counting()));

        List<CompanionMessageEnvelope.Ref> candidates = new ArrayList<>();
        StringBuilder mentionedLines = new StringBuilder();
        List<String> silentNames = new ArrayList<>();
        for (PersonEntity p : persons) {
            long thisWeek = weekCountByPerson.getOrDefault(p.getId(), 0L);
            candidates.add(new CompanionMessageEnvelope.Ref("Person", p.getName()));
            if (thisWeek == 0) {
                silentNames.add(p.getName());
                continue;
            }
            PersonAffectTrend trend = affectTrendCalculator.calculate(
                    allByPerson.getOrDefault(p.getId(), List.of()), date);
            mentionedLines.append("- ").append(p.getName()).append(" (").append(p.getRelationshipHu())
                    .append("): ").append(thisWeek).append(" említés e héten, irány ")
                    .append(directionHu(trend.direction())).append(", ")
                    .append(trend.reason() == null ? "kevés adat" : trend.reason()).append('\n');
        }
        if (mentionedLines.isEmpty()) {
            // e heti mention volt, de egyikük sem tartozik aktív személyhez (pl. csak candidate) —
            // becsületes hiány, nem kitalált kép.
            log.debug("No active person has a mention this week for {} on {} — no people-observation message",
                    userId, date);
            return null;
        }
        StringBuilder payload = new StringBuilder();
        payload.append("HETI EMBERKÉP:\n").append(mentionedLines);
        if (!silentNames.isEmpty()) {
            payload.append("CSENDBEN MARADT: ").append(String.join(", ", silentNames)).append('\n');
        }
        if (contextualFeed.getIfAvailable() != null) {
            return generateContextual(userId, date, "people", payload.toString());
        }
        appendCandidates(payload, candidates);

        String answer = llmCallContextHolder.runWith(
                LlmCallContext.of(AiFeature.MESSAGE, "people"),
                () -> companionLlm.complete(promptPersona.render(userId, PEOPLE_PROMPT), payload.toString()));
        ParsedMessage parsed = parse(answer, CompanionMessageEntity.KIND_PEOPLE);
        if (parsed == null || parsed.eyebrow() == null || parsed.eyebrow().isBlank()
                || parsed.body() == null || parsed.body().isEmpty()) {
            log.warn("Unusable people-observation answer for {} on {} — no row persisted", userId, date);
            return null;
        }
        CompanionMessageEntity message = new CompanionMessageEntity();
        message.setCreatedBy(userId);
        message.setMessageDate(date);
        message.setKind(CompanionMessageEntity.KIND_PEOPLE);
        message.setContent(new CompanionMessageEnvelope(
                parsed.eyebrow(), parsed.body(), resolveRefs(parsed.refIndexes(), candidates)));
        message.setGeneratedAt(Instant.now().truncatedTo(ChronoUnit.MICROS));
        return companionMessageRepository.saveAndFlush(message);
    }

    /**
     * Whether a contextual daily message has anything to speak from: a finished day in the window, a fresh weight or night,
     * or today's brief, which only exists when he opened the app (mezo-r36n9.574). An idle account never costs a call.
     */
    public boolean hasSomethingToSay(UUID userId, LocalDate date) {
        return !dailySummaryRepository.findByCreatedByAndSummaryDateGreaterThanEqualOrderBySummaryDateDesc(
                userId, date.minusDays(properties.feed().pastDays())).isEmpty()
                || hasRecentEvent(userId, date)
                || boopBriefRepository.findByCreatedByAndDate(userId, date).isPresent();
    }

    private boolean hasRecentEvent(UUID userId, LocalDate date) {
        return weightLogRepository.findFirstByCreatedByAndDeletedFalseOrderByDateDescCreatedAtDesc(userId)
                .filter(w -> w.getDate().equals(date)).isPresent()
                || sleepLogRepository.findFirstByCreatedByAndDeletedFalseOrderByDateDesc(userId)
                .filter(w -> !w.getDate().isAfter(date) && !w.getDate().isBefore(date.minusDays(1))).isPresent();
    }

    private CompanionMessageEntity generateContextual(UUID userId, LocalDate date, String kind, String facts) {
        var generated = contextualFeed.getObject().generate(userId, date, kind, facts);
        if (generated == null) return null;
        var message = new CompanionMessageEntity();
        message.setCreatedBy(userId);
        message.setMessageDate(date);
        message.setKind(kind);
        message.setContent(generated.envelope());
        message.setGeneratedAt(Instant.now().truncatedTo(ChronoUnit.MICROS));
        return companionMessageRepository.saveAndFlush(message);
    }

    /** Determinisztikus magyar irány-címke a payload-sorokhoz — nem a {@link PersonAffectTrend}
     *  indoklása, csak a puszta irány szava. */
    private static String directionHu(String direction) {
        return switch (direction) {
            case PersonAffectTrend.DIRECTION_UP -> "javuló";
            case PersonAffectTrend.DIRECTION_DOWN -> "romló";
            default -> "stagnáló";
        };
    }

    /**
     * Memória mindenhol S7 (mezo-eq85.7): the {@code [Hosszú távú memória]} block for one
     * proactive-feed message, or {@link MemoryContextBlock.Rendered#EMPTY} when the bean is
     * absent, the {@code MORNING_BRIEFING} policy is disabled, or retrieval fails — {@link
     * MemoryContextBlock#render} is itself fail-open, so no try/catch is needed here. All four
     * proactive-feed kinds (morning/sleep/weight/midday/evening) share the ONE {@code
     * MORNING_BRIEFING} policy: none of the platform's other configured policies is specific to a
     * single proactive-feed kind, only the LLM billing {@code operation} label differs per kind.
     */
    private MemoryContextBlock.Rendered memoryBlock(
            UUID userId, LocalDate date, String query, String operation, UUID entityId) {
        MemoryContextBlock block = memoryContextBlock.getIfAvailable();
        if (block == null) {
            return MemoryContextBlock.Rendered.EMPTY;
        }
        return block.render(userId, ConsumerPolicy.MORNING_BRIEFING, query, date, false,
                LlmCallContext.of(AiFeature.MESSAGE, operation), entityId);
    }

    /** {@link MemoryContextBlock.Rendered#refs()} mapped to this class' two-component {@link
     *  CompanionMessageEnvelope.Ref} shape — the numbered candidate list is label-only, so the
     *  memory ref's id is dropped, only its kind and label survive. */
    private static List<CompanionMessageEnvelope.Ref> memoryRefCandidates(MemoryContextBlock.Rendered mem) {
        return mem.refs().stream()
                .map(ref -> new CompanionMessageEnvelope.Ref(ref.kind(), ref.label()))
                .toList();
    }

    /** First {@code maxChars} characters of {@code text}, or the whole (possibly blank) string
     *  when it is shorter — the memory-query truncation every proactive-feed kind uses. */
    private static String firstChars(String text, int maxChars) {
        if (text == null) {
            return "";
        }
        return text.length() <= maxChars ? text : text.substring(0, maxChars);
    }

    /** Fix round (mezo-eq85.7, task-7 review finding 1): the user's own free-text note on a sleep
     *  or weight log, appended to that surface's memory-retrieval query when present — the ONLY
     *  free-text signal {@link #generateSleepReaction}/{@link #generateWeightReaction} carry (the
     *  rest of {@code sleepLine}/{@code trendLine} is purely numeric), so without this a genuinely
     *  matching memory could never be found by anything but coincidence. Users already set this
     *  note today, through the weight and sleep log sheets ({@code WeightLogService#setNote},
     *  {@code SleepLogService#setNotes}), so this is a real, live behaviour change: whenever a note
     *  is present, the memory query, the retrieved memories and the audited {@code raw_query} for
     *  that message now change too — the whole point, since a numeric-only query retrieves nothing
     *  useful. "" (no-op) only when the note is null or blank. Truncated to 200 chars, independent
     *  of the entity column length, like every other query-builder truncation in this class. */
    private static String freeTextSuffix(String note) {
        return note == null || note.isBlank() ? "" : " " + firstChars(note, 200);
    }

    /** The question to the memory, before the last day: his aim, his training block and the plans, today's first. */
    private static String whatTheMorningIsAbout(String snapshot) {
        return firstChars(snapshot.lines()
                .filter(line -> line.startsWith("- " + StandingType.GOAL.label() + ": ")
                        || line.startsWith("- " + StandingType.MESOCYCLE.label() + ": ") || line.contains("Terv: "))
                .collect(Collectors.joining("\n")), 400);
    }

    /** Numbered HIVATKOZÁS-JELÖLTEK block, identical shape to {@link #generateMorning}'s. */
    private void appendCandidates(StringBuilder payload, List<CompanionMessageEnvelope.Ref> candidates) {
        payload.append("\nHIVATKOZÁS-JELÖLTEK (a refIndexes ezekre mutat):\n");
        for (int i = 0; i < candidates.size(); i++) {
            CompanionMessageEnvelope.Ref ref = candidates.get(i);
            payload.append(i).append(": [").append(ref.kind()).append("] ")
                    .append(ref.label()).append('\n');
        }
    }

    /** Atlas 4.2 (sensitivity-gate): the tools of a message Atlas starts read under its rule. */
    private static java.util.Map<String, Object> startedByAtlas(java.util.Map<String, Object> context) {
        var marked = new java.util.HashMap<>(context);
        marked.put(io.mrkuhne.mezo.feature.companion.tools.ToolContexts.STARTED_BY_ATLAS, true);
        return marked;
    }

    /** Today's already-persisted feed messages as a "ne ismételd" block; "" when none. */
    private String earlierMessagesBlock(UUID userId, LocalDate date) {
        List<CompanionMessageEntity> earlier =
                companionMessageRepository.findByCreatedByAndMessageDateOrderByGeneratedAtAsc(userId, date);
        if (earlier.isEmpty()) {
            return "";
        }
        return "\n\nMAI KORÁBBI ÜZENETEK (ne ismételd):\n" + earlier.stream()
                .map(m -> "- [" + m.getKind() + "] " + String.join(" ", m.getContent().body()))
                .collect(Collectors.joining("\n"));
    }

    /** Defensive first-{ to last-} JSON parse (the FactExtractionService idiom); null on any failure. */
    private ParsedMessage parse(String answer, String kind) {
        if (answer == null) {
            return null;
        }
        int start = answer.indexOf('{');
        int end = answer.lastIndexOf('}');
        if (start < 0 || end <= start) {
            return null;
        }
        try {
            return ModelJson.readValue(objectMapper, answer.substring(start, end + 1), ParsedMessage.class);
        } catch (Exception e) {
            log.warn("{}-message answer failed to parse: {}", kind, AnswerLog.failure(e));
            return null;
        }
    }

    /**
     * mezo-4jux: the candidates whose source actually RENDERED — the presence filter every
     * hardcoded list passes through before the model ever sees it. Prevention, not correction:
     * a candidate that is never offered cannot be cited, so no answer needs second-guessing
     * afterwards.
     *
     * <p>Fail-CLOSED. A probe missing from this snapshot variant (or a candidate kind with no
     * probe at all) drops the candidate: losing a chip costs the user one audit link, while
     * keeping an unjustifiable one costs the whole grounding row its meaning.
     *
     * <p>Reads the SNAPSHOT, not the whole payload: the user's own free text (a check-in note, a
     * daily summary, a log note) also lands in the payload, and no text a user can type may
     * decide whether a provenance chip appears.
     */
    static List<CompanionMessageEnvelope.Ref> presentCandidates(
            List<CompanionMessageEnvelope.Ref> candidates, String snapshot) {
        return candidates.stream()
                .filter(ref -> rendered(snapshot, SNAPSHOT_PROBES.get(ref.kind())))
                .toList();
    }

    /**
     * True when {@code probe}'s own datum is present in the snapshot: the probe occurs, and what
     * follows it — up to that block's next {@code ';'} or its line end — is neither empty nor
     * {@link ToolText#NO_DATA}. The absence marker is REFERENCED, never re-spelled, so the
     * snapshot and this check cannot drift apart on the literal.
     *
     * <p>The leading {@code ':'}/whitespace strip is what lets a probe stop before its block's own
     * separator ({@code Alvás a megelőző éjjel} is followed by {@code ": 7 óra"}, or by nothing for a night without
     * a length).
     */
    private static boolean rendered(String snapshot, String probe) {
        if (probe == null) {
            return false;
        }
        int at = snapshot.indexOf(probe);
        if (at < 0) {
            return false;
        }
        int from = at + probe.length();
        int semi = snapshot.indexOf(';', from);
        int newline = snapshot.indexOf('\n', from);
        int end = Math.min(semi < 0 ? snapshot.length() : semi, newline < 0 ? snapshot.length() : newline);
        String datum = snapshot.substring(from, end).replaceFirst("^[:\\s]+", "").strip();
        return !datum.isEmpty() && !ToolText.NO_DATA.equals(datum);
    }

    /** Bounds-checked, order-preserving, deduped index→candidate resolution. Kept as the SECOND
     *  belt after {@link #presentCandidates} (mezo-4jux): the filter decides what MAY be cited,
     *  this decides that a returned index actually points at something — a model answering a
     *  stale index must never resolve to a neighbouring candidate. */
    private List<CompanionMessageEnvelope.Ref> resolveRefs(
            List<Integer> indexes, List<CompanionMessageEnvelope.Ref> candidates) {
        if (indexes == null) {
            return List.of();
        }
        return indexes.stream()
                .filter(i -> i != null && i >= 0 && i < candidates.size())
                .distinct()
                .map(candidates::get)
                .toList();
    }
}
