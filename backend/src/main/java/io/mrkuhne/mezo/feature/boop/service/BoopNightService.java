package io.mrkuhne.mezo.feature.boop.service;

import io.mrkuhne.mezo.api.dto.BoopHypnogramSegment;
import io.mrkuhne.mezo.api.dto.BoopNight;
import io.mrkuhne.mezo.api.dto.BoopNightReview;
import io.mrkuhne.mezo.api.dto.BoopNightRow;
import io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepLogEntity;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository;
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
 * ({@code night_key}); a corrected night or a moved bedtime target gets a new one. A past day is never written again.
 */
@Slf4j
@Service
public class BoopNightService {

    static final int NIGHTS_DAYS = 30;
    static final String READY = "ready";
    static final String WRITING = "writing";
    static final String NONE = "none";

    private final SleepLogRepository sleepLogs;
    private final SleepAnchorPort sleepAnchor;
    private final SleepTargetPort sleepTarget;
    private final BoopDayAdjustmentPort adjustments;
    private final BoopDayAssembler assembler;
    private final NightReviewWriter writer;
    private final BoopNightReviewRepository reviews;
    private final NightReviewStore store;
    private final ObjectMapper objectMapper;
    private final AsyncTaskExecutor executor;
    private final ZoneId zone;
    /** The evaluations being written now: two opens of the page ask the model once. */
    private final Map<String, CompletableFuture<Void>> inFlight = new ConcurrentHashMap<>();

    public BoopNightService(SleepLogRepository sleepLogs, SleepAnchorPort sleepAnchor, SleepTargetPort sleepTarget,
                            BoopDayAdjustmentPort adjustments, BoopDayAssembler assembler, NightReviewWriter writer,
                            BoopNightReviewRepository reviews, NightReviewStore store, ObjectMapper objectMapper,
                            @Qualifier("applicationTaskExecutor") AsyncTaskExecutor executor,
                            WearableProperties wearableProperties) {
        this.sleepLogs = sleepLogs;
        this.sleepAnchor = sleepAnchor;
        this.sleepTarget = sleepTarget;
        this.adjustments = adjustments;
        this.assembler = assembler;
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
        Night last = lastNight(nights, date);
        Optional<BoopNightReviewEntity> stored = last == null ? Optional.empty()
            : reviews.findByCreatedByAndDate(owner, date);
        if (last == null || (date.isBefore(today) && stored.isEmpty())) {
            out.setReviewState(NONE);
            return out;
        }
        if (date.isBefore(today) || isCurrent(stored, key(last, bedtime(owner, date)), now)) {
            out.setReviewState(READY);
            out.setReview(dto(objectMapper.readValue(stored.orElseThrow().getPayload(), NightReview.class)));
            return out;
        }
        out.setReviewState(writer.available() ? WRITING : READY);
        out.setReview(dto(facts(owner, date, nights, last).ruleReview()));
        prepare(owner, date, now);
        return out;
    }

    /**
     * Writes the night's evaluation in the background if it has none yet, so the page finds it ready; completes when
     * it is stored (or when there was nothing to do), never exceptionally.
     */
    public CompletableFuture<Void> prepare(UUID owner, LocalDate date, Instant now) {
        List<Night> nights = nights(owner, date);
        Night last = lastNight(nights, date);
        if (last == null || !writer.available()) {
            return CompletableFuture.completedFuture(null);
        }
        String key = key(last, bedtime(owner, date));
        if (isCurrent(reviews.findByCreatedByAndDate(owner, date), key, now)) {
            return CompletableFuture.completedFuture(null);
        }
        String flight = owner + "|" + date + "|" + key;
        CompletableFuture<Void> job = new CompletableFuture<>();
        CompletableFuture<Void> running = inFlight.putIfAbsent(flight, job);
        if (running != null) {
            return running;
        }
        try {
            executor.execute(() -> {
                try {
                    LlmActorContext.runAs(owner, () -> {
                        NightReview r = writer.write(facts(owner, date, nights, last));
                        store.save(owner, date, key, objectMapper.writeValueAsString(r), r.aiWords(), now);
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

    /** The night's own words, or rule words young enough that the failed model call is not repeated yet. */
    private static boolean isCurrent(Optional<BoopNightReviewEntity> stored, String key, Instant now) {
        return stored.filter(r -> r.getNightKey().equals(key))
            .filter(r -> r.isAiWords() || Duration.between(r.getGeneratedAt(), now).compareTo(BoopBriefService.RULE_RETRY) < 0)
            .isPresent();
    }

    private NightFacts facts(UUID owner, LocalDate date, List<Night> nights, Night last) {
        return NightFacts.of(last, nights.stream().filter(n -> n.date().isBefore(date)).toList(),
            sleepTarget.targetMinutes(owner), bedtime(owner, date), assembler.assemble(owner, date),
            assembler.assemble(owner, date.minusDays(1)));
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

    /** What the evaluation was written about; the leading version makes every night be written again when it moves. */
    static String key(Night n, LocalTime bedtimeTarget) {
        String s = "v1|" + n + "|" + bedtimeTarget;
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(s.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            throw new AssertionError(e); // SHA-256 is mandatory on every JVM
        }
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

    private static BoopNightReview dto(NightReview r) {
        BoopNightReview out = new BoopNightReview();
        out.setHeadline(r.headline());
        out.setParagraphs(r.paragraphs());
        out.setTonight(r.tonight());
        out.setAiWords(r.aiWords());
        return out;
    }
}
