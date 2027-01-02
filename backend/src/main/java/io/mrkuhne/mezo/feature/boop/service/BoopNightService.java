package io.mrkuhne.mezo.feature.boop.service;

import io.mrkuhne.mezo.api.dto.BoopDaytimeSleep;
import io.mrkuhne.mezo.api.dto.BoopHypnogramSegment;
import io.mrkuhne.mezo.api.dto.BoopNight;
import io.mrkuhne.mezo.api.dto.BoopNightBefore;
import io.mrkuhne.mezo.api.dto.BoopNightBeforeItem;
import io.mrkuhne.mezo.api.dto.BoopNightReview;
import io.mrkuhne.mezo.api.dto.BoopNightRow;
import io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepLogEntity;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.DaytimeSleepService;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.DaytimeSleepService.DaytimeSleep;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepAnchorPort;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepTargetPort;
import io.mrkuhne.mezo.feature.boop.entity.BoopNightReviewEntity;
import io.mrkuhne.mezo.feature.boop.port.BoopDayAdjustmentPort;
import io.mrkuhne.mezo.feature.boop.repository.BoopNightReviewRepository;
import io.mrkuhne.mezo.feature.boop.service.NightFacts.Night;
import io.mrkuhne.mezo.feature.wearable.config.WearableProperties;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.Comparator;
import java.util.HexFormat;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ConcurrentHashMap;
import java.util.function.Function;
import java.util.stream.Collectors;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.core.task.AsyncTaskExecutor;
import org.springframework.stereotype.Service;
import tools.jackson.databind.ObjectMapper;

/**
 * The sleep page's read model (mezo-r36n9.595): the last 30 days' nights and the written evaluation of the last one.
 * A request never waits for the model: a night without its evaluation answers with the rule words and
 * {@code reviewState = writing}, and the model writes in the background. One evaluation belongs to one night
 * ({@code night_key}); a corrected night or a moved bedtime target gets a new one. While the new one is written, the
 * words the model wrote of the same night stay (mezo-r36n9.634): only the evening or tonight's bedtime moved, so
 * they are still true of the night. A past day is never written again.
 */
@Slf4j
@Service
public class BoopNightService {

    static final int NIGHTS_DAYS = 30;
    static final String READY = "ready";
    static final String WRITING = "writing";
    static final String NONE = "none";

    private final SleepLogRepository sleepLogs;
    private final DaytimeSleepService daytimeSleeps;
    private final SleepAnchorPort sleepAnchor;
    private final SleepTargetPort sleepTarget;
    private final BoopDayAdjustmentPort adjustments;
    private final BoopDayAssembler assembler;
    private final NightEveningReader evenings;
    private final NightReviewWriter writer;
    private final BoopNightReviewRepository reviews;
    private final NightReviewStore store;
    private final ObjectMapper objectMapper;
    private final AsyncTaskExecutor executor;
    private final ZoneId zone;
    /** The evaluations being written now: two opens of the page ask the model once. */
    private final Map<String, CompletableFuture<Void>> inFlight = new ConcurrentHashMap<>();
    /** A night that keeps changing, or words that cannot be stored, are not paid for more often than this. */
    static final int WRITES_A_DAY = 6;
    /** What was asked of the model for each user's night; a restart starts the count again. */
    private final Map<String, Asked> asked = new ConcurrentHashMap<>();

    /** {@code failedAt}: the model gave nothing usable and the words it wrote before were kept; it is not asked again at once. */
    private record Asked(int times, String key, Instant failedAt) {}

