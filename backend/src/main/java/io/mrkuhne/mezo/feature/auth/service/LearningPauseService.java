package io.mrkuhne.mezo.feature.auth.service;

import io.mrkuhne.mezo.feature.auth.entity.LearningPauseEntity;
import io.mrkuhne.mezo.feature.auth.repository.LearningPauseRepository;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * "Most ne tanulj" (mezo-rrjxe, spec 2026-10-07): the one place that answers whether learning is
 * paused for a user at an instant or on a local day. Deliberately NOT switch-gated: a missing
 * gate must never read as "learn". Lives in {@code feature/auth} because every learner slice
 * (people, companion, character, proactive) may import auth, and nothing else is below people.
 *
 * <p>An interval applies on {@code [startedAt, coalesce(endedAt, plannedEndAt, +inf))}. Expiry is
 * computed here from {@code plannedEndAt}; a later sweep only stamps {@code endedAt}, so a late
 * sweep can never extend a pause.
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class LearningPauseService {

    public static final ZoneId ZONE = ZoneId.of("Europe/Budapest");
    /** "Until morning" ends at this local time the next calendar day (the notification quiet-hours end). */
    public static final LocalTime MORNING = LocalTime.of(7, 0);

    private final LearningPauseRepository pauses;

    public record Status(boolean paused, Instant startedAt, Instant plannedEndAt, String duration) {
        public static Status off() {
            return new Status(false, null, null, null);
        }
    }

    @Transactional(readOnly = true)
    public Status current(UUID userId) {
        return applying(userId, Instant.now()).map(LearningPauseService::status).orElseGet(Status::off);
    }

    /** Starts a pause. Already paused: the running pause is returned unchanged. */
    // Deliberately NOT @Transactional: a concurrent start trips the one-open-pause unique index, and a rollback-only
    // transaction could not return the winner's pause (every repository call is its own short transaction).
    public Status start(UUID userId, String duration) {
        Instant now = Instant.now();
        Optional<LearningPauseEntity> open = pauses.findOpen(userId);
        if (open.isPresent()) {
            LearningPauseEntity p = open.get();
            if (applies(p, now)) {
                return status(p);
            }
            close(p, p.getPlannedEndAt(), LearningPauseEntity.END_EXPIRED); // stale timed row no sweep has reached
        }
        LearningPauseEntity p = new LearningPauseEntity();
        p.setCreatedBy(userId);
        p.setStartedAt(now);
        p.setDurationChoice(duration);
        p.setPlannedEndAt(plannedEnd(duration, now, ZONE, MORNING));
        log.info("Learning paused for user {} ({})", userId, duration);
        try {
            return status(pauses.saveAndFlush(p));
        } catch (org.springframework.dao.DataIntegrityViolationException raced) {
            return current(userId); // another request started a pause first: it is the running one
        }
    }

    /** Ends the running pause, if any. Idempotent. */
    @Transactional
    public Status end(UUID userId) {
        Instant now = Instant.now();
        pauses.findOpen(userId).ifPresent(p -> {
            boolean expired = p.getPlannedEndAt() != null && !now.isBefore(p.getPlannedEndAt());
            close(p, expired ? p.getPlannedEndAt() : now,
                    expired ? LearningPauseEntity.END_EXPIRED : LearningPauseEntity.END_USER);
            log.info("Learning resumed for user {}", userId);
        });
        return Status.off();
    }

    /** The record rule: was learning paused for this user at {@code at}? */
    @Transactional(readOnly = true)
    public boolean isPausedAt(UUID userId, Instant at) {
        return userId != null && at != null && !pauses.overlapping(userId, at, at.plusNanos(1_000)).isEmpty();
    }

    /**
     * The record rule for a source row an online listener reads back: paused material if the row was
     * created inside a pause OR is being (re)written inside one right now (an edit made while paused
     * must not be learned from either). {@code createdAt} may be null (then only "now" counts).
     */
    @Transactional(readOnly = true)
    public boolean isPausedRecord(UUID userId, Instant createdAt) {
        return isPausedAt(userId, Instant.now()) || (createdAt != null && isPausedAt(userId, createdAt));
    }

    /**
     * Batch record rule for a note-like row: paused if it was created inside a pause; when the creation
     * instant is unknown, the over-inclusive day rule on {@code day} applies. Unlike
     * {@link #isPausedRecord} this does NOT look at "now" - a nightly pass running during a pause may still
     * read material from before it.
     */
    @Transactional(readOnly = true)
    public boolean isPausedNote(UUID userId, Instant createdAt, LocalDate day) {
        if (createdAt != null) {
            return isPausedAt(userId, createdAt);
        }
        return day != null && isPausedDay(userId, day);
    }

    /** {@link #isPausedNote(UUID, Instant, LocalDate)} plus the edit mark: a row whose prose was written during a
     *  pause (after it was created) is paused material for ever ({@code learning_pause_taint}). */
    @Transactional(readOnly = true)
    public boolean isPausedNote(UUID userId, String kind, UUID id, Instant createdAt, LocalDate day) {
        return isPausedNote(userId, createdAt, day) || (id != null && pauses.isTainted(kind, id));
    }

    /** True when the row's text was written during a pause after it was created. */
    @Transactional(readOnly = true)
    public boolean isTainted(String kind, UUID id) {
        return id != null && pauses.isTainted(kind, id);
    }

    /** The tainted ids among {@code ids} (one query), for batch readers. */
    @Transactional(readOnly = true)
    public java.util.Set<UUID> taintedAmong(String kind, java.util.Collection<UUID> ids) {
        return ids.isEmpty() ? java.util.Set.of() : pauses.taintedAmong(kind, ids);
    }

    /**
     * The record rule for many rows at once: loads the intervals overlapping {@code [from, to)} ONCE and
     * answers per instant without a query. Instants outside the window are answered from the loaded
     * intervals too, so pass a window that covers every row you will test.
     */
    @Transactional(readOnly = true)
    public java.util.function.Predicate<Instant> pausedPredicate(UUID userId, Instant from, Instant to) {
        List<LearningPauseEntity> intervals = pauses.overlapping(userId, from, to);
        return at -> at != null && intervals.stream().anyMatch(p -> !at.isBefore(p.getStartedAt())
                && (p.effectiveEnd() == null || at.isBefore(p.effectiveEnd())));
    }

    /** The day rule: does any pause touch this local day? */
    @Transactional(readOnly = true)
    public boolean isPausedDay(UUID userId, LocalDate day) {
        return !pausedDays(userId, day, day).isEmpty();
    }

    /** True only when EVERY local day in {@code [from, toInclusive]} is touched by a pause - the weekly products
     *  are skipped then (and only then); a partly paused week keeps its other days. */
    @Transactional(readOnly = true)
    public boolean allDaysPaused(UUID userId, LocalDate from, LocalDate toInclusive) {
        long total = java.time.temporal.ChronoUnit.DAYS.between(from, toInclusive) + 1;
        return pausedDays(userId, from, toInclusive).size() >= total;
    }

    /** Every local day in {@code [from, toInclusive]} touched by a pause. */
    @Transactional(readOnly = true)
    public Set<LocalDate> pausedDays(UUID userId, LocalDate from, LocalDate toInclusive) {
        Instant winFrom = from.atStartOfDay(ZONE).toInstant();
        Instant winTo = toInclusive.plusDays(1).atStartOfDay(ZONE).toInstant();
        Set<LocalDate> days = new LinkedHashSet<>();
        for (LearningPauseEntity p : pauses.overlapping(userId, winFrom, winTo)) {
            Instant start = p.getStartedAt().isBefore(winFrom) ? winFrom : p.getStartedAt();
            Instant end = p.effectiveEnd() == null || p.effectiveEnd().isAfter(winTo) ? winTo : p.effectiveEnd();
            LocalDate d = start.atZone(ZONE).toLocalDate();
            // the end instant is exclusive: an interval ending exactly at midnight does not touch the next day
            LocalDate last = end.minusNanos(1_000).atZone(ZONE).toLocalDate();
            for (; !d.isAfter(last) && !d.isAfter(toInclusive); d = d.plusDays(1)) {
                days.add(d);
            }
        }
        return days;
    }

    /** {@code TODAY} to the next local midnight; {@code UNTIL_MORNING} to tomorrow at {@code morning};
     *  {@code UNTIL_RESUMED} to null. */
    public static Instant plannedEnd(String duration, Instant now, ZoneId zone, LocalTime morning) {
        ZonedDateTime local = now.atZone(zone);
        return switch (duration) {
            case LearningPauseEntity.TODAY -> local.toLocalDate().plusDays(1).atStartOfDay(zone).toInstant();
            case LearningPauseEntity.UNTIL_MORNING -> {
                // "until the morning" asked between 00:00 and the morning time ends THIS morning, not tomorrow's
                LocalDate day = local.toLocalTime().isBefore(morning) ? local.toLocalDate() : local.toLocalDate().plusDays(1);
                yield day.atTime(morning).atZone(zone).toInstant();
            }
            case LearningPauseEntity.UNTIL_RESUMED -> null;
            default -> throw new SystemRuntimeErrorException(
                    SystemMessage.field("VALIDATION_INVALID_VALUE", "duration").build(), HttpStatus.BAD_REQUEST);
        };
    }

    public void close(LearningPauseEntity p, Instant endedAt, String reason) {
        p.setEndedAt(endedAt);
        p.setEndReason(reason);
        pauses.saveAndFlush(p);
    }

    /** Stamps the one-time "still paused" reminder so the sweep never repeats it. */
    public void markReminded(LearningPauseEntity p, Instant at) {
        p.setRemindedAt(at);
        pauses.saveAndFlush(p);
    }

    private Optional<LearningPauseEntity> applying(UUID userId, Instant now) {
        return pauses.findOpen(userId).filter(p -> applies(p, now));
    }

    private static boolean applies(LearningPauseEntity p, Instant now) {
        return p.getPlannedEndAt() == null || now.isBefore(p.getPlannedEndAt());
    }

    private static Status status(LearningPauseEntity p) {
        return new Status(true, p.getStartedAt(), p.getPlannedEndAt(), p.getDurationChoice());
    }
}
