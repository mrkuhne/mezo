package io.mrkuhne.mezo.feature.credit.service.reward;

import io.mrkuhne.mezo.feature.biometrics.checkin.entity.CheckInEntity;
import io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInRepository;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.DayFacts;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.Part;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.Session;
import io.mrkuhne.mezo.feature.habit.entity.HabitChainEntity;
import io.mrkuhne.mezo.feature.habit.entity.HabitChainPauseEntity;
import io.mrkuhne.mezo.feature.habit.entity.HabitDayEntity;
import io.mrkuhne.mezo.feature.habit.entity.HabitDefEntity;
import io.mrkuhne.mezo.feature.habit.repository.HabitChainPauseRepository;
import io.mrkuhne.mezo.feature.habit.repository.HabitChainRepository;
import io.mrkuhne.mezo.feature.habit.repository.HabitDayRepository;
import io.mrkuhne.mezo.feature.habit.repository.HabitDefRepository;
import io.mrkuhne.mezo.feature.season.port.SeasonTrainPort;
import io.mrkuhne.mezo.feature.season.port.SeasonTrainPort.SessionKind;
import io.mrkuhne.mezo.feature.season.service.AdherenceService;
import io.mrkuhne.mezo.feature.season.service.AdherenceService.AdherenceDay;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * mezo-r36n9.480 — gathers each day's facts for {@link DayRewardRules}, a range at a time (one read per source): the
 * habit chains, the four check-in slots, and the season's day judgement (food, planned sessions, kímélő). Read-only;
 * it never writes into those features.
 *
 * <p>Chains are read from the Szokások rows by the Szokások outcome rule (HabitStreakService#outcomes): a chain is part
 * of day D once it has a row on or before D and is not paused on D; it is done when every row of its active habits on
 * D is done, otherwise open (a day not done yet is open, today included). The streak view cannot be used: it shows
 * "today" as ahead whether missed or skipped. Follow-up: move this read into the habit feature.
 */
@Component
@RequiredArgsConstructor
public class DayRewardReader {

    static final Set<String> SLOTS = Set.of("06:30", "10:00", "14:00", "20:00");
    private static final String DONE = "done";
    /** How far before the range a chain's first row is looked for. */
    private static final int CHAIN_LOOKBACK_DAYS = 31;

    private final HabitChainRepository chainRepository;
    private final HabitDefRepository defRepository;
    private final HabitDayRepository dayRepository;
    private final HabitChainPauseRepository pauseRepository;
    private final CheckInRepository checkIns;
    private final AdherenceService adherence;
    private final SeasonTrainPort train;

    /** The facts of {@code day} as of {@code today} (today itself: food not judged yet, sessions done so far). */
    @Transactional(readOnly = true)
    public DayFacts facts(UUID userId, LocalDate day, LocalDate today) {
        return facts(userId, day, day, today).get(0);
    }

    /** The facts of every day of {@code from..to} (oldest first) as of {@code today}; at most 62 days. */
    @Transactional(readOnly = true)
    public List<DayFacts> facts(UUID userId, LocalDate from, LocalDate to, LocalDate today) {
        ChainDays chains = chainDays(userId, from, to);
        Map<LocalDate, Integer> checkinsByDay = checkIns.findByCreatedByAndDeletedFalseAndDateBetween(userId, from, to)
                .stream()
                .filter(c -> DONE.equals(c.getState()) && SLOTS.contains(c.getSlotTime()))
                .collect(Collectors.groupingBy(CheckInEntity::getDate,
                        Collectors.collectingAndThen(Collectors.mapping(CheckInEntity::getSlotTime,
                                Collectors.toSet()), Set::size)));
        Map<LocalDate, AdherenceDay> judged = adherence.range(userId, from, to).days().stream()
                .collect(Collectors.toMap(AdherenceDay::date, a -> a, (a, b) -> a));
        Set<String> doneToday = !to.isBefore(today) && !from.isAfter(today)
                ? train.doneSessions(userId, today, today).getOrDefault(today, Set.of()).stream()
                        .map(SessionKind::key).collect(Collectors.toSet())
                : Set.of();

        List<DayFacts> out = new ArrayList<>();
        for (LocalDate d = from; !d.isAfter(to); d = d.plusDays(1)) {
            AdherenceDay a = judged.get(d);
            boolean excused = a != null && a.excused();
            boolean foodJudged = d.isBefore(today) && a != null && a.judged();
            out.add(new DayFacts(d, excused, chains.part(HabitChainEntity.DAYPART_MORNING, d),
                    chains.part(HabitChainEntity.DAYPART_EVENING, d), checkinsByDay.getOrDefault(d, 0),
                    foodJudged, a == null ? null : a.kcal(), a == null ? null : a.targetKcal(),
                    a == null ? null : a.proteinG(), a == null ? null : a.targetProteinG(),
                    sessions(a, d, today, doneToday)));
        }
        return out;
    }

    private static List<Session> sessions(AdherenceDay a, LocalDate d, LocalDate today, Set<String> doneToday) {
        if (a == null || a.sessions() == null) {
            return List.of();
        }
        if (d.isBefore(today)) {
            return a.sessions().stream().map(s -> new Session(s.kind(), s.excused(), s.done())).toList();
        }
        return a.sessions().stream()
                .map(s -> new Session(s.kind(), s.excused(), s.excused() ? null : doneToday.contains(s.kind())))
                .toList();
    }

    private ChainDays chainDays(UUID userId, LocalDate from, LocalDate to) {
        Map<UUID, Set<String>> keysByChain = defRepository.findByCreatedByAndDeletedFalseOrderByPositionAsc(userId)
                .stream().filter(d -> Boolean.TRUE.equals(d.getActive()))
                .collect(Collectors.groupingBy(HabitDefEntity::getChainId,
                        Collectors.mapping(HabitDefEntity::getHabitKey, Collectors.toSet())));
        Map<UUID, List<HabitChainPauseEntity>> pauses = pauseRepository.findByCreatedBy(userId).stream()
                .collect(Collectors.groupingBy(HabitChainPauseEntity::getChainId));
        Map<String, Map<LocalDate, List<HabitDayEntity>>> rows = dayRepository
                .findByCreatedByAndHabitDateBetween(userId, from.minusDays(CHAIN_LOOKBACK_DAYS), to).stream()
                .collect(Collectors.groupingBy(HabitDayEntity::getHabitKey,
                        Collectors.groupingBy(HabitDayEntity::getHabitDate)));
        return new ChainDays(chainRepository.findByCreatedByAndDeletedFalseOrderByPositionAsc(userId), keysByChain,
                pauses, rows);
    }

    /** One user's chains with their rows and pauses, judged per day. */
    record ChainDays(List<HabitChainEntity> chains, Map<UUID, Set<String>> keysByChain,
                     Map<UUID, List<HabitChainPauseEntity>> pauses,
                     Map<String, Map<LocalDate, List<HabitDayEntity>>> rows) {

        /** Every chain of the daypart planned on d done → DONE; any open → OPEN; none planned → NONE. */
        Part part(String daypart, LocalDate d) {
            List<Boolean> planned = new ArrayList<>();
            for (HabitChainEntity c : chains) {
                if (!daypart.equals(c.getDaypart())) {
                    continue;
                }
                Set<String> keys = keysByChain.getOrDefault(c.getId(), Set.of());
                if (keys.isEmpty() || paused(c, pauses.getOrDefault(c.getId(), List.of()), d) || !started(keys, d)) {
                    continue;
                }
                List<HabitDayEntity> onDay = keys.stream()
                        .flatMap(k -> rows.getOrDefault(k, Map.of()).getOrDefault(d, List.of()).stream()).toList();
                planned.add(!onDay.isEmpty()
                        && onDay.stream().allMatch(r -> HabitDayEntity.STATUS_DONE.equals(r.getStatus())));
            }
            if (planned.isEmpty()) {
                return Part.NONE;
            }
            return planned.stream().allMatch(Boolean::booleanValue) ? Part.DONE : Part.OPEN;
        }

        private boolean started(Set<String> keys, LocalDate d) {
            return keys.stream().anyMatch(k -> rows.getOrDefault(k, Map.of()).keySet().stream()
                    .anyMatch(date -> !date.isAfter(d)));
        }

        /** The Szokások pause rule: inside a pause period, or a legacy pause (inactive with no open period). */
        static boolean paused(HabitChainEntity chain, List<HabitChainPauseEntity> pauses, LocalDate d) {
            boolean inPeriod = pauses.stream().anyMatch(p -> !d.isBefore(p.getPausedOn())
                    && (p.getResumedOn() == null || d.isBefore(p.getResumedOn())));
            boolean legacyPause = !Boolean.TRUE.equals(chain.getActive())
                    && pauses.stream().noneMatch(p -> p.getResumedOn() == null);
            return inPeriod || legacyPause;
        }
    }
}