    public BoopNightService(SleepLogRepository sleepLogs, DaytimeSleepService daytimeSleeps,
                            SleepAnchorPort sleepAnchor, SleepTargetPort sleepTarget,
                            BoopDayAdjustmentPort adjustments, BoopDayAssembler assembler, NightEveningReader evenings,
                            NightReviewWriter writer,
                            BoopNightReviewRepository reviews, NightReviewStore store, ObjectMapper objectMapper,
                            @Qualifier("applicationTaskExecutor") AsyncTaskExecutor executor,
                            WearableProperties wearableProperties) {
        this.sleepLogs = sleepLogs;
        this.daytimeSleeps = daytimeSleeps;
        this.sleepAnchor = sleepAnchor;
        this.sleepTarget = sleepTarget;
        this.adjustments = adjustments;
        this.assembler = assembler;
        this.evenings = evenings;
        this.writer = writer;
        this.reviews = reviews;
        this.store = store;
        this.objectMapper = objectMapper;
        this.executor = executor;
        this.zone = ZoneId.of(wearableProperties.zone());
    }

    public BoopNight get(UUID owner, LocalDate date) {
        return get(owner, date, Instant.now());
    }

    /** Clock-explicit variant — the tested one. */
    public BoopNight get(UUID owner, LocalDate date, Instant now) {
        LocalDate today = now.atZone(zone).toLocalDate();
        if (date.isAfter(today)) {
            throw BoopBriefService.invalidDate();
        }
        List<Night> nights = nights(owner, date);
        BoopNight out = new BoopNight();
        out.setDate(date.toString());
        out.setNights(nights.stream().map(BoopNightService::row).toList());
        out.setDaytime(daytimeSleeps.between(owner, date.minusDays(NIGHTS_DAYS - 1L), date).stream()
            .map(BoopNightService::daytime).toList());
        Night last = lastNight(nights, date);
        Optional<BoopNightReviewEntity> stored = last == null ? Optional.empty()
            : reviews.findByCreatedByAndDate(owner, date);
        if (last == null || (date.isBefore(today) && stored.isEmpty())) {
            out.setReviewState(NONE);
            return out;
        }
        BoopDay day = assembler.assemble(owner, date);
        NightEvening evening = evenings.read(owner, nights, last, day).orElse(null);
        if (date.isBefore(today) || isCurrent(stored, key(last, bedtime(owner, date), evening), now)) {
            NightReview words = objectMapper.readValue(stored.orElseThrow().getPayload(), NightReview.class);
            out.setReviewState(READY);
            out.setReview(dto(words));
            out.setBefore(before(evening, words.before()));
            return out;
        }
        out.setReviewState(writer.available() && mayAsk(owner, date, now) ? WRITING : READY);
        // the model's own words are still about this night and this bedtime: they stay until new ones are there
        Optional<BoopNightReviewEntity> kept = kept(stored, nightPart(last, bedtime(owner, date)));
        // the rule words need nothing of the day before: that day is assembled for the model only
        out.setReview(dto(kept.isPresent() ? objectMapper.readValue(kept.get().getPayload(), NightReview.class)
            : facts(owner, date, now, nights, last, day, null, evening).ruleReview()));
        out.setBefore(before(evening, null)); // what changed is named at once: the rule's sentence on the evening
        prepare(owner, date, now, nights, last, day, evening);
        return out;
    }

    /**
     * Writes the night's evaluation in the background if it has none yet, so the page finds it ready; completes when
     * it is stored (or when there was nothing to do), never exceptionally.
     */
    public CompletableFuture<Void> prepare(UUID owner, LocalDate date, Instant now) {
        if (date.isBefore(now.atZone(zone).toLocalDate())) { // a past day is never written again
            return CompletableFuture.completedFuture(null);
        }
        List<Night> nights = nights(owner, date);
        Night last = lastNight(nights, date);
        if (last == null || !writer.available()) {
            return CompletableFuture.completedFuture(null);
        }
        BoopDay day = assembler.assemble(owner, date);
        return prepare(owner, date, now, nights, last, day, evenings.read(owner, nights, last, day).orElse(null));
    }

