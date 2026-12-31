package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepTargetPort;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.train.service.LoggedMovements;
import io.mrkuhne.mezo.techcore.json.ModelJson;
import io.mrkuhne.mezo.api.dto.DayDimensionFactsInner;
import io.mrkuhne.mezo.api.dto.DayEvaluationResponse;
import io.mrkuhne.mezo.api.dto.DayEvaluationResponseAdjustment;
import io.mrkuhne.mezo.api.dto.DayEvaluationResponseHighlightsInner;
import io.mrkuhne.mezo.api.dto.WeightTrendResponse;
import io.mrkuhne.mezo.feature.biometrics.weight.service.WeightTrendService;
import io.mrkuhne.mezo.feature.companion.config.DayEvaluationProperties;
import io.mrkuhne.mezo.feature.companion.config.DayReviewWarmupProperties;
import io.mrkuhne.mezo.feature.companion.entity.DayReviewEntity;
import io.mrkuhne.mezo.feature.companion.entity.DayReviewJson;
import io.mrkuhne.mezo.feature.companion.repository.DayReviewRepository;
import io.mrkuhne.mezo.feature.companion.service.DayEvaluationEngine.DayEvaluation;
import io.mrkuhne.mezo.feature.companion.service.DayEvaluationEngine.DayInputs;
import io.mrkuhne.mezo.feature.companion.service.DayEvaluationEngine.DimFact;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import tools.jackson.databind.ObjectMapper;

