package io.mrkuhne.mezo.feature.capacity.service;

import io.mrkuhne.mezo.feature.boop.port.BoopDayAdjustmentPort;
import io.mrkuhne.mezo.feature.capacity.entity.AdjustmentState;
import io.mrkuhne.mezo.feature.capacity.entity.DayAdjustmentEntity;
import io.mrkuhne.mezo.feature.capacity.repository.DayAdjustmentRepository;
import io.mrkuhne.mezo.feature.capacity.service.AdjustmentPayload.LightenSession;
import io.mrkuhne.mezo.feature.capacity.service.AdjustmentPayload.MoveMealEnergy;
import io.mrkuhne.mezo.feature.capacity.service.AdjustmentPayload.MoveSessionDay;
import io.mrkuhne.mezo.feature.capacity.service.AdjustmentPayload.ShiftBedtime;
import io.mrkuhne.mezo.feature.capacity.service.AdjustmentPayload.ShiftSessionTime;
import io.mrkuhne.mezo.feature.capacity.service.AdjustmentPayload.ShortenSession;
import io.mrkuhne.mezo.feature.meal.port.MealDayAdjustmentPort;
import io.mrkuhne.mezo.feature.season.port.SeasonAdjustmentPort;
import io.mrkuhne.mezo.feature.train.port.TrainDayAdjustmentPort;
import io.mrkuhne.mezo.feature.wearable.config.WearableProperties;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Component;

/**
 * The readers' view of the day-adjustment ledger (Boop B7 K3, mezo-r36n9.17): one adapter for the consumer-owned
 * ports of train, meal, season and boop (ADR 0012 — the providing feature implements the consumer's port, so none of
 * them imports capacity).
 *
 * <p><b>Repository only, on purpose.</b> {@link DayAdjustmentService} depends on train's services (through
 * {@code CapacityTrainPort}); {@code WorkoutService} now depends on this adapter, so reaching for that service here
 * would close a circular bean graph. Every read is a plain query plus pure mapping.
 *
 * <p><b>Which rows count.</b> {@code active} rows, plus {@code done} moves (a move whose session was carried out on
 * its new day — the session still belongs to that day, or past weeks would count it missed). {@code undone},
 * {@code expired} and {@code waiting} rows are invisible to every reader; calendar to-dos never touch a reader.
 *
 * <p><b>A done move never hides another block's session (mezo-kpe9s).</b> Its template belongs to the block it was
 * decided in. Where a newer block took one of the move's days over when it started ({@link MoveDayOwners}) and has its
 * own session there, that day belongs to the plan; the other day keeps the move. A session already trained on its new
 * day still counts there ({@code newerBlockTrains}): only the planned session is the new block's.
 */
