package io.mrkuhne.mezo.feature.boop.service;

import io.mrkuhne.mezo.api.dto.BoopBrief;
import io.mrkuhne.mezo.api.dto.BoopMetric;
import io.mrkuhne.mezo.feature.boop.config.BoopProperties;
import io.mrkuhne.mezo.feature.boop.entity.BoopBriefEntity;
import io.mrkuhne.mezo.feature.boop.mapper.BoopBriefMapper;
import io.mrkuhne.mezo.feature.boop.port.BoopCapacityPort;
import io.mrkuhne.mezo.feature.boop.repository.BoopBriefRepository;
import io.mrkuhne.mezo.feature.boop.service.BoopScores.Scores;
import io.mrkuhne.mezo.feature.boop.service.BoopVerdictWriter.Verdicts;
import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.context.ContextProfile;
import io.mrkuhne.mezo.feature.lifelog.service.FindingShelf;
import io.mrkuhne.mezo.feature.lifelog.service.LifeContext;
import io.mrkuhne.mezo.feature.wearable.config.WearableProperties;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.time.temporal.ChronoUnit;
import java.util.HexFormat;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ConcurrentHashMap;
import java.util.function.BiFunction;
import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import tools.jackson.databind.ObjectMapper;

/**
 * The Boop morning brief of one owner-local day (Boop S3, mezo-r36n9.7), cached per day in
 * {@code boop_brief}.
 *
 * <p>{@link #get}: assemble the day → input hash → the stored row has the same hash: its payload
 * comes back as is (no scoring, no LLM call); otherwise scores + energy curve + verdicts are
 * computed and the row is upserted. The hash covers what should change the words or what the
 * brief shows: last night (id and its content, so an edited night counts), the calendar (count and
 * every event), the meals (count and logged count), the weight, the session (title and time), the
 * recovery state, the pending observations (sorted ids — a decided one leaves the list), the
 * check-ins (slot and done flag — one done on the web counts), the intention (creed and foci) and a
 * coarse time-of-day bucket of the owner zone (reggel &lt; 12:00, délután 12–18, este ≥ 18; a past
 * day is always este), so time-dependent sentences ("a nap nagy része még előtted") refresh at most
 * three times a day. Steps, HR and the exact clock are deliberately NOT in it — they move all day
 * and would re-call the LLM on every open.
 *
 * <p>{@link #regenerate}: a user-asked rebuild, always generated, at most
 * {@code mezo.boop.regen-per-day} times per day's row, then 409 {@code BOOP_REGENERATE_LIMIT_REACHED}
 * (refused before the LLM call).
 *
 * <p>"Now" is the server clock in the owner zone ({@code mezo.wearable.zone}); a past date is judged
 * as of 23:59 of that day; a date after today in that zone is a 400 (the phone asks for today or the
 * past only). No {@code @Transactional} here: generation (the LLM call) runs outside any
 * transaction, only {@link BoopBriefStore#upsert} is one.
 *
 * <p>The model's words (mezo-r36n9.24): the request waits at most {@code mezo.boop.llm-timeout} for
 * them and otherwise answers with the rule words ({@code ai_words = false}); the model call keeps
 * running and its late words are written onto that row if its inputs have not moved, so the next open
 * shows them. A rule-only row older than {@link #RULE_RETRY} (its call failed) is regenerated on the
 * next open. Two racing first requests of one day both
 * generate; the INSERT that loses on the unique index re-reads the row and answers with the
 * winner's brief (never a 500). Everything is keyed by the owner id.
 */
@Slf4j
@Service
public class BoopBriefService {

    private static final LocalTime END_OF_DAY = LocalTime.of(23, 59);
    private static final LocalTime LUNCH_FROM = LocalTime.of(11, 0);
    private static final LocalTime LUNCH_TO = LocalTime.of(15, 0);
    private static final LocalTime NOON = LocalTime.NOON;
    private static final LocalTime EVENING = LocalTime.of(18, 0);
    /** Words younger than this are not rewritten yet: logging three things in a row costs one call. */
    private static final Duration REWRITE_AFTER = Duration.ofMinutes(10);
    /** A rule-only row older than this is regenerated on the next open (its model call failed). */
    static final Duration RULE_RETRY = Duration.ofMinutes(10);