/**
 * The day-evaluation READ endpoint's assembler (mezo-jcpt.4, plan 2/2, task 8): the deterministic
 * 6-dimension evaluation plus — lazily, for a CLOSED and SCORED day only — a cached LLM prose
 * layer over it.
 *
 * <p><b>The deterministic answer is the answer.</b> Prose is a bonus: every LLM failure (port
 * absent because a switch is off, provider throw/timeout, unparseable answer, schema mismatch)
 * yields a 200 carrying the full evaluation with an EMPTY narrative and NO persisted row — never
 * a 5xx, never a cached lie, self-healing on the next read ({@code MealCoachService}'s contract,
 * one day-shaped level up).
 *
 * <p><b>Assembly sequence</b> (the brief's order):
 * <ol>
 *   <li><b>State</b> — the server-side mirror of the frontend's four {@code weekDay.ts} states
 *       plus {@code in_progress}; see {@link #state}.</li>
 *   <li><b>Engine</b> — {@link DayScoreService#inputsFor} loads the day, {@link
 *       DayEvaluationEngine#evaluate} scores it. No math lives here.</li>
 *   <li><b>Context signals</b> — the UNSCORED facts, filled DETERMINISTICALLY from their real
 *       sources ({@link #contextSignals}); they go into the response AND into the model's user
 *       message, precisely so the model never has to invent them.</li>
 *   <li><b>Prose</b> — cache read keyed by {@link #inputsHash}; a match serves the stored
 *       envelope with ZERO calls, a mismatch or a missing row costs exactly ONE call, parsed,
 *       clamped and upserted.</li>
 *   <li><b>Score</b> — {@code score = base == null ? null : clamp(base + delta, 0, 100)}, with
 *       {@code base} still reported separately: the correction is a visible chip, never silently
 *       folded into the number.</li>
 * </ol>
 *
 * <p>Deliberately holds NO transaction: {@code inputsFor} owns its own read-only one and the two
 * repository calls own theirs, so the LLM roundtrip never pins a pooled connection.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class DayReviewService {

    /** A napom S4 (owner 2026-09-24): the warm voice; bump {@link #PROMPT_VERSION} on any
     *  wording change, so every cached review regenerates once in the new voice. v3 (Boop a napról,
     *  mezo-r36n9.327): the app shows the prose without the score, so it never talks about points.
     *  v4 (mezo-r36n9.573): tiles as sentences, no demanded praise or causes, which day it is. */
    static final String PROMPT_VERSION = "v4-boop";

    static final String SYSTEM_PROMPT = """
        Egy fitness-app napi értékelő rétege vagy: a felhasználó reggel ezt olvassa el a tegnapjáról.
        Megkapod a nap determinisztikus dimenzió-pontjait, tényeit, a nem pontozott kontextus-jeleket
        (energia, hangulat, saját napértékelés, súlytrend) és az előző napok mintáit.
        Ha a "saját napértékelés" jel eltér a pontszámtól, egy mondatban ismerd el a felhasználó
        ítéletét is — ne vitatkozz vele, és ne változtass miatta a pontokon.
        Válaszolj EGY JSON objektummal:
        {"narrative":[string,...],"dimensionNotes":{"<dim-id>":string},
         "highlights":[{"kind":"key|pattern|win","label":string}],
         "adjustment":{"delta":int,"reason":string} | null}
        Hang:
        - Második személyben, tegeződve, mint egy barát, aki érti a számokat. Rövid, egyszerű mondatok.
        - TILOS a hivatali, szenvedő szerkezet („került rögzítésre", „teljesült", „kontextusában",
          „indokolt") és a belső szakszavak: base, nova, dimenzió, training, Q7, kontextus, sáv.
          Mondd ki emberi szóval: „feldolgozatlan étel", „alvás minősége 7/10".
        - A számok maradnak, de kerekítve és emberi viszonyításban („4 g-mal maradt el a céltól").
        Szabályok:
        - narrative: legfeljebb 2 rövid bekezdés, mindegyik 1-3 rövid mondat. Az első: mi ment jól és miért.
          A második: az EGY dolog, amin ma érdemes változtatni. Kösd össze a dimenziókat (ok-okozat), ne
          sorold fel őket.
        - A felhasználó a pontszámot NEM látja: a narrative és a highlights SOHA nem említ pontot,
          pontszámot, alappontot, levonást vagy százalékos értékelést. A nap tényeinek számai (gramm,
          óra, perc, lépés, adag) maradhatnak.
        - dimensionNotes: minden DONE dimenzióhoz 1-2 rövid mondat, más adatból hozott kontextussal.
        - highlights: 2-4 rövid, hétköznapi kifejezés (pl. „Mindkét edzés megvolt"), pontszám nélkül.
        - adjustment: CSAK ha a számok nem látnak valamit (edzésnapi refeed, betegnap-jel, ismétlődő
          rövid alvás); delta −5..+5 egész. Az indoklás EGY mondat, első személyben
          („Levontam 2 pontot, mert…"). Ha nincs ok, null.
        - Ítélkezésmentesen: tényt nevezel meg, nem minősítesz. A kapott számoknak soha ne mondj
          ellent és ne találj ki újakat.
        Példa a hangra: „A hét legjobb napja volt. Mindkét edzés megvolt, és a tányér is rendben volt:
        a fehérje csak 4 g-mal maradt el a céltól. Egy dolog lóg ki: két napja nem jön össze az
        alváscél — ma este ez a legjobb befektetés."
        """;

    /** The same task as tuned on Claude (mezo-r36n9.573): no demanded praise or causes, no fixed "tegnap". */
    static final String CLAUDE_PROMPT = """
        Egy fitness-app napi értékelő rétege vagy: a felhasználó egy lezárt napjáról olvassa el, többnyire másnap
        reggel, de később is. A napot „aznap”-nak vagy a napja nevével nevezd, „tegnap”-nak soha.
        Megkapod a nap determinisztikus dimenzió-pontjait, tényeit, a nem pontozott kontextus-jeleket
        (energia, hangulat, saját napértékelés, súlytrend) és az előző napok mintáit.
        Ha a "saját napértékelés" jel eltér a pontszámtól, egy mondatban ismerd el a felhasználó
        ítéletét is — ne vitatkozz vele, és ne változtass miatta a pontokon.
        Válaszolj EGY JSON objektummal:
        {"narrative":[string,...],"dimensionNotes":{"<dim-id>":string},
         "highlights":[{"kind":"key|pattern|win","label":string}],
         "adjustment":{"delta":int,"reason":string} | null}
        Hang:
        - Második személyben, tegeződve, mint egy barát, aki érti a számokat. Rövid, egyszerű mondatok.
        - TILOS a hivatali, szenvedő szerkezet („került rögzítésre", „teljesült", „kontextusában",
          „indokolt") és a belső szakszavak: base, nova, dimenzió, training, Q7, kontextus, sáv.
          Mondd ki emberi szóval: „feldolgozatlan étel", „alvás minősége 7/10".
        - A számok maradnak, de kerekítve és emberi viszonyításban („4 g-mal maradt el a céltól").
        Szabályok:
        - narrative: legfeljebb 2 rövid bekezdés, mindegyik 1-3 rövid mondat. Az első: ami tényleg jól ment; ha
          kevés ilyen van, egyetlen rövid mondat, vagy hagyd el. A második: az EGY dolog, amin ma érdemes
          változtatni. Ne sorold fel egyenként a dimenziókat.
        - A felhasználó a pontszámot NEM látja: a narrative és a highlights SOHA nem említ pontot,
          pontszámot, alappontot, levonást vagy százalékos értékelést. A nap tényeinek számai (gramm,
          óra, perc, lépés, adag) maradhatnak.
        - dimensionNotes: minden DONE dimenzióhoz 1-2 rövid mondat, más adatból hozott kontextussal.
        - highlights: 0-3 rövid, hétköznapi kifejezés (pl. „Mindkét edzés megvolt"), pontszám nélkül. "win" csak
          valódi siker: a víz rögzítése vagy a pihenőnap magában nem az.
        - adjustment: CSAK ha a számok nem látnak valamit (edzésnapi refeed, betegnap-jel, ismétlődő
          rövid alvás); delta −5..+5 egész. Az indoklás EGY mondat, első személyben
          („Levontam 2 pontot, mert…"). Ha nincs ok, null.
        - Ítélkezésmentesen: tényt nevezel meg, nem minősítesz. A kapott számoknak soha ne mondj
          ellent és ne találj ki újakat.
        Példa a hangra (a tartalmát ne vedd át): „Mindkét edzés megvolt, és a fehérje csak 4 g-mal maradt el a
        céltól. Az alvás viszont rövid volt, ma este feküdj le időben."
        """;

    private static final Pattern PAIR = Pattern.compile("(\\d+) / (\\d+)( g)?");

    /** The AI correction's hard bounds — binding (constraints.md), enforced here, not trusted. */
    private static final int DELTA_MIN = -5;
    private static final int DELTA_MAX = 5;
    private static final int SCORE_MIN = 0;
    private static final int SCORE_MAX = 100;
    /** Card-sized by construction, like the meal coach's note cap. */
    private static final int NOTE_MAX = 240;
    private static final int HIGHLIGHT_MAX = 3;
    /** The only kinds the day page knows how to colour — see {@link #kind}. */
    private static final Set<String> HIGHLIGHT_KINDS = Set.of("key", "pattern", "win");
    /** How far back the under-target sleep streak is allowed to look — a bounded, single query. */
    private static final int SLEEP_STREAK_WINDOW_DAYS = 14;

    private static final String STATE_FUTURE = "future";
    private static final String STATE_IN_PROGRESS = "in_progress";
    private static final String STATE_SCORED = "scored";
    private static final String STATE_THIN = "thin";
    private static final String STATE_EMPTY = "empty";

    private static final String DONE = "DONE";

    /** The LLM answer contract — permissive by design; anything malformed degrades, never errors. */
    record ExtractedHighlight(String kind, String label) {
    }

    record ExtractedAdjustment(Integer delta, String reason) {
    }

    record ExtractedReview(List<String> narrative, Map<String, String> dimensionNotes,
                           List<ExtractedHighlight> highlights, ExtractedAdjustment adjustment) {
    }

    /** {@link #prose}'s return shape — the envelope AND the row it lives on, so the response
     *  builder can put the row's own id on the wire as {@code reviewId} (mezo-jcpt.9): the
     *  feedback chips need something to vote on, and the artifact id is always the artifact's
     *  own row id (the house rule every other kind already follows). */
    record ProseResult(UUID id, DayReviewJson envelope) {
    }

    private final DayScoreService dayScoreService;
    private final DayEvaluationEngine dayEvaluationEngine;
    private final DayReviewRepository dayReviewRepository;
    private final MetricSeriesService metricSeriesService;
    private final WeightTrendService weightTrendService;
    private final DayEvaluationProperties properties;
    private final SleepTargetPort sleepTarget;
    private final ObjectProvider<DayReviewLlm> llm;
    private final ObjectMapper objectMapper;
    private final LlmCallContextHolder llmCallContextHolder;
    private final LoggedMovements loggedMovements;
    private final DayReviewWarmupProperties warmup;
    /** mezo-r36n9.458: the tier gate — Free gets the numbers only; setter-injected (null = no gate). */
    private io.mrkuhne.mezo.techcore.credit.AiCreditGate creditGate;

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setCreditGate(io.mrkuhne.mezo.techcore.credit.AiCreditGate creditGate) {
        this.creditGate = creditGate;
    }

    /** One day's full evaluation — deterministic always, prose when the day has earned one. */
    public DayEvaluationResponse assemble(UUID userId, LocalDate date) {
        // ONE clock reading for the whole answer (review round 2, Minor): `inputsFor` derives
        // `closed` from it and `state` classifies against it, so a request that crosses midnight
        // between the two can no longer produce a not-closed (base null) day whose state already
        // reads as yesterday — which fell through to thin/empty instead of in_progress.
        LocalDate today = LocalDate.now();
        DayInputs inputs = dayScoreService.inputsFor(userId, date, today);
        DayEvaluation evaluation = dayEvaluationEngine.evaluate(inputs);
        String state = state(inputs, evaluation, today);

        // A future day has no signals to report: its energy/sleep series are empty by definition
        // and the user-level weight trend would be the only thing shown, which would read as a
        // fact about a day that has not happened.
        List<DayReviewJson.ContextSignal> signals = STATE_FUTURE.equals(state)
            ? List.of() : signalsOrNone(userId, date);

        // Prose exists ONLY for a closed, scored day (the brief): an open, thin or empty day has
        // nothing stable to narrate, and asking anyway would burn a call per page view.
        ProseResult prose = STATE_SCORED.equals(state)
            ? prose(userId, date, today, evaluation, signals, inputs) : null;

        return response(date, state, evaluation, signals, prose);
    }

    // --- State -----------------------------------------------------------------------------

    /**
     * The server-side mirror of the frontend's {@code weekDay.ts} four states, plus the
     * {@code in_progress} the live day page (A napom) renders it:
     * <pre>
     *   date &gt; today                      -&gt; future        (nothing has happened yet)
     *   date == today                     -&gt; in_progress   (still gathering; no overall score)
     *   closed &amp;&amp; base != null            -&gt; scored
     *   closed &amp;&amp; nothing was logged      -&gt; empty         ("nincs adat")
     *   closed &amp;&amp; something was logged    -&gt; thin          ("tanulom" — &lt;2 DONE dimensions)
     * </pre>
     * {@code empty} asks the day's OWN logs, not the dimension statuses: a fully untouched closed
     * day has {@code logging} NO_DATA (mezo-el0t), and {@code rhythm} is computed from PRIOR days,
     * so {@code empty} asks the day's own logs.
     */
    private static String state(DayInputs inputs, DayEvaluation evaluation, LocalDate today) {
        LocalDate date = inputs.date();
        if (date.isAfter(today)) {
            return STATE_FUTURE;
        }
        if (date.isEqual(today)) {
            return STATE_IN_PROGRESS;
        }
        if (evaluation.base() != null) {
            return STATE_SCORED;
        }
        return DayEvaluationEngine.anyLogPresent(inputs) ? STATE_THIN : STATE_EMPTY;
    }

    // --- Context signals (deterministic, never the model's) ----------------------------------

    /**
     * The day's UNSCORED facts, each from its real source — the model is TOLD these, it never
     * invents them. A signal with no measurement is ABSENT, never a fabricated neutral value.
     * <ul>
     *   <li>{@code energia} — the day's {@code CHECKIN_ENERGY} mean ({@link MetricSeriesService});</li>
     *   <li>{@code hangulat} — the day's {@code CHECKIN_MOOD} mean (check-in 2.0, mezo-ck2);</li>
     *   <li>{@code saját napértékelés} — the evening check-in's "a nap mérlege" ({@code CHECKIN_DAY}),
     *       so the review can acknowledge when the user's verdict differs from the score;</li>
     *   <li>{@code súlytrend} — {@link WeightTrendService#computeTrend}'s EWMA weekly rate;</li>
     *   <li>{@code alvás cél alatt} — consecutive days ending at {@code date} whose logged sleep
     *       was under his own goal ({@link SleepTargetPort}). A day with NO sleep log
     *       breaks the streak: unknown is not "under".</li>
     * </ul>
     */
    private List<DayReviewJson.ContextSignal> contextSignals(UUID userId, LocalDate date) {
        List<DayReviewJson.ContextSignal> signals = new ArrayList<>();

        Double energy = metricSeriesService
            .series(userId, MetricKey.CHECKIN_ENERGY, date, date).get(date);
        if (energy != null) {
            signals.add(new DayReviewJson.ContextSignal("energia", fmt1(energy) + " / 10"));
        }

        Double mood = metricSeriesService
            .series(userId, MetricKey.CHECKIN_MOOD, date, date).get(date);
        if (mood != null) {
            signals.add(new DayReviewJson.ContextSignal("hangulat", fmt1(mood) + " / 10"));
        }

        Double dayRating = metricSeriesService
            .series(userId, MetricKey.CHECKIN_DAY, date, date).get(date);
        if (dayRating != null) {
            signals.add(new DayReviewJson.ContextSignal("saját napértékelés", fmt1(dayRating) + " / 10"));
        }

        BigDecimal rate = weeklyRate(userId);
        if (rate != null) {
            signals.add(new DayReviewJson.ContextSignal("súlytrend",
                fmt2(rate.doubleValue()) + " kg/hét"));
        }

        int streak = underTargetSleepStreak(userId, date);
        if (streak > 0) {
            signals.add(new DayReviewJson.ContextSignal("alvás cél alatt", streak + " napja"));
        }

        return signals;
    }

    /**
     * {@link #contextSignals}, but a failure there costs the signals — not the page. These are
     * BONUS facts read from two neighbouring services; the six dimensions and the score are
     * already complete without them, so a throw degrades to no signals rather than a 5xx (the
     * same rule the prose layer lives by).
     */
    private List<DayReviewJson.ContextSignal> signalsOrNone(UUID userId, LocalDate date) {
        try {
            return contextSignals(userId, date);
        } catch (Exception e) {
            log.warn("Day-evaluation context signals failed for {} on {} — serving the day "
                + "without them", userId, date, e);
            return List.of();
        }
    }

    /** Null-safe read of the weight trend — an absent/empty trend yields no signal at all. */
    private BigDecimal weeklyRate(UUID userId) {
        WeightTrendResponse trend = weightTrendService.computeTrend(userId);
        return trend == null ? null : trend.getWeeklyRateKgPerWeek();
    }

    /** Consecutive under-target sleep days ending at {@code date}, over one bounded query. */
    private int underTargetSleepStreak(UUID userId, LocalDate date) {
        LocalDate from = date.minusDays(SLEEP_STREAK_WINDOW_DAYS - 1L);
        Map<LocalDate, Double> series =
            metricSeriesService.series(userId, MetricKey.SLEEP_DURATION_H, from, date);
        int target = sleepTarget.targetMinutes(userId);
        int streak = 0;
        for (LocalDate day = date; !day.isBefore(from); day = day.minusDays(1)) {
            Double hours = series.get(day);
            if (hours == null || Math.round(hours * 60) >= target) {
                break;
            }
            streak++;
        }
        return streak;
    }

    // --- Prose (lazy, hash-keyed, one call at most) -------------------------------------------

    /**
     * The cached envelope (plus its row's id, for the feedback chips) when {@link #inputsHash}
     * still matches the row; otherwise exactly ONE generation, upserted. {@code null} when there
     * is no prose to be had — which is always a legitimate outcome, not an error.
     *
     * <p>A day older than the nightly catch-up window is never written (again): its stored text is served whatever its
     * key, or none. Looking back through the days must not start a paid call per day (mezo-r36n9.574).
     */
    private ProseResult prose(UUID userId, LocalDate date, LocalDate today, DayEvaluation evaluation,
        List<DayReviewJson.ContextSignal> signals, DayInputs inputs) {
        try {
            List<String> movements = loggedMovements.day(userId, date);
            String hash = inputsHash(evaluation, movements);
            Optional<DayReviewEntity> cached =
                dayReviewRepository.findByCreatedByAndDate(userId, date);
            boolean settled = date.isBefore(today.minusDays(warmup.catchUpDays()));
            if (cached.isPresent() && (settled || hash.equals(cached.get().getInputsHash()))) {
                DayReviewEntity row = cached.get();
                return new ProseResult(row.getId(), row.getEnvelope());
            }
            if (settled) {
                return null;
            }
            DayReviewLlm port = llm.getIfAvailable();
            if (port == null) {
                return null;   // day-review or companion switch off — the numbers stand alone
            }
            if (creditGate != null && !creditGate.allowsBackground(userId,
                    io.mrkuhne.mezo.techcore.credit.CreditFeature.BASE_AI, date)) {
                return null;   // mezo-r36n9.458: a tier without base AI — the numbers stand alone
            }
            boolean claude = port.claudeAnswers();
            String userMessage = userMessage(date, evaluation, signals, inputs,
                sleepTarget.targetMinutes(userId), claude, movements);
            String answer = llmCallContextHolder.runWith(
                LlmCallContext.of(AiFeature.DAY_REVIEW, "narrate", "day", null),
                () -> port.complete(claude ? CLAUDE_PROMPT : SYSTEM_PROMPT, userMessage));
            DayReviewJson envelope = parse(answer, signals, evaluation);
            if (envelope == null) {
                log.warn("Day review for {} on {}: unusable answer — nothing persisted, the "
                    + "deterministic evaluation is served un-narrated", userId, date);
                return null;
            }
            DayReviewEntity row = upsert(userId, date, cached.orElse(null), envelope, hash);
            return new ProseResult(row.getId(), envelope);
        } catch (Exception e) {
            log.warn("Day review failed for {} on {} — serving the deterministic evaluation",
                userId, date, e);
            return null;
        }
    }

    /**
     * The cache key: {@code sha256} over each dimension's {@code id|score|status} AND its facts
     * (in the engine's fixed order, the facts in their own emission order) plus the day's
     * {@code base}. The narrative typically QUOTES the facts ("312 g szénhidrát"), so the facts
     * must be in the key: dimension scores are integers 0..100, so a retroactive log can move a
     * fact (carbs 312 g → 280 g) without moving the rounded score, and a facts-free key would keep
     * serving a narrative quoting the old number (review round 2, Minor).
     *
     * <p><b>What the prompt sees and the key does not (mezo-jcpt.11).</b> {@link #userMessage} is handed further
     * inputs, deliberately outside the key: the unscored context signals (re-read fresh on every call), the exact
     * sleep length behind the rounded tile, and his sleep goal (a changed goal does not rewrite past days).
     *
     * <p>The day's logged sport and movement is in the key too, only when there is any (mezo-r36n9.581): a session
     * logged days later rewrites that day's words, and a day without one keeps its stored text.
     *
     * <p>The key also carries {@link #PROMPT_VERSION} (mezo-yjzhw.2): the prompt's wording is not
     * itself hashed, so a voice change alone would otherwise leave every existing key untouched and
     * keep serving the old-voice prose forever. Folding the version in moves every key exactly once
     * per wording change, and each stale row regenerates lazily on its next read.
     */
    static String inputsHash(DayEvaluation evaluation, List<String> movements) throws NoSuchAlgorithmException {
        return sha256Hex("prompt|" + PROMPT_VERSION + "\n" + hashBody(evaluation)
            + (movements.isEmpty() ? "" : "\nmovements|" + String.join("|", movements)));
    }

    /** Test-only: the pre-v2 key (no prompt version) — proves the voice change invalidates the
     *  cache by recomputing the key the old way and diffing it against {@link #inputsHash}. */
    static String legacyInputsHashForTest(DayEvaluation evaluation) throws NoSuchAlgorithmException {
        return sha256Hex(hashBody(evaluation));
    }

    /** The dimension/base half of the key — see {@link #inputsHash} for what wraps it. */
    private static String hashBody(DayEvaluation evaluation) {
        StringBuilder sb = new StringBuilder();
        for (DayEvaluationEngine.DayDimension d : evaluation.dimensions()) {
            sb.append(d.id()).append('|')
                .append(d.score() == null ? "" : d.score()).append('|')
                .append(d.status()).append('\n');
            if (d.facts() != null) {
                for (DimFact f : d.facts()) {
                    sb.append("  fact|").append(f.label()).append('|').append(f.value()).append('\n');
                }
            }
        }
        sb.append("base|").append(evaluation.base() == null ? "" : evaluation.base());
        return sb.toString();
    }

    /** The checked {@code NoSuchAlgorithmException} is propagated rather than wrapped in a raw
     *  runtime exception (ArchUnit forbids those outside techcore): it rides the same degrade path
     *  as every other prose failure — no hash, no cache, no prose, still a 200. */
    private static String sha256Hex(String value) throws NoSuchAlgorithmException {
        byte[] digest = MessageDigest.getInstance("SHA-256")
            .digest(value.getBytes(StandardCharsets.UTF_8));
        StringBuilder hex = new StringBuilder(digest.length * 2);
        for (byte b : digest) {
            hex.append(Character.forDigit((b >> 4) & 0xF, 16))
                .append(Character.forDigit(b & 0xF, 16));
        }
        return hex.toString();
    }

    /**
     * The day's numbers, facts and deterministic signals — nothing invented. The UI tiles are rendered as sentences
     * here only (mezo-r36n9.573: "étkezés időben: 0%" and "napok: 7 / 7" were misread); the app shows them untouched.
     */
    private static String userMessage(LocalDate date, DayEvaluation evaluation,
        List<DayReviewJson.ContextSignal> signals, DayInputs inputs, int targetMin, boolean claude,
        List<String> movements) {
        StringBuilder sb = new StringBuilder();
        sb.append("Nap: ").append(date).append(" (")
            .append(date.getDayOfWeek().getDisplayName(java.time.format.TextStyle.FULL, Locale.forLanguageTag("hu")))
            .append(", lezárt nap: „aznap”, ne „ma” vagy „tegnap”)\n");
        sb.append("Összpontszám (base, determinisztikus): ")
            .append(evaluation.base() == null ? "nincs" : evaluation.base()).append('\n');
        sb.append("\nDimenziók:\n");
        for (DayEvaluationEngine.DayDimension d : evaluation.dimensions()) {
            if (claude && "rhythm".equals(d.id())) {
                continue;   // the average of EARLIER days: Claude told it as this day's rhythm (mezo-r36n9.573)
            }
            sb.append("- ").append(d.id()).append(" (").append(d.label()).append("): ")
                .append(d.score() == null ? "nincs pont" : d.score())
                .append(" · státusz ").append(d.status())
                .append(" · súly ").append(String.format(Locale.ROOT, "%.2f", d.weight()))
                .append('\n');
            if ("nutrition".equals(d.id()) && "NO_DATA".equals(d.status())) {
                sb.append(inputs.kcal() == null ? "    erre a napra nincs beírt étkezés\n"
                    : "    van beírt étkezés, de nincs napi cél, ezért nincs pontja\n");
            }
            if (d.facts() != null) {
                for (DimFact f : d.facts()) {
                    String line = factLine(d.id(), f, inputs.sleepH(), targetMin);
                    if (line != null) {
                        sb.append("    ").append(line).append('\n');
                    }
                }
            }
        }
        if (!movements.isEmpty()) {
            sb.append("\nElvégzett sport és mozgás ezen a napon (ezek lehetnek ugyanazok az alkalmak, mint a fenti edzések, ne add össze őket):\n");
            movements.forEach(m -> sb.append("- ").append(m).append('\n'));
        }
        sb.append("\nNem pontozott kontextus-jelek (determinisztikus, NE találj ki továbbiakat):\n");
        if (signals.isEmpty()) {
            sb.append("- nincs\n");
        } else {
            for (DayReviewJson.ContextSignal s : signals) {
                sb.append("- ").append(signalLine(s, targetMin)).append('\n');
            }
        }
        return sb.toString();
    }

    /** One tile in words, or null when there is nothing a reader could use. */
    private static String factLine(String dimension, DimFact f, Double sleepH, int targetMin) {
        String value = f.value();
        return switch (dimension + "|" + f.label()) {
            case "nutrition|kcal" -> pairLine("kcal", value, "kcal");
            case "nutrition|fehérje" -> pairLine("fehérje", value, "g");
            case "nutrition|c · f" -> macroLine(value);
            case "sleep|alvás" -> sleepH == null ? "alvás: nincs adat" : sleepLine(sleepH, targetMin);
            case "sleep|minőség" -> value.startsWith("Q")
                ? "alvás minősége: " + value.substring(1) + "/10" : "alvás minősége: nincs adat";
            case "logging|étkezés időben" -> timingLine(value);
            case "logging|víz" -> "✓".equals(value) ? "víz: rögzítve" : "víz: nincs rögzítve";
            case "logging|check-in" -> "bejelentkezés: " + value.replace(" / ", " a ") + "-ből";
            case "rhythm|napok" -> "az ezt megelőző " + value.substring(value.indexOf('/') + 1).trim()
                + " napból " + value.substring(0, value.indexOf('/')).trim()
                + " napról van értékelés (a ritmus ezek átlaga; nem ennek a napnak a teljesítménye és nem "
                + "bejelentkezés)";
            default -> f.label() + ": " + value;
        };
    }

    /** {@code "1610 / 3100"} (the tile's "had / target") with the gap already subtracted. */
    private static String pairLine(String label, String value, String unit) {
        Matcher m = PAIR.matcher(value);
        if (!m.matches()) {
            return label + ": " + value.replace("–", "nincs adat");
        }
        long had = Long.parseLong(m.group(1));
        long target = Long.parseLong(m.group(2));
        String gap = had == target ? "pont a cél" : Math.abs(target - had) + " " + unit
            + (had < target ? " hiányzik a célhoz" : " a cél felett");
        return label + ": " + had + " " + unit + ", a cél " + target + " " + unit + " (" + gap + ")";
    }

    /** The "c · f" tile is two eaten amounts; without its letters' meaning it was guesswork. */
    private static String macroLine(String value) {
        String[] sides = value.split(" · ");
        return sides.length == 2 ? "szénhidrát " + sides[0] + " · zsír " + sides[1] : "szénhidrát és zsír: " + value;
    }

    private static String sleepLine(double hours, int targetMin) {
        long minutes = Math.round(hours * 60);
        long target = targetMin;
        String gap = minutes == target ? "pont a cél"
            : hm(Math.abs(target - minutes)) + (minutes < target ? " kevesebb a célnál" : " több a célnál");
        return "alvás: " + hm(minutes) + ", a cél " + hm(target) + " (" + gap + ")";
    }

    private static String hm(long minutes) {
        long h = minutes / 60;
        long m = minutes % 60;
        return h == 0 ? m + " perc" : m == 0 ? h + " óra" : h + " óra " + m + " perc";
    }

    /** The share of meals written down when they were eaten; "–" (no timing data) says nothing. */
    private static String timingLine(String value) {
        return switch (value) {
            case "–" -> null;
            case "100%" -> "az étkezések mindegyikét az evés idejében írta be";
            case "0%" -> "az étkezések közül egyet sem írt be az evés idejében (utólag írta be; az evés ideje megvan)";
            default -> "az étkezések " + value + "-át írta be az evés idejében, a többit utólag";
        };
    }

    /** The two signals that are not one day's reading say so (the app keeps its short form). */
    private static String signalLine(DayReviewJson.ContextSignal s, int targetMin) {
        return switch (s.label()) {
            case "súlytrend" -> "súlytrend (heti átlagos változás, nem egy nap adata): " + s.value();
            case "alvás cél alatt" -> "aznappal együtt " + s.value().replace(" napja", "")
                + " egymást követő éjszaka nem jött össze az alváscél (" + hm(targetMin)
                + "); a többi éjszaka hossza és minősége itt nem ismert";
            default -> s.label() + ": " + s.value();
        };
    }

    /**
     * The model's answer, cleaned. Returns {@code null} for anything unusable (no JSON object, no
     * narrative) so the caller degrades rather than persisting an empty envelope. Anything
     * out-of-contract INSIDE a usable answer is dropped field by field: an over-range delta is
     * clamped, a reason-less adjustment is discarded entirely.
     */
    private DayReviewJson parse(String answer, List<DayReviewJson.ContextSignal> signals,
        DayEvaluation evaluation) {
        if (answer == null) {
            return null;
        }
        int start = answer.indexOf('{');
        int end = answer.lastIndexOf('}');
        if (start < 0 || end <= start) {
            return null;
        }
        ExtractedReview parsed =
            ModelJson.readValue(objectMapper, answer.substring(start, end + 1), ExtractedReview.class);
        List<String> narrative = narrative(parsed);
        if (narrative.isEmpty()) {
            return null;   // prose-less "prose" is not worth a row
        }
        return new DayReviewJson(narrative, notes(parsed, evaluation), highlights(parsed),
            adjustment(parsed), signals);
    }

    private static List<String> narrative(ExtractedReview parsed) {
        if (parsed.narrative() == null) {
            return List.of();
        }
        return parsed.narrative().stream()
            .filter(p -> p != null && !p.isBlank())
            .map(String::trim)
            .toList();
    }

    /** Notes by dimension id. A model that keys one by the label it read („Alvás") still gets it shown (mezo-r36n9.573). */
    private static Map<String, String> notes(ExtractedReview parsed, DayEvaluation evaluation) {
        if (parsed.dimensionNotes() == null) {
            return Map.of();
        }
        Map<String, String> out = new LinkedHashMap<>();
        for (Map.Entry<String, String> e : parsed.dimensionNotes().entrySet()) {
            String raw = e.getValue();
            if (e.getKey() == null || raw == null || raw.isBlank()) {
                continue;
            }
            String trimmed = raw.trim();
            String key = e.getKey().trim();
            String id = evaluation.dimensions().stream()
                .filter(d -> key.equalsIgnoreCase(d.label())).map(DayEvaluationEngine.DayDimension::id)
                .findFirst().orElse(key);
            out.put(id,
                trimmed.length() <= NOTE_MAX ? trimmed : trimmed.substring(0, NOTE_MAX));
        }
        return out;
    }

    /**
     * Up to three highlights, each with a {@code kind} the frontend can actually render. The
     * contract types {@code kind} as a free string but documents it as {@code key|pattern|win},
     * and the day page switches on it to pick a chip colour — so a model-invented kind is
     * normalised to {@code key} rather than passed through to fall out of that mapping. The label
     * is the load-bearing half; the kind is presentation.
     */
    private static List<DayReviewJson.Highlight> highlights(ExtractedReview parsed) {
        if (parsed.highlights() == null) {
            return List.of();
        }
        return parsed.highlights().stream()
            .filter(h -> h != null && h.label() != null && !h.label().isBlank())
            .limit(HIGHLIGHT_MAX)
            .map(h -> new DayReviewJson.Highlight(kind(h.kind()), h.label().trim()))
            .toList();
    }

    /** {@code key|pattern|win}, or {@code key} for anything blank, unknown or invented. */
    private static String kind(String raw) {
        String trimmed = raw == null ? "" : raw.trim().toLowerCase(Locale.ROOT);
        return HIGHLIGHT_KINDS.contains(trimmed) ? trimmed : "key";
    }

    /**
     * The clamp, and the discard. {@code delta} is an integer in [−5, +5] — anything outside is
     * clamped to the bound, and an adjustment WITHOUT a reason is thrown away entirely rather
     * than defaulted: an unexplained score nudge is exactly the thing the honesty rules forbid.
     */
    private static DayReviewJson.Adjustment adjustment(ExtractedReview parsed) {
        ExtractedAdjustment raw = parsed.adjustment();
        if (raw == null || raw.delta() == null || raw.reason() == null || raw.reason().isBlank()) {
            return null;
        }
        int delta = Math.max(DELTA_MIN, Math.min(DELTA_MAX, raw.delta()));
        return new DayReviewJson.Adjustment(delta, raw.reason().trim());
    }

    /** One live row per user+day (partial unique index) — rewritten in place on a hash change.
     *  Returns the saved row so the caller can read back its id (mezo-jcpt.9). */
    private DayReviewEntity upsert(UUID userId, LocalDate date, DayReviewEntity existing,
        DayReviewJson envelope, String hash) {
        DayReviewEntity row = existing != null ? existing : new DayReviewEntity();
        row.setCreatedBy(userId);
        row.setDate(date);
        row.setEnvelope(envelope);
        row.setInputsHash(hash);
        row.setComputedAt(Instant.now());
        return dayReviewRepository.save(row);
    }

    // --- Wire assembly -------------------------------------------------------------------------

    private static DayEvaluationResponse response(LocalDate date, String state,
        DayEvaluation evaluation, List<DayReviewJson.ContextSignal> signals,
        ProseResult prose) {
        DayReviewJson envelope = prose == null ? null : prose.envelope();
        DayReviewJson.Adjustment adjustment = envelope == null ? null : envelope.adjustment();
        Integer base = evaluation.base();
        return DayEvaluationResponse.builder()
            .date(date)
            .state(state)
            .reviewId(prose == null ? null : prose.id())
            .base(base)
            .score(score(base, adjustment))
            .adjustment(adjustment == null ? null : DayEvaluationResponseAdjustment.builder()
                .delta(adjustment.delta()).reason(adjustment.reason()).build())
            .narrative(envelope == null || envelope.narrative() == null
                ? List.of() : envelope.narrative())
            .highlights(envelope == null || envelope.highlights() == null ? List.of()
                : envelope.highlights().stream()
                    .map(h -> DayEvaluationResponseHighlightsInner.builder()
                        .kind(h.kind()).label(h.label()).build())
                    .toList())
            .context(signals.stream()
                .map(s -> DayDimensionFactsInner.builder().label(s.label()).value(s.value()).build())
                .toList())
            .dimensions(dimensions(evaluation, envelope))
            .build();
    }

    /** {@code base + delta}, clamped to 0..100 — and {@code base} itself stays on the wire. */
    private static Integer score(Integer base, DayReviewJson.Adjustment adjustment) {
        if (base == null) {
            return null;
        }
        int delta = adjustment == null ? 0 : adjustment.delta();
        return Math.max(SCORE_MIN, Math.min(SCORE_MAX, base + delta));
    }

    private static List<io.mrkuhne.mezo.api.dto.DayDimension> dimensions(DayEvaluation evaluation,
        DayReviewJson envelope) {
        Map<String, String> notes = envelope == null || envelope.dimensionNotes() == null
            ? Map.of() : envelope.dimensionNotes();
        List<io.mrkuhne.mezo.api.dto.DayDimension> out = new ArrayList<>();
        for (DayEvaluationEngine.DayDimension d : evaluation.dimensions()) {
            out.add(io.mrkuhne.mezo.api.dto.DayDimension.builder()
                .id(d.id())
                .label(d.label())
                .weight(BigDecimal.valueOf(d.weight()).setScale(4, RoundingMode.HALF_UP))
                .score(d.score())
                .status(d.status())
                .facts(d.facts() == null ? List.of() : d.facts().stream()
                    .map(f -> DayDimensionFactsInner.builder()
                        .label(f.label()).value(f.value()).build())
                    .toList())
                // a note only ever belongs to a DONE dimension — the prompt asks for those only,
                // and a note on a degraded dimension would be prose about absent data
                .note(DONE.equals(d.status()) ? notes.get(d.id()) : null)
                .build());
        }
        return out;
    }

    private static String fmt1(double value) {
        return String.format(Locale.ROOT, "%.1f", value);
    }

    private static String fmt2(double value) {
        return String.format(Locale.ROOT, "%.2f", value);
    }
}