    private CompletableFuture<Void> prepare(UUID owner, LocalDate date, Instant now, List<Night> nights, Night last,
                                            BoopDay day, NightEvening evening) {
        if (!writer.available() || !mayAsk(owner, date, now)) {
            return CompletableFuture.completedFuture(null);
        }
        LocalTime bedtime = bedtime(owner, date);
        String key = key(last, bedtime, evening);
        String nightPart = nightPart(last, bedtime);
        if (isCurrent(reviews.findByCreatedByAndDate(owner, date), key, now)) {
            return CompletableFuture.completedFuture(null);
        }
        String flight = owner + "|" + date + "|" + key;
        CompletableFuture<Void> job = new CompletableFuture<>();
        CompletableFuture<Void> running = inFlight.putIfAbsent(flight, job);
        if (running != null) {
            return running;
        }
        // another write may have been stored between the first look and taking the slot: look again before paying for one
        if (isCurrent(reviews.findByCreatedByAndDate(owner, date), key, now)) {
            inFlight.remove(flight);
            job.complete(null);
            return job;
        }
        asked.keySet().removeIf(k -> !k.endsWith(date.toString()));
        asked.merge(askedOf(owner, date), new Asked(1, key, null), (a, b) -> new Asked(a.times() + 1, key, null));
        try {
            executor.execute(() -> {
                try {
                    LlmActorContext.runAs(owner, () -> {
                        NightReview r = writer.write(facts(owner, date, now, nights, last, day,
                            assembler.assemble(owner, date.minusDays(1)), evening));
                        Asked latest = asked.get(askedOf(owner, date));
                        if (latest != null && !latest.key().equals(key)) {
                            return; // the night changed meanwhile: newer words are coming
                        }
                        if (!r.aiWords() && kept(reviews.findByCreatedByAndDate(owner, date), nightPart).isPresent()) {
                            // the model gave nothing usable: what it wrote of this night before is worth more than
                            // the rule words, so it stays, and the model is asked again later
                            asked.computeIfPresent(askedOf(owner, date), (k, a) -> new Asked(a.times(), a.key(), now));
                            return;
                        }
                        store.save(owner, date, key, nightPart, objectMapper.writeValueAsString(r), r.aiWords(), now);
                    });
                } catch (RuntimeException e) {
                    log.warn("Night evaluation not stored: {}", e.getMessage());
                } finally {
                    inFlight.remove(flight);
                    job.complete(null);
                }
            });
        } catch (RuntimeException e) { // the pool refused the task
            inFlight.remove(flight);
            job.complete(null);
        }
        return job;
    }

    private boolean mayAsk(UUID owner, LocalDate date, Instant now) {
        Asked a = asked.get(askedOf(owner, date));
        return a == null || a.times() < WRITES_A_DAY && (a.failedAt() == null
            || Duration.between(a.failedAt(), now).compareTo(BoopBriefService.RULE_RETRY) >= 0);
    }

    /** The model's words of this very night and bedtime, under whatever evening they were written. */
    private static Optional<BoopNightReviewEntity> kept(Optional<BoopNightReviewEntity> stored, String nightPart) {
        return stored.filter(r -> r.isAiWords() && nightPart.equals(r.getNightPart()));
    }

    private static String askedOf(UUID owner, LocalDate date) {
        return owner + "|" + date;
    }

    /** The night's own words, or rule words young enough that the failed model call is not repeated yet. */
    private static boolean isCurrent(Optional<BoopNightReviewEntity> stored, String key, Instant now) {
        return stored.filter(r -> r.getNightKey().equals(key))
            .filter(r -> r.isAiWords() || Duration.between(r.getGeneratedAt(), now).compareTo(BoopBriefService.RULE_RETRY) < 0)
            .isPresent();
    }

    private NightFacts facts(UUID owner, LocalDate date, Instant now, List<Night> nights, Night last, BoopDay day,
                             BoopDay yesterday, NightEvening evening) {
        ZonedDateTime local = now.atZone(zone);
        return NightFacts.of(last, nights.stream().filter(n -> n.date().isBefore(date)).toList(),
            sleepTarget.targetMinutes(owner), bedtime(owner, date), day,
            yesterday, evening, local.toLocalDate().equals(date) ? local.toLocalTime() : null);
    }