    private final BoopDayAssembler assembler;
    private final BoopVerdictWriter verdictWriter;
    private final BoopBriefMapper mapper;
    private final BoopCapacityPort capacityPort;
    private final BoopBriefRepository briefs;
    private final BoopBriefStore store;
    private final ObjectMapper objectMapper;
    private final BoopProperties props;
    private final BoopScores scores;
    private final ZoneId zone;
    private final LifeContext lifeContext;
    private final FindingShelf shelf;
    private final SensitivityGate gate;
    /** When the rewrite of a day's words last started: one at a time, and a failed one waits like a young text. */
    private final Map<String, Instant> rewrites = new ConcurrentHashMap<>();

    public BoopBriefService(BoopDayAssembler assembler, BoopVerdictWriter verdictWriter, BoopBriefMapper mapper,
                            BoopCapacityPort capacityPort, BoopBriefRepository briefs, BoopBriefStore store, ObjectMapper objectMapper,
                            BoopProperties props, WearableProperties wearableProperties,
                            LifeContext lifeContext, FindingShelf shelf, SensitivityGate gate) {
        this.assembler = assembler;
        this.verdictWriter = verdictWriter;
        this.mapper = mapper;
        this.capacityPort = capacityPort;
        this.briefs = briefs;
        this.store = store;
        this.objectMapper = objectMapper;
        this.props = props;
        this.scores = new BoopScores(props);
        this.zone = ZoneId.of(wearableProperties.zone());
        this.lifeContext = lifeContext;
        this.shelf = shelf;
        this.gate = gate;
    }

    public BoopBrief get(UUID owner, LocalDate date) {
        return get(owner, date, Instant.now());
    }

    /** Clock-explicit variant — the tested one. */
    public BoopBrief get(UUID owner, LocalDate date, Instant now) {
        requireNotFuture(date, now);
        BoopDay day = assembler.assemble(owner, date);
        BoopCapacityPort.View capacity = capacity(owner, date);
        LocalTime localNow = localNow(date, now);
        Scores live = scores.compute(day, localNow);
        BriefKey key = key(owner, day, localNow, capacity, live);
        Optional<BoopBriefEntity> existing = briefs.findByCreatedByAndDate(owner, date);
        if (existing.isPresent() && key.sameShown(BriefKey.stored(existing.get().getInputHash()))) {
            BoopBriefEntity row = existing.get();
            // A rule-only row is still waiting for its late model words; past RULE_RETRY its call failed
            // and this open asks the model again.
            if (row.isAiWords() || row.getGeneratedAt().isAfter(now.minus(RULE_RETRY))) {
                if (row.isAiWords() && !key.sameFacts(BriefKey.stored(row.getInputHash()))) {
                    rewriteBehind(owner, day, capacity, key, row, now);
                }
                return fresh(read(row), day, localNow, live);
            }
        }
        return generateAndStore(owner, day, capacity, key.toString(), now, false);
    }

    /**
     * The stored brief only refreshes on an input-hash change; today's Regeneráció and Terhelés follow the live day
     * on every read (a late pulse, steps, a just-logged session). A past day keeps its stored recovery score, and its
     * Terhelés band comes from that score (mezo-r36n9.288.21).
     */
    private BoopBrief fresh(BoopBrief stored, BoopDay day, LocalTime localNow, Scores live) {
        if (!END_OF_DAY.equals(localNow)) {
            return mapper.overlay(stored, day, live);
        }
        stored.setTerheles(mapper.terheles(scores.terheles(day, formaOf(stored).getScore())));
        return stored;
    }

    public BoopBrief regenerate(UUID owner, LocalDate date) {
        return regenerate(owner, date, Instant.now());
    }

    /** Clock-explicit variant — the tested one. */
    public BoopBrief regenerate(UUID owner, LocalDate date, Instant now) {
        requireNotFuture(date, now);
        Optional<BoopBriefEntity> existing = briefs.findByCreatedByAndDate(owner, date);
        if (existing.isPresent() && existing.get().getRegenCount() >= props.regenPerDay()) {
            throw BoopBriefStore.limitReached();
        }
        BoopDay day = assembler.assemble(owner, date);
        BoopCapacityPort.View capacity = capacity(owner, date);
        LocalTime localNow = localNow(date, now);
        return generateAndStore(owner, day, capacity,
            key(owner, day, localNow, capacity, scores.compute(day, localNow)).toString(), now, true);
    }