@Slf4j
@Component
public class LedgerReadAdapter
        implements TrainDayAdjustmentPort, MealDayAdjustmentPort, SeasonAdjustmentPort, BoopDayAdjustmentPort {

    /** A move stays inside one Mon–Sun week, so its two days are at most this far apart. */
    private static final int MOVE_REACH_DAYS = 6;
    private static final List<String> READ_STATES =
        List.of(AdjustmentState.ACTIVE.wire(), AdjustmentState.DONE.wire());

    private final DayAdjustmentRepository repository;
    private final BlockPlan blockPlan;
    private final WearableProperties wearable;
    private final ObjectProvider<Clock> clock;

    public LedgerReadAdapter(DayAdjustmentRepository repository, BlockPlan blockPlan,
                             WearableProperties wearable, ObjectProvider<Clock> clock) {
        this.repository = repository;
        this.blockPlan = blockPlan;
        this.wearable = wearable;
        this.clock = clock;
    }

    // ── train ─────────────────────────────────────────────────────────────────

    @Override
    public Optional<EffectiveSession> effectiveSession(UUID owner, LocalDate date) {
        return Optional.ofNullable(effectiveSessions(owner, date, date).get(date));
    }

    @Override
    public Map<LocalDate, EffectiveSession> effectiveSessions(UUID owner, LocalDate from, LocalDate to) {
        Map<LocalDate, Builder> days = new HashMap<>();
        for (Row row : rows(owner, from.minusDays(MOVE_REACH_DAYS), to.plusDays(MOVE_REACH_DAYS))) {
            switch (row.payload()) {
                case MoveSessionDay m -> {
                    boolean newerBlockTrains = planTakes(owner, row, m, MoveDayOwners.TO_DAY);
                    if (!newerBlockTrains || blockPlan.trainedOn(owner, m.templateSessionId(), m.toDate())) {
                        Builder target = days.computeIfAbsent(m.toDate(), d -> new Builder());
                        target.movedInTemplateId = m.templateSessionId();
                        target.movedInFrom = m.fromDate();
                        target.newerBlockTrains = newerBlockTrains;
                    }
                    if (!planTakes(owner, row, m, MoveDayOwners.FROM_DAY)) {
                        days.computeIfAbsent(m.fromDate(), d -> new Builder()).movedAwayTo = m.toDate();
                    }
                }
                case ShiftSessionTime s -> days.computeIfAbsent(s.date(), d -> new Builder()).time = s.time();
                case ShortenSession s -> days.computeIfAbsent(s.date(), d -> new Builder()).minutes = s.minutes();
                case LightenSession l -> days.computeIfAbsent(l.date(), d -> new Builder()).setsFactor = l.setsFactor();
                // SWAP_SESSION_KIND is deliberately unread: no reader shows a walk / mobility session instead of the gym,
                // and the proposal generator does not produce it.
                default -> { } // other kinds are not about the gym session's shape
            }
        }
        Map<LocalDate, EffectiveSession> out = new LinkedHashMap<>();
        days.forEach((date, b) -> {
            if (!date.isBefore(from) && !date.isAfter(to)) {
                out.put(date, new EffectiveSession(b.movedInTemplateId, b.movedInFrom, b.newerBlockTrains, b.movedAwayTo,
                    b.time, b.minutes, b.setsFactor));
            }
        });
        return out;
    }

    private static final class Builder {
        private UUID movedInTemplateId;
        private LocalDate movedInFrom;
        private boolean newerBlockTrains;
        private LocalDate movedAwayTo;
        private LocalTime time;
        private Integer minutes;
        private Double setsFactor;
    }

    // ── meal ──────────────────────────────────────────────────────────────────

    @Override
    public Map<String, Integer> slotSplit(UUID owner, LocalDate date) {
        Map<String, Integer> out = new LinkedHashMap<>();
        for (AdjustmentPayload p : payloads(owner, date, date)) {
            if (p instanceof MoveMealEnergy m) {
                m.slotKcal().forEach((slot, kcal) -> out.merge(slot, kcal, Integer::sum));
            }
        }
        out.values().removeIf(v -> v == 0);
        return out;
    }

    // ── season ────────────────────────────────────────────────────────────────

    @Override
    public List<Move> movedSessions(UUID owner, LocalDate from, LocalDate to) {
        List<Move> out = new ArrayList<>();
        for (Row row : rows(owner, from.minusDays(MOVE_REACH_DAYS), to)) {
            if (row.payload() instanceof MoveSessionDay m
                && (inside(m.fromDate(), from, to) || inside(m.toDate(), from, to))) {
                out.add(new Move(m.fromDate(), m.toDate(), planTakes(owner, row, m, MoveDayOwners.FROM_DAY)));
            }
        }
        return out;
    }

    // ── boop + meal (the day plan's bedtime gate) ─────────────────────────────

    @Override
    public Optional<LocalTime> bedtime(UUID owner, LocalDate night) {
        LocalTime bedtime = null;
        for (AdjustmentPayload p : payloads(owner, night, night)) {
            if (p instanceof ShiftBedtime b) {
                bedtime = b.bedtime(); // the latest accepted one wins
            }
        }
        return Optional.ofNullable(bedtime);
    }

    // ── shared ────────────────────────────────────────────────────────────────

    /** A newer block took that day of the move over and has its own session there ({@link MoveDayOwners}). */
    private boolean planTakes(UUID owner, Row row, MoveSessionDay m, MoveDayOwners day) {
        return day.planOwns(row.entity().getPayload(), m,
            LocalDate.now(clock.getIfAvailable(Clock::systemUTC).withZone(ZoneId.of(wearable.zone()))),
            (block, date) -> blockPlan.trainsOn(owner, block, date));
    }

    private List<AdjustmentPayload> payloads(UUID owner, LocalDate from, LocalDate to) {
        return rows(owner, from, to).stream().map(Row::payload).toList();
    }

    private record Row(DayAdjustmentEntity entity, AdjustmentPayload payload) {
    }

    /** The typed rows in effect filed in {@code from..to}, oldest first; a malformed row is skipped, never fatal. */
    private List<Row> rows(UUID owner, LocalDate from, LocalDate to) {
        List<Row> out = new ArrayList<>();
        for (DayAdjustmentEntity row : repository
                .findByCreatedByAndStateInAndDateBetweenAndDeletedFalseOrderByDateAscCreatedAtAsc(
                    owner, READ_STATES, from, to)) {
            try {
                out.add(new Row(row, AdjustmentPayload.parse(row.getKind(), row.getPayload())));
            } catch (SystemRuntimeErrorException e) {
                log.warn("Day adjustment {} ({}) is malformed and is ignored by the readers", row.getId(), row.getKind());
            }
        }
        return out;
    }

    private static boolean inside(LocalDate d, LocalDate from, LocalDate to) {
        return !d.isBefore(from) && !d.isAfter(to);
    }
}