    private LocalTime bedtime(UUID owner, LocalDate date) {
        return adjustments.bedtime(owner, date).orElseGet(() -> sleepAnchor.resolve(owner).bed());
    }

    /** The nights of the 30 days ending on {@code date}, oldest first; of two rows of one day the newer one. */
    private List<Night> nights(UUID owner, LocalDate date) {
        return sleepLogs.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(owner,
                date.minusDays(NIGHTS_DAYS - 1L), date).stream()
            .collect(Collectors.toMap(SleepLogEntity::getDate, Function.identity(), (newer, older) -> newer))
            .values().stream().sorted(Comparator.comparing(SleepLogEntity::getDate)).map(BoopNightService::night).toList();
    }

    private static Night lastNight(List<Night> nights, LocalDate date) {
        Night last = nights.isEmpty() ? null : nights.getLast();
        return last == null || !last.date().equals(date) ? null : last;
    }

    private static Night night(SleepLogEntity e) {
        BoopDay.Sleep s = BoopDayAssembler.sleep(e);
        return new Night(e.getDate(), s.bedtime(), s.wakeup(), s.totalMin(), e.getInBedMin(), s.deepMin(), s.remMin(),
            s.lightMin(), s.awakeMin(), s.sleepingHr(), e.getSourceApp() == null ? e.getSource() : e.getSourceApp(),
            s.hypnogram());
    }

    /**
     * What the evaluation was written about; the leading version makes every night be written again when it moves. The
     * evening is part of it: a meal or a workout that reaches the server after the night belongs into the words.
     */
    static String key(Night n, LocalTime bedtimeTarget, NightEvening evening) {
        return hash("v1|" + n + "|" + bedtimeTarget + "|" + (evening == null ? "" : evening.text()));
    }

    /**
     * The night's own figures and tonight's bedtime, without the evening: while it stands, the words are still true of
     * the night and name the right bedtime.
     */
    static String nightPart(Night n, LocalTime bedtimeTarget) {
        return hash("v1|" + n + "|" + bedtimeTarget);
    }

    private static String hash(String s) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(s.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            throw new AssertionError(e); // SHA-256 is mandatory on every JVM
        }
    }

    private static BoopDaytimeSleep daytime(DaytimeSleep s) {
        return new BoopDaytimeSleep(s.date().toString(), s.start().toString(), s.end().toString(), s.asleepMin());
    }

    private static BoopNightRow row(Night n) {
        BoopNightRow r = new BoopNightRow();
        r.setDate(n.date().toString());
        r.setBedtime(n.bedtime());
        r.setWakeup(n.wakeup());
        r.setTotalMin(n.totalMin());
        r.setInBedMin(n.inBedMin());
        r.setDeepMin(n.deepMin());
        r.setRemMin(n.remMin());
        r.setLightMin(n.lightMin());
        r.setAwakeMin(n.awakeMin());
        r.setSleepingHr(n.sleepingHr());
        r.setHypnogram(n.course().stream().map(s -> new BoopHypnogramSegment(s.stage(), s.minutes())).toList());
        return r;
    }

    /** {@code words}: the model's sentences; without them the rule's. */
    private static BoopNightBefore before(NightEvening e, String words) {
        if (e == null) {
            return null;
        }
        BoopNightBefore out = new BoopNightBefore();
        out.setSays(words == null ? e.says() : words);
        out.setNotSeen(e.notSeen());
        out.setItems(e.items().stream().map(i -> {
            BoopNightBeforeItem dto = new BoopNightBeforeItem();
            dto.setKind(i.kind());
            dto.setTime(i.time());
            dto.setTitle(i.title());
            dto.setText(i.text());
            dto.setNotable(i.notable());
            return dto;
        }).toList());
        return out;
    }

    private static BoopNightReview dto(NightReview r) {
        BoopNightReview out = new BoopNightReview();
        out.setHeadline(r.headline());
        out.setParagraphs(r.paragraphs());
        out.setTonight(r.tonight());
        out.setAiWords(r.aiWords());
        return out;
    }
}