    /**
     * The day's capacity, or null when the feature is off or the read failed (a warning, never a failed brief).
     * The read uses stored or rule event scores only; it never waits for the scoring model.
     */
    private BoopCapacityPort.View capacity(UUID owner, LocalDate date) {
        try {
            return capacityPort.read(owner, date);
        } catch (RuntimeException e) {
            log.warn("Boop brief: capacity unavailable, serving the brief without it: {}", e.getMessage());
            return null;
        }
    }

    private BoopBrief generateAndStore(UUID owner, BoopDay day, BoopCapacityPort.View capacity, String hash,
                                       Instant now, boolean manual) {
        LocalTime localNow = localNow(day.date(), now);
        Words asked = ask(owner, day, capacity, localNow);
        Verdicts v = verdictWriter.await(asked.late(), asked.rules());
        boolean aiWords = v != asked.rules();
        Instant generatedAt = now.truncatedTo(ChronoUnit.MICROS);
        BoopBrief brief = asked.brief(v, generatedAt);
        String payload = objectMapper.writeValueAsString(brief);
        BoopBrief answer = brief;
        try {
            store.upsert(owner, day.date(), hash, payload, generatedAt, aiWords, manual, props.regenPerDay());
        } catch (DataIntegrityViolationException raced) {
            // Only "a parallel first request won" (uq_boop_brief_user_date) if the row now really
            // exists; any other integrity failure is rethrown, never swallowed.
            Optional<BoopBriefEntity> winner = briefs.findByCreatedByAndDate(owner, day.date());
            if (winner.isEmpty()) {
                throw raced;
            }
            if (manual) {
                // A manual regeneration still has to be counted (and capped) on the winner's row.
                store.upsert(owner, day.date(), hash, payload, generatedAt, aiWords, true, props.regenPerDay());
            } else {
                answer = fresh(read(winner.get()), day, localNow, scores.compute(day, localNow));
            }
        }
        if (!aiWords) {
            keepLateWords(owner, day.date(), asked, hash, generatedAt);
        }
        return answer;
    }

    /**
     * Something was logged that the page itself does not show: he reads the words he has, and the new ones replace them
     * when the model is done. Not sooner than {@link #REWRITE_AFTER} after the last words, so logging in a row is one
     * call; not at all if the row got newer words meanwhile.
     */
    private void rewriteBehind(UUID owner, BoopDay day, BoopCapacityPort.View capacity, BriefKey key,
                               BoopBriefEntity row, Instant now) {
        Instant due = now.minus(REWRITE_AFTER);
        if (row.getGeneratedAt().isAfter(due)) {
            return;
        }
        boolean[] mine = new boolean[1];
        rewrites.compute(owner + "|" + day.date(), (k, started) -> {
            mine[0] = started == null || !started.isAfter(due);
            return mine[0] ? now : started;
        });
        if (!mine[0]) {
            return;
        }
        String replaced = row.getInputHash();
        Instant generatedAt = now.truncatedTo(ChronoUnit.MICROS);
        Words asked = ask(owner, day, capacity, localNow(day.date(), now));
        asked.late().thenAccept(words -> {
            if (words == null) {
                return; // the old words stay; a later open asks again
            }
            try {
                store.rewrite(owner, day.date(), replaced, key.toString(),
                    objectMapper.writeValueAsString(asked.brief(words, generatedAt)), generatedAt);
            } catch (RuntimeException e) {
                log.warn("Boop brief rewrite not stored: {}", e.getMessage());
            }
        });
    }

    /**
     * What the words were written from: the page itself (its change is answered at once) and everything logged (its
     * change is rewritten behind). A past day's words follow its page only: a brief is about the day it was read on.
     */
    private BriefKey key(UUID owner, BoopDay day, LocalTime localNow, BoopCapacityPort.View capacity, Scores live) {
        String shown = inputHash(day, localNow, capacity, live);
        return END_OF_DAY.equals(localNow) ? BriefKey.ofPage(shown)
            : BriefKey.of(shown, lifeContext.fingerprint(owner, AiFeature.BRIEF.profile().orElseThrow(), day.date()));
    }

