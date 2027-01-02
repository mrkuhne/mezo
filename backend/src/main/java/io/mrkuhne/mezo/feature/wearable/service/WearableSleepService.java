package io.mrkuhne.mezo.feature.wearable.service;

import io.mrkuhne.mezo.api.dto.DaytimeSleepIn;
import io.mrkuhne.mezo.api.dto.IngestResult;
import io.mrkuhne.mezo.api.dto.SleepNightIn;
import io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepHypnogram;
import io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepLogEntity;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.DaytimeSleepService;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.DaytimeSleepService.DaytimeSleep;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepLogSavedEvent;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepNightCorrectedEvent;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepNightMerge;
import io.mrkuhne.mezo.feature.wearable.config.WearableProperties;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Duration;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.format.DateTimeParseException;
import java.time.temporal.ChronoUnit;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Apple Health sleep nights → {@code sleep_log} (Boop S2, mezo-r36n9.2; one night per date, B1). Idempotent by
 * the client's {@code externalId} and by date: a re-sent night updates its row. A 60-night backfill must not flood the
 * companion, so at most ONE {@link SleepLogSavedEvent} is published per call — for the newest night,
 * only when this call inserted it and it is from today or yesterday. When today's night was already there and its length
 * changed by {@link #CORRECTION_MIN} minutes or more, a {@link SleepNightCorrectedEvent} says so (mezo-r36n9.595).
 */
@Service
@RequiredArgsConstructor
public class WearableSleepService {

    private static final long MAX_WINDOW_DAYS = 100;
    /** From this many minutes on, what was said about the night is no longer true. */
    private static final int CORRECTION_MIN = 15;
    /** The night's two clock times and its length are rounded each on its own. */
    private static final int ROUNDING_MIN = 10;

    private final SleepLogRepository repository;
    private final DaytimeSleepService daytimeSleeps;
    private final WearableProperties properties;
    private final ApplicationEventPublisher eventPublisher;

    @Transactional
    public IngestResult ingest(UUID createdBy, List<SleepNightIn> nights, LocalDate today) {
        return ingest(createdBy, nights, today, null, null);
    }

    /**
     * One live night per date: a Health night merges into the date's live row (a manual/screenshot row
     * keeps its subjective fields and takes the sensor ones), else into the row that already owns its
     * external id, else it is inserted. {@code windowFrom/windowTo} (both set) makes the payload
     * authoritative for that date range: Health nights missing from it are deleted, or demoted to a
     * manual row when they carry subjective values. A "night" with the hours of a daytime sleep comes from an app
     * older than {@link #replaceDaytime}: it is kept as what it is (mezo-r36n9.618).
     */
    @Transactional
    public IngestResult ingest(UUID createdBy, List<SleepNightIn> sent, LocalDate today,
                               LocalDate windowFrom, LocalDate windowTo) {
        WearableBatches.requireAtMost(sent.size(), properties.maxSleepNights());
        requireValidWindow(windowFrom, windowTo, sent.stream().map(SleepNightIn::getDate).toList());
        List<SleepNightIn> nights = sent.stream().filter(n -> daytime(n.getBedtime(), n.getWakeup()).isEmpty()).toList();
        sent.stream().filter(n -> !nights.contains(n)).forEach(n -> keepAsDaytime(createdBy, n));
        Set<String> insertedIds = new HashSet<>();
        BigDecimal before = lengthOf(createdBy, today);
        int inserted = 0;
        int updated = 0;
        for (SleepNightIn n : nights) {
            switch (merge(createdBy, n)) {
                case UPDATED -> updated++;
                case INSERTED -> {
                    inserted++;
                    insertedIds.add(n.getExternalId());
                }
                case SKIPPED -> { }
            }
        }
        if (windowFrom != null && windowTo != null) {
            deleteMissingInWindow(createdBy, nights, windowFrom, windowTo);
        }
        nights.stream().max(Comparator.comparing(SleepNightIn::getDate))
            .filter(newest -> insertedIds.contains(newest.getExternalId()))
            .filter(newest -> !newest.getDate().isBefore(today.minusDays(1)))
            .ifPresent(newest -> eventPublisher.publishEvent(new SleepLogSavedEvent(createdBy, newest.getDate(), false)));
        if (before != null && nights.stream().anyMatch(n -> n.getDate().equals(today))
                && differs(before, lengthOf(createdBy, today))) {
            eventPublisher.publishEvent(new SleepNightCorrectedEvent(createdBy, today));
        }
        return new IngestResult(inserted, updated);
    }

    /**
     * The daytime sleeps of the days from {@code from} to {@code to}, all of them. The phone that sends these has put
     * its nights together by the same rule, so a Health night of these days with daytime hours is an older mistake.
     */
    @Transactional
    public void replaceDaytime(UUID createdBy, LocalDate from, LocalDate to, List<DaytimeSleepIn> sleeps) {
        requireValidWindow(from, to, sleeps.stream().map(DaytimeSleepIn::getDate).toList());
        List<DaytimeSleep> sent = sleeps.stream().map(s -> new DaytimeSleep(s.getDate(), LocalTime.parse(s.getStart()),
            LocalTime.parse(s.getEnd()), s.getAsleepMin(), s.getSourceApp())).toList();
        if (sent.stream().anyMatch(s -> !s.start().isBefore(s.end()))
                || sent.stream().map(s -> s.date().atTime(s.start())).distinct().count() < sent.size()) {
            throw invalidWindow();
        }
        retireDaytimeNights(createdBy, from, to);
        daytimeSleeps.replace(createdBy, from, to, sent);
    }

    /** The two clock times, when they are those of a daytime sleep. */
    private static Optional<LocalTime[]> daytime(String bedtime, String wakeup) {
        try {
            LocalTime bed = LocalTime.parse(bedtime);
            LocalTime wake = LocalTime.parse(wakeup);
            return DaytimeSleepService.isDaytime(bed, wake) ? Optional.of(new LocalTime[] {bed, wake}) : Optional.empty();
        } catch (DateTimeParseException | NullPointerException e) {
            return Optional.empty(); // without two clock times there is nothing to tell it by: a night as before
        }
    }

    private void keepAsDaytime(UUID createdBy, SleepNightIn n) {
        LocalTime[] hours = daytime(n.getBedtime(), n.getWakeup()).orElseThrow();
        retireDaytimeNights(createdBy, n.getDate(), n.getDate());
        int minutes = n.getDurationH().multiply(BigDecimal.valueOf(60)).setScale(0, RoundingMode.HALF_UP).intValue();
        daytimeSleeps.add(createdBy, new DaytimeSleep(n.getDate(), hours[0], hours[1], Math.max(1, minutes), n.getSourceApp()));
    }

    private void retireDaytimeNights(UUID createdBy, LocalDate from, LocalDate to) {
        healthNights(createdBy, from, to).stream().filter(row -> daytime(row.getBedtime(), row.getWakeup()).isPresent())
            .forEach(this::retire);
        repository.flush();
    }

    private BigDecimal lengthOf(UUID createdBy, LocalDate date) {
        return repository.findByCreatedByAndDateAndDeletedFalse(createdBy, date)
            .map(SleepLogEntity::getDurationH).orElse(null);
    }

    private static boolean differs(BigDecimal before, BigDecimal after) {
        return after != null && after.subtract(before).abs().multiply(BigDecimal.valueOf(60))
            .compareTo(BigDecimal.valueOf(CORRECTION_MIN)) >= 0;
    }

    /**
     * Nobody sleeps longer than the time between lying down and getting up: such a night was added up from two versions
     * of itself. It is cut to the time in bed without the waking minutes, and its stages, as wrong as their sum, are
     * dropped; the phone's next sync brings the right ones. The night of a clock change is measured on the real clock.
     */
    private SleepNightMerge.HealthNight possible(SleepNightMerge.HealthNight n, LocalDate wakeDay) {
        LocalTime bed;
        LocalTime wake;
        try {
            bed = LocalTime.parse(n.bedtime());
            wake = LocalTime.parse(n.wakeup());
        } catch (DateTimeParseException e) {
            return n; // „24:00" passes the contract but is no clock time: nothing to measure by
        }
        ZoneId zone = ZoneId.of(properties.zone());
        int inBed = (int) Duration.between((bed.isBefore(wake) ? wakeDay : wakeDay.minusDays(1)).atTime(bed).atZone(zone),
            wakeDay.atTime(wake).atZone(zone)).toMinutes();
        if (n.durationH().multiply(BigDecimal.valueOf(60)).intValue() <= inBed + ROUNDING_MIN) {
            return n;
        }
        int awake = n.awakeMin() == null || n.awakeMin() >= inBed ? 0 : n.awakeMin();
        return new SleepNightMerge.HealthNight(n.externalId(), n.bedtime(), n.wakeup(),
            BigDecimal.valueOf(inBed - awake).divide(BigDecimal.valueOf(60), 2, RoundingMode.HALF_UP),
            n.inBedMin(), n.awakeMin(), null, null, null, null, n.sourceApp(), n.sleepingHr());
    }

    private enum Outcome { INSERTED, UPDATED, SKIPPED }

    /** A night the user (or a window deletion) removed stays removed: SKIPPED. */
    private Outcome merge(UUID createdBy, SleepNightIn n) {
        SleepNightMerge.HealthNight night = possible(new SleepNightMerge.HealthNight(n.getExternalId(), n.getBedtime(),
            n.getWakeup(), n.getDurationH(), positiveOrNull(n.getInBedMin()), n.getAwakeMin(), n.getLightMin(),
            n.getRemMin(), n.getDeepMin(), hypnogram(n), n.getSourceApp(), n.getSleepingHr()), n.getDate());
        Optional<SleepLogEntity> dateRow = repository.findByCreatedByAndDateAndDeletedFalse(createdBy, n.getDate());
        Optional<SleepLogEntity> idRow = repository.findByCreatedByAndExternalIdAndDeletedFalse(
            createdBy, n.getExternalId());
        SleepLogEntity target = dateRow.orElse(null);
        if (idRow.isPresent() && (target == null || !idRow.get().getId().equals(target.getId()))) {
            if (target == null) {
                target = idRow.get(); // the night moved to another date: same row, new date
                target.setDate(n.getDate());
            } else {
                // The id's old row is superseded by the date's row: free the id, retire the old row.
                SleepLogEntity old = idRow.get();
                old.setExternalId(null);
                repository.saveAndFlush(old);
                repository.delete(old);
                repository.flush();
            }
        }
        boolean existed = target != null;
        if (target == null) {
            if (repository.existsDeletedExternalId(createdBy, n.getExternalId())) {
                return Outcome.SKIPPED; // deleted night, nothing live on its date: stays deleted
            }
            // Race-safe insert (a concurrent sync may have just created the date's row).
            existed = repository.insertLiveShellIfAbsent(createdBy, n.getDate()) == 0;
            target = repository.findByCreatedByAndDateAndDeletedFalse(createdBy, n.getDate()).orElseThrow();
        }
        // A different live row owns the date, so a stale soft-deleted holder of the id is cleared
        // first (it would trip uq_sleep_log_owner_external).
        repository.clearDeletedExternalId(createdBy, n.getExternalId());
        SleepNightMerge.applyHealth(target, night);
        repository.saveAndFlush(target);
        return existed ? Outcome.UPDATED : Outcome.INSERTED;
    }

    private void deleteMissingInWindow(UUID createdBy, List<SleepNightIn> nights, LocalDate from, LocalDate to) {
        Set<String> sent = nights.stream().map(SleepNightIn::getExternalId).collect(Collectors.toSet());
        healthNights(createdBy, from, to).stream()
            .filter(row -> row.getExternalId() == null || !sent.contains(row.getExternalId())).forEach(this::retire);
        repository.flush();
    }

    private List<SleepLogEntity> healthNights(UUID createdBy, LocalDate from, LocalDate to) {
        return repository.findByCreatedByAndDeletedFalseAndSourceAndDateBetween(
            createdBy, SleepNightMerge.APPLE_HEALTH, from, to);
    }

    /** What he said about the night himself stays, as a row of his own. */
    private void retire(SleepLogEntity row) {
        if (SleepNightMerge.hasSubjective(row)) {
            SleepNightMerge.demoteToManual(row);
            repository.saveAndFlush(row);
        } else {
            // Free the id so a later re-send of this night is a fresh insert, not a "stays deleted" skip.
            row.setExternalId(null);
            repository.saveAndFlush(row);
            repository.delete(row);
        }
    }

    private static void requireValidWindow(LocalDate from, LocalDate to, List<LocalDate> days) {
        if (from == null && to == null) {
            return;
        }
        if (from == null || to == null || from.isAfter(to) || ChronoUnit.DAYS.between(from, to) > MAX_WINDOW_DAYS
            || days.stream().anyMatch(d -> d.isBefore(from) || d.isAfter(to))) {
            throw invalidWindow();
        }
    }

    private static SystemRuntimeErrorException invalidWindow() {
        return new SystemRuntimeErrorException(
            SystemMessage.error("WEARABLE_SLEEP_WINDOW_INVALID").build(), HttpStatus.BAD_REQUEST);
    }

    /** sleep_log.in_bed_min is {@code >= 1}; Health can report 0 for a night without an in-bed sample. */
    private static Integer positiveOrNull(Integer v) {
        return v == null || v < 1 ? null : v;
    }

    private static SleepHypnogram hypnogram(SleepNightIn n) {
        return n.getHypnogram() == null ? null
            : new SleepHypnogram(n.getHypnogram().getBucketMin(), n.getHypnogram().getStages());
    }
}
