package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.api.dto.SportEventCreateRequest;
import io.mrkuhne.mezo.api.dto.SportEventResponse;
import io.mrkuhne.mezo.api.dto.SportScheduleSlotInput;
import io.mrkuhne.mezo.api.dto.SportScheduleSlotResponse;
import io.mrkuhne.mezo.api.dto.SportSessionCreateRequest;
import io.mrkuhne.mezo.api.dto.SportSessionResponse;
import io.mrkuhne.mezo.feature.train.entity.SportEventEntity;
import io.mrkuhne.mezo.feature.train.entity.SportScheduleSlotEntity;
import io.mrkuhne.mezo.feature.train.entity.SportSessionEntity;
import io.mrkuhne.mezo.feature.train.mapper.TrainMapper;
import io.mrkuhne.mezo.feature.train.repository.SportEventRepository;
import io.mrkuhne.mezo.feature.train.repository.SportScheduleSlotRepository;
import io.mrkuhne.mezo.feature.train.repository.SportSessionRepository;
import io.mrkuhne.mezo.techcore.persistence.OwnershipGuard;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * T3 sport slice service: SportLogSheet writes ({@code logSportSession} — date/time default to
 * "now" server-side, the sheet has no date picker — it also owns the session's kcal: the user's
 * override verbatim, else the personalised MET estimate) and the recurring weekly schedule
 * ({@code getSchedule} / {@code replaceSchedule} full-replace). Reads of the session log stay in
 * {@link TrainService#listSportSessions}. Ownership is stamped from the principal on every row;
 * per house rule only the write methods carry method-level {@code @Transactional}.
 */
@Service
@RequiredArgsConstructor
public class SportService {

    private static final DateTimeFormatter HH_MM = DateTimeFormatter.ofPattern("HH:mm");

    private final SportSessionRepository sportSessionRepository;
    private final SportScheduleSlotRepository slotRepository;
    private final SportEventRepository eventRepository;
    private final TrainMapper mapper;
    private final GoalRecomputePort goalRecomputePort;
    private final ApplicationEventPublisher eventPublisher;
    // The kcal estimate's body inputs come through train's own port — biometrics provides the
    // adapter, so the train slice never imports biometrics (ADR 0012, no new slice cycle).
    private final AthleteBodyPort athleteBodyPort;
    private final ActivityEnergyModel activityEnergyModel;

    @Transactional
    public SportSessionResponse logSportSession(UUID createdBy, SportSessionCreateRequest req) {
        SportSessionEntity s = new SportSessionEntity();
        UUID ref = req.getClientRef();
        if (ref != null) {
            // A repeat after a lost answer (mezo-r36n9.216): the stored row answers, deleted or edited, and stays as
            // it is — no second row, no second event. A concurrent repeat waits on the insert for the first one.
            Optional<SportSessionEntity> earlier = sportSessionRepository.findByClientRefIncludingDeleted(createdBy, ref);
            if (earlier.isPresent()) {
                return mapper.toResponse(earlier.get());
            }
            LocalDate day = req.getDate() != null ? req.getDate() : LocalDate.now();
            int created = sportSessionRepository.insertIfClientRefAbsent(createdBy, day, ref);
            s = sportSessionRepository.findByClientRefIncludingDeleted(createdBy, ref).orElseThrow();
            if (created == 0) {
                return mapper.toResponse(s);
            }
        }
        s.setCreatedBy(createdBy); // server-side ownership — never from the client
        // fourteen ids: volleyball|cross|trx|bike|swim|football|basketball|tennis|hike|running|yoga|walking|skiing|other
        s.setSport(req.getSport() != null ? req.getSport() : "volleyball");
        s.setDate(req.getDate() != null ? req.getDate() : LocalDate.now());
        s.setTime(req.getTime() != null ? req.getTime() : LocalTime.now().format(HH_MM));
        s.setDurationMin(req.getDuration());
        s.setSetsPlayed(req.getSetsPlayed());
        s.setRounds(req.getRounds());
        s.setRpe(req.getRpe());
        s.setShoulderStrain(req.getShoulderStrain());
        s.setNotes(req.getNotes());
        applyKcal(createdBy, s, req.getKcalOverride());

        // levelUp stays absent: the XP world left the server (mezo-r36n9.97.5).
        SportSessionResponse base = mapper.toResponse(sportSessionRepository.save(s));
        // mezo-iizd.7 (spec D-4): a ha–akkor triggerek AFTER_COMMIT reagálnak; a listener @Async
        // és nyeli a saját hibáit, tehát ez a válasz sem lassulni, sem bukni nem tud tőle.
        eventPublisher.publishEvent(new SportSessionLoggedEvent(createdBy, s.getDate()));
        return base;
    }

    /**
     * Corrects an owned session (Boop Sport Napló, mezo-r36n9.205): the sheet sends every editable field again. An
     * absent date / time / sport keeps the stored value; kcal follows the log rule (override verbatim, else the
     * estimate again). A {@link SportSessionChangedEvent}, not a logged one: a correction is not a new session.
     */
    @Transactional
    public SportSessionResponse updateSportSession(UUID createdBy, UUID id, SportSessionCreateRequest req) {
        SportSessionEntity s = sportSessionRepository.findByIdAndCreatedByAndDeletedFalse(id, createdBy)
            .orElseThrow(OwnershipGuard::notFound);
        LocalDate before = s.getDate();
        if (req.getSport() != null) {
            s.setSport(req.getSport());
        }
        if (req.getDate() != null) {
            s.setDate(req.getDate());
        }
        if (req.getTime() != null) {
            s.setTime(req.getTime());
        }
        s.setDurationMin(req.getDuration());
        s.setSetsPlayed(req.getSetsPlayed());
        s.setRounds(req.getRounds());
        s.setRpe(req.getRpe());
        s.setShoulderStrain(req.getShoulderStrain());
        s.setNotes(req.getNotes());
        s.setKcal(null);
        s.setKcalIsEstimate(null);
        applyKcal(createdBy, s, req.getKcalOverride());
        SportSessionResponse saved = mapper.toResponse(sportSessionRepository.save(s));
        changed(createdBy, before, s.getDate());
        return saved;
    }

    private void changed(UUID owner, LocalDate... days) {
        eventPublisher.publishEvent(new SportSessionChangedEvent(owner, new java.util.HashSet<>(List.of(days))));
    }

    /** Soft-deletes an owned session (Boop Sport Napló, mezo-r36n9.205); not owned or gone = 404. */
    @Transactional
    public void deleteSportSession(UUID createdBy, UUID id) {
        SportSessionEntity s = sportSessionRepository.findByIdAndCreatedByAndDeletedFalse(id, createdBy)
            .orElseThrow(OwnershipGuard::notFound);
        sportSessionRepository.delete(s); // @SQLDelete soft-deletes
        changed(createdBy, s.getDate());
    }

    /**
     * The session's burnt energy: the user's own number is ACTIVE (net) kcal — a watch's "active
     * calories" — stored verbatim ({@code kcalIsEstimate=false}); otherwise the net activity-energy
     * model's estimate ({@link ActivityEnergyModel}) marked as an estimate. Both stay NULL when the
     * athlete's body is unknown — a missing estimate is never stored as 0, so no surface can present
     * it as a measurement.
     */
    private void applyKcal(UUID createdBy, SportSessionEntity s, Integer kcalOverride) {
        if (kcalOverride != null) {
            // A user-typed number is ACTIVE (net) kcal — a watch's "active calories" — stored verbatim.
            s.setKcal(kcalOverride);
            s.setKcalIsEstimate(false);
            return;
        }
        estimate(createdBy, s);
    }

    /** The net model estimate (mezo-32m82); NULL (never 0) when the body or the duration is unknown. */
    private void estimate(UUID createdBy, SportSessionEntity s) {
        estimateKcal(createdBy, s.getSport(), s.getDate(), s.getDurationMin() == null ? 0 : s.getDurationMin(), s.getRpe())
            .ifPresent(kcal -> {
                s.setKcal(kcal);
                s.setKcalIsEstimate(true);
            });
    }

    /** What a log of this session would be estimated at; nothing is written (the chat card shows it, mezo-r36n9.417). */
    @Transactional(readOnly = true)
    public Optional<Integer> estimateKcal(UUID owner, String sport, LocalDate date, int minutes, java.math.BigDecimal rpe) {
        return athleteBodyPort.bodyAt(owner, date)
            .flatMap(body -> ActivityEnergyModel.restKcalPerHour(body.bmrKcal(), body.weightKg()))
            .flatMap(rest -> activityEnergyModel.netKcal(sport, rpe == null ? null : rpe.intValue(), minutes, rest));
    }

    /** The day's logged sessions, in clock order. */
    @Transactional(readOnly = true)
    public List<SportSessionResponse> onDay(UUID owner, LocalDate date) {
        return sportSessionRepository.findByCreatedByAndDeletedFalseAndDateOrderByTimeAsc(owner, date).stream()
            .map(mapper::toResponse).toList();
    }

    @Transactional(readOnly = true)
    public Optional<SportSessionResponse> find(UUID owner, UUID id) {
        return sportSessionRepository.findByIdAndCreatedByAndDeletedFalse(id, owner).map(mapper::toResponse);
    }

    /** Takes a deletion back: the session as it was, with no new-session event. One of someone else, or never deleted, is untouched. */
    @Transactional
    public void restoreSportSession(UUID owner, UUID id) {
        if (sportSessionRepository.restore(id, owner) > 0) {
            sportSessionRepository.findByIdAndCreatedByAndDeletedFalse(id, owner)
                .ifPresent(s -> changed(owner, s.getDate()));
        }
    }

    /** One-shot catch-up (mezo-32m82 migration): estimate every live row still missing kcal. */
    @Transactional
    public int reestimateMissing() {
        List<SportSessionEntity> rows =
            sportSessionRepository.findByDeletedFalseAndKcalIsNullAndDurationMinGreaterThan(0);
        rows.forEach(s -> estimate(s.getCreatedBy(), s));
        return (int) rows.stream().filter(s -> s.getKcal() != null).count();
    }

    public List<SportScheduleSlotResponse> getSchedule(UUID createdBy) {
        return slotRepository.findByCreatedByAndDeletedFalseOrderByDayOfWeekAscTimeAsc(createdBy)
            .stream().map(mapper::toSlotResponse).toList();
    }

    @Transactional
    public List<SportScheduleSlotResponse> replaceSchedule(UUID createdBy, List<SportScheduleSlotInput> inputs) {
        // Full-list replace (replaceDayExercises pattern): soft-delete the current week
        // (@SQLDelete flips is_deleted), then insert the new slots.
        slotRepository.deleteAll(
            slotRepository.findByCreatedByAndDeletedFalseOrderByDayOfWeekAscTimeAsc(createdBy));
        List<SportScheduleSlotEntity> fresh = new ArrayList<>(inputs.size());
        for (SportScheduleSlotInput in : inputs) {
            SportScheduleSlotEntity s = new SportScheduleSlotEntity();
            s.setCreatedBy(createdBy);
            s.setDayOfWeek(in.getDayOfWeek());
            s.setTime(in.getTime());
            s.setDurationMin(in.getDurationMin());
            s.setKind(in.getKind());
            if (in.getSport() != null) s.setSport(in.getSport()); // any of the twelve kinds; entity defaults volleyball
            s.setLocation(in.getLocation());
            s.setIntensityLabel(in.getIntensityLabel());
            fresh.add(slotRepository.save(s));
        }
        fresh.sort(Comparator.comparing(SportScheduleSlotEntity::getDayOfWeek)
            .thenComparing(SportScheduleSlotEntity::getTime));
        // The weekly EAT is schedule-derived → a schedule edit must recompute the prescription
        // (G5 trigger, mezo-3g5w). Graceful when no goal is active.
        goalRecomputePort.recomputeActiveGoal(createdBy);
        return fresh.stream().map(mapper::toSlotResponse).toList();
    }

    /** One-off events, date then time ascending; both bounds present → range, else the full list. */
    public List<SportEventResponse> listEvents(UUID createdBy, LocalDate from, LocalDate to) {
        List<SportEventEntity> events = (from != null && to != null)
            ? eventRepository.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateAscTimeAsc(createdBy, from, to)
            : eventRepository.findByCreatedByAndDeletedFalseOrderByDateAscTimeAsc(createdBy);
        return events.stream().map(mapper::toEventResponse).toList();
    }

    @Transactional
    public SportEventResponse createEvent(UUID createdBy, SportEventCreateRequest req) {
        SportEventEntity e = new SportEventEntity();
        e.setCreatedBy(createdBy); // server-side ownership — never from the client
        e.setDate(req.getDate());
        e.setTime(req.getTime());
        e.setDurationMin(req.getDurationMin());
        if (req.getKind() != null) e.setKind(req.getKind()); // training|match; entity defaults training
        if (req.getSport() != null) e.setSport(req.getSport()); // any of the twelve kinds; entity defaults volleyball
        e.setLocation(req.getLocation());
        e.setIntensityLabel(req.getIntensityLabel());
        return mapper.toEventResponse(eventRepository.save(e));
    }

    @Transactional
    public void deleteEvent(UUID createdBy, UUID id) {
        eventRepository.delete(eventRepository.findByIdAndCreatedByAndDeletedFalse(id, createdBy)
            .orElseThrow(OwnershipGuard::notFound)); // @SQLDelete soft-deletes
    }
}