    /** One question to the model: the rule words to show meanwhile, its answer on the way, and the brief made of either. */
    private record Words(Verdicts rules, CompletableFuture<Verdicts> late,
                         BiFunction<Verdicts, Instant, BoopBrief> maker) {

        BoopBrief brief(Verdicts words, Instant generatedAt) {
            return maker.apply(words, generatedAt);
        }
    }

    private Words ask(UUID owner, BoopDay day, BoopCapacityPort.View capacity, LocalTime localNow) {
        Optional<BoopBrief> closed = closedDay(owner, day.date(), localNow);
        Scores live = scores.compute(day, localNow);
        Scores s = closed.map(c -> keepScore(c, day, live)).orElse(live);
        LocalTime sessionTime = day.session() == null ? null : day.session().time();
        double[] timing = EnergyCurveModel.hourly(s.forma(), sessionTime, lunch(day));
        double[] hourly = capacity == null ? timing
            : EnergyCurveModel.hourly(s.forma(), sessionTime, lunch(day), capacity.hourly19());
        Verdicts plain = verdictWriter.rules(day, s, localNow);
        Verdicts rules = capacity == null ? plain : plain.withCapacityReason(capacity.reasonFacts());
        // nobody asked for these words: the parts of his own words that only a question opens stay out (Atlas 4.2)
        OpenAreas open = gate.proactive();
        ContextProfile profile = AiFeature.BRIEF.profile().orElseThrow();
        String logged = lifeContext.assemble(owner, profile, day.date(), facts ->
                gate.shown(owner, SensitivityGate.measurements(open), SensitivityGate.CLOSED_PART, facts))
            .followedBy(shelf.render(owner, profile, day.date(), text -> open.allowsObservation(null, text))).text();
        return new Words(rules, verdictWriter.ask(day, s, localNow, rules, capacity, logged),
            (v, at) -> keepBreakdown(closed, mapper.toBrief(day, s, v, hourly, timing, capacity, props.stepsGoal(), at)));
    }

    /**
     * The stored brief of a past day that has a recovery score. A day stored while it was today never matches the
     * plain hash of a past day, so its first later open writes new words; its score stays what it was
     * (mezo-r36n9.288.21). A day stored without a score may get one.
     */
    private Optional<BoopBrief> closedDay(UUID owner, LocalDate date, LocalTime localNow) {
        return !END_OF_DAY.equals(localNow) ? Optional.empty()
            : briefs.findByCreatedByAndDate(owner, date).map(this::read).filter(b -> formaOf(b).getScore() != null);
    }

    private Scores keepScore(BoopBrief closed, BoopDay day, Scores live) {
        Integer forma = formaOf(closed).getScore();
        return new Scores(forma, live.alvas(), live.mozgas(), live.fuel(), live.pulzus(), live.pulzusBpm(),
            closed.getState().getValue(), scores.terheles(day, forma));
    }

    private static BoopBrief keepBreakdown(Optional<BoopBrief> closed, BoopBrief brief) {
        closed.ifPresent(c -> {
            brief.setRegeneracio(c.getRegeneracio());
            formaOf(brief).setCaption(formaOf(c).getCaption());
        });
        return brief;
    }

    private static BoopMetric formaOf(BoopBrief b) {
        return b.getMetrics().stream().filter(m -> m.getKey() == BoopMetric.KeyEnum.FORMA).findFirst().orElseThrow();
    }

    /** The model answered after the wait: its words go onto the day's row if the inputs are still the
     *  ones it was asked about and the row has no model words yet (mezo-r36n9.24). Runs on the pool. */
    private void keepLateWords(UUID owner, LocalDate date, Words asked, String key, Instant generatedAt) {
        asked.late().thenAccept(late -> {
            if (late == null) {
                return;
            }
            try {
                store.fillWords(owner, date, key, objectMapper.writeValueAsString(asked.brief(late, generatedAt)),
                    generatedAt);
            } catch (RuntimeException e) {
                log.warn("Boop brief late words not stored: {}", e.getMessage());
            }
        });
    }

    /** A pattern-valid but impossible date, or one after today: the same 400 field error the
     *  generated validation gives a malformed one. */
    public static SystemRuntimeErrorException invalidDate() {
        return new SystemRuntimeErrorException(SystemMessage.field("VALIDATION_INVALID_VALUE", "date").build(),
            HttpStatus.BAD_REQUEST);
    }

    void requireNotFuture(LocalDate date, Instant now) {
        if (date.isAfter(now.atZone(zone).toLocalDate())) {
            throw invalidDate();
        }
    }

    private BoopBrief read(BoopBriefEntity row) {
        return objectMapper.readValue(row.getPayload(), BoopBrief.class);
    }

    private LocalTime localNow(LocalDate date, Instant now) {
        ZonedDateTime local = now.atZone(zone);
        if (date.isBefore(local.toLocalDate())) {
            return END_OF_DAY;
        }
        return local.toLocalTime().truncatedTo(ChronoUnit.MINUTES);
    }

    /** The first logged meal between 11:00 and 15:00, else null. */
    static LocalTime lunch(BoopDay day) {
        return day.meals().stream()
            .filter(BoopDay.Meal::logged)
            .map(BoopDay.Meal::time)
            .filter(t -> t != null && !t.isBefore(LUNCH_FROM) && !t.isAfter(LUNCH_TO))
            .sorted()
            .findFirst()
            .orElse(null);
    }

    /** reggel / délután / este — the coarse part of the clock the brief's sentences depend on. */
    static String timeBucket(LocalTime localNow) {
        if (localNow.isBefore(NOON)) {
            return "reggel";
        }
        return localNow.isBefore(EVENING) ? "delutan" : "este";
    }

    static String inputHash(BoopDay d, LocalTime localNow) {
        return inputHash(d, localNow, null);
    }

    /**
     * Also covers the capacity verdict, demand units (0.1), the load ratio (0.05), the factors (key + effect) and each
     * demand item's level (so an event label regenerates), so a changed day regenerates. Every field an accepted
     * day adjustment can change is in it too (B7 K3 final review): the bedtime target (SHIFT_BEDTIME), the session's
     * time, minutes and per-exercise sets (SHIFT_SESSION_TIME / SHORTEN / LIGHTEN), its presence (MOVE / SKIP) and
     * each meal window's kcal (MOVE_MEAL_ENERGY) — so Ma shows the accepted change at once, not when the time bucket
     * rolls (one extra generation per accept).
     */
    /**
     * With the Terhelés state (mezo-r36n9.288.2): Boop's words refresh when the day crosses its target band, not
     * on every step (the number itself is overlaid fresh on each read), and when the weekly word changes. With the
     * Regeneráció word, its ok / estimate / nodata state, its warning, whether there is a pulse and which way the
     * morning check-in pulls the same way (mezo-r36n9.288.21). Past days
     * keep the plain hash.
     */
    static String inputHash(BoopDay d, LocalTime localNow, BoopCapacityPort.View capacity,
                            Scores live) {
        String base = inputHash(d, localNow, capacity);
        // A past day (judged as of its end) keeps its stored words: no regeneration of history on deploy.
        if (live == null || live.terheles() == null || END_OF_DAY.equals(localNow)) {
            return base;
        }
        BoopTerheles.Terheles t = live.terheles();
        BoopRegeneracio.Result r = live.regeneracio();
        return sha256(base + "|terheles:" + t.state() + (t.week() == null ? "" : "|week:" + t.week().state())
            + (r == null ? "" : "|regen:" + (r.score() == null ? "none" : live.state()) + ","
                + r.state().name().toLowerCase(java.util.Locale.ROOT) + "," + (r.warning() == null ? "n" : "y")
                + "," + (r.pulzus() != null ? "pulse" : d.restingHr() != null ? "learning" : "nopulse")
                // the words name the pulse's kind; appended only for the night's, so a watch day's hash is unchanged
                + (d.regen().nightPulse() ? "@night" : "")
                + "," + checkinDirection(r)));
    }

    /** Which way the morning answers pull, so a turned answer gets new words and a small edit does not. */
    private static String checkinDirection(BoopRegeneracio.Result r) {
        return r.contributors().stream().filter(c -> "checkin".equals(c.key()) && c.points() != null)
            .map(c -> c.points() > 0 ? "up" : c.points() < 0 ? "down" : "flat").findFirst().orElse("none");
    }

    static String inputHash(BoopDay d, LocalTime localNow, BoopCapacityPort.View capacity) {
        StringBuilder b = new StringBuilder("v3|").append(d.date()).append("|t:").append(timeBucket(localNow));
        b.append("|bed:").append(d.bedtimeTarget());
        BoopDay.Sleep s = d.sleep();
        b.append("|night:");
        if (s != null) {
            b.append(s.id()).append(',').append(s.bedtime()).append(',').append(s.wakeup()).append(',')
                .append(s.totalMin()).append(',').append(s.deepMin()).append(',').append(s.remMin()).append(',')
                .append(s.lightMin()).append(',').append(s.awakeMin()).append(',').append(s.quality()).append(',')
                .append(s.hypnogram() == null ? 0 : s.hypnogram().size());
        }
        b.append("|cal:").append(d.calendar().count());
        for (BoopDay.CalendarItem e : d.calendar().events()) {
            b.append(';').append(e.title()).append(',').append(e.start()).append(',').append(e.end())
                .append(',').append(e.allDay());
        }
        b.append("|meals:").append(d.meals().size()).append(',')
            .append(d.meals().stream().filter(BoopDay.Meal::logged).count());
        for (BoopDay.Meal m : d.meals()) {
            b.append(';').append(m.slot()).append(',').append(m.kcal());
        }
        b.append("|weight:");
        if (d.weight() != null) {
            b.append(d.weight().kg()).append(',').append(d.weight().trendKg());
        }
        b.append("|session:");
        if (d.session() != null) {
            b.append(d.session().title()).append(',').append(d.session().time()).append(',')
                .append(d.session().done()).append(',').append(d.session().minutes());
            if (d.session().exercises() != null) {
                for (BoopDay.Exercise e : d.session().exercises()) {
                    b.append(';').append(e.name()).append('=').append(e.sets());
                }
            }
        }
        if (!d.sport().isEmpty()) { // only when present, so a sport-less day keeps its hash (mezo-r36n9.201)
            b.append("|sport:");
            for (BoopDay.Sport sp : d.sport()) {
                b.append(sp.sport()).append(',').append(sp.time()).append(',').append(sp.done()).append(';');
            }
        }
        if (!d.movements().today().isEmpty() || !d.movements().yesterday().isEmpty()) { // the same rule
            b.append("|moved:").append(d.movements().today()).append(d.movements().yesterday());
        }
        b.append("|recovery:");
        if (d.recovery() != null) {
            b.append(d.recovery().reason()).append(',').append(d.recovery().day());
        }
        b.append("|obs:");
        d.observations().stream().map(BoopDay.Observation::id).sorted()
            .forEach(id -> b.append(id).append(';'));
        b.append("|checkins:");
        for (BoopDay.Checkin c : d.checkins()) {
            b.append(c.slot()).append(',').append(c.done()).append(';');
        }
        b.append("|intention:");
        if (d.intention() != null) {
            b.append(d.intention().creed()).append(',').append(d.intention().foci());
        }
        if (capacity != null) {
            b.append("|capacity:").append(capacity.verdict()).append(',')
                .append(String.format(java.util.Locale.ROOT, "%.1f", capacity.demandUnits())).append(',')
                .append(String.format(java.util.Locale.ROOT, "%.2f", Math.round(capacity.ratio() * 20) / 20.0));
            for (BoopCapacityPort.Factor f : capacity.factors()) {
                b.append(';').append(f.key()).append('=').append(f.effect());
            }
            // an event label (Merít / Semleges / Feltölt) re-scores its item: its level changes the brief even when
            // the day's units round to the same tenth; the label itself too (the stored brief shows it on the row)
            b.append("|items:");
            for (BoopCapacityPort.Item i : capacity.demand()) {
                b.append(i.eventKey()).append('@').append(i.start()).append('=').append(i.level())
                    .append('/').append(i.effect()).append(';');
            }
        }
        return sha256(b.toString());
    }

    private static String sha256(String s) {
        try {
            return HexFormat.of().formatHex(
                MessageDigest.getInstance("SHA-256").digest(s.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            // SHA-256 is mandatory on every JVM (java.security.MessageDigest spec).
            throw new AssertionError(e);
        }
    }
}
