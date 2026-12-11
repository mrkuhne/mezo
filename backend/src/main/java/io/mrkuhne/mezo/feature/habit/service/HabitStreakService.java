package io.mrkuhne.mezo.feature.habit.service;

import io.mrkuhne.mezo.api.dto.HabitChainStreak;
import io.mrkuhne.mezo.api.dto.HabitStreakDay;
import io.mrkuhne.mezo.api.dto.HabitStreaksResponse;
import io.mrkuhne.mezo.feature.habit.entity.HabitChainEntity;
import io.mrkuhne.mezo.feature.habit.entity.HabitChainPauseEntity;
import io.mrkuhne.mezo.feature.habit.entity.HabitDayEntity;
import io.mrkuhne.mezo.feature.habit.entity.HabitDefEntity;
import io.mrkuhne.mezo.feature.habit.repository.HabitChainPauseRepository;
import io.mrkuhne.mezo.feature.habit.repository.HabitChainRepository;
import io.mrkuhne.mezo.feature.habit.repository.HabitDefRepository;
import io.mrkuhne.mezo.feature.habit.repository.HabitDayRepository;
import io.mrkuhne.mezo.feature.habit.service.HabitStreakCalculator.DayOutcome;
import io.mrkuhne.mezo.feature.habit.service.HabitStreakCalculator.Kind;
import io.mrkuhne.mezo.feature.habit.service.HabitStreakCalculator.Result;
import io.mrkuhne.mezo.feature.habit.service.HabitStreakCalculator.WeekState;
import io.mrkuhne.mezo.feature.train.service.RecoveryPeriodService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Per-chain forgiving streaks for the iPhone Szokások surfaces (spec 2026-12-11 §4.2, §4.10), derived on the fly from
 * {@code habit_day} over the last 365 days — no table of its own, and {@code summary()} (read on every chat turn) stays
 * untouched.
 *
 * <p>A chain's day: SKIPPED when it lies in one of the chain's pause periods ({@code habit_chain_pause}, so a pause
 * never ends a run and a paused chain keeps the streak it had), the day is a kímélő day, or it lies before the chain's
 * first row;
 * COUNTED when every row of the chain's active habits is done; otherwise MISSED (a day without rows after the first
 * one is an unopened day — the nightly job materialises those, so it is a real miss).
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.HABIT_SWITCH, havingValue = "true")
public class HabitStreakService {

    private static final int WINDOW_DAYS = 365;

    private final HabitChainRepository chainRepository;
    private final HabitDayRepository dayRepository;
    private final HabitDefRepository defRepository;
    private final HabitChainPauseRepository pauseRepository;
    private final RecoveryPeriodService recoveryPeriodService;

    @Transactional(readOnly = true)
    public HabitStreaksResponse streaks(UUID userId) {
        return streaks(userId, LocalDate.now());
    }

    @Transactional(readOnly = true)
    public HabitStreaksResponse streaks(UUID userId, LocalDate today) {
        LocalDate from = today.minusDays(WINDOW_DAYS);
        // a paused chain's habits count too: its days before the pause still make its streak
        List<HabitDefEntity> defs = defRepository.findByCreatedByAndDeletedFalseOrderByPositionAsc(userId).stream()
            .filter(d -> Boolean.TRUE.equals(d.getActive())).toList();
        Map<UUID, List<HabitChainPauseEntity>> pausesByChain = pauseRepository.findByCreatedBy(userId).stream()
            .collect(Collectors.groupingBy(HabitChainPauseEntity::getChainId));
        Map<UUID, Set<String>> keysByChain = defs.stream().collect(Collectors.groupingBy(
            HabitDefEntity::getChainId, Collectors.mapping(HabitDefEntity::getHabitKey, Collectors.toSet())));
        Map<String, Map<LocalDate, List<HabitDayEntity>>> rowsByKey = dayRepository
            .findByCreatedByAndHabitDateBetween(userId, from, today).stream()
            .collect(Collectors.groupingBy(HabitDayEntity::getHabitKey,
                Collectors.groupingBy(HabitDayEntity::getHabitDate)));
        Set<LocalDate> kimelo = recoveryPeriodService.fuelDays(userId, from, today).keySet();

        List<HabitChainStreak> out = new ArrayList<>();
        for (HabitChainEntity chain : chainRepository.findByCreatedByAndDeletedFalseOrderByPositionAsc(userId)) {
            Set<String> keys = keysByChain.getOrDefault(chain.getId(), Set.of());
            Result r = HabitStreakCalculator.compute(
                outcomes(chain, keys, pausesByChain.getOrDefault(chain.getId(), List.of()), rowsByKey, kimelo, from,
                    today), today);
            out.add(HabitChainStreak.builder()
                .chainKey(chain.getChainKey())
                .daypart(HabitChainStreak.DaypartEnum.fromValue(chain.getDaypart()))
                .streakDays(r.streakDays())
                .bestStreakDays(r.bestStreakDays())
                .forgivenThisWeek(r.forgivenThisWeek())
                .lastCountedDate(r.lastCountedDate())
                .week(week(r, today))
                .build());
        }
        return HabitStreaksResponse.builder().chains(out).build();
    }

    private static List<DayOutcome> outcomes(HabitChainEntity chain, Set<String> keys,
                                             List<HabitChainPauseEntity> pauses,
                                             Map<String, Map<LocalDate, List<HabitDayEntity>>> rowsByKey,
                                             Set<LocalDate> kimelo, LocalDate from, LocalDate today) {
        Map<LocalDate, List<HabitDayEntity>> byDate = new HashMap<>();
        for (String key : keys) {
            rowsByKey.getOrDefault(key, Map.of())
                .forEach((date, rows) -> byDate.computeIfAbsent(date, d -> new ArrayList<>()).addAll(rows));
        }
        LocalDate first = byDate.keySet().stream().min(LocalDate::compareTo).orElse(null);
        List<DayOutcome> out = new ArrayList<>();
        if (first == null) {
            return out;
        }
        for (LocalDate d = first.isBefore(from) ? from : first; !d.isAfter(today); d = d.plusDays(1)) {
            Kind kind;
            List<HabitDayEntity> rows = byDate.get(d);
            if (paused(chain, pauses, d) || kimelo.contains(d)) {
                kind = Kind.SKIPPED;
            } else if (rows == null || rows.isEmpty()) {
                kind = Kind.MISSED;
            } else {
                kind = rows.stream().allMatch(r -> HabitDayEntity.STATUS_DONE.equals(r.getStatus()))
                    ? Kind.COUNTED : Kind.MISSED;
            }
            out.add(new DayOutcome(d, kind));
        }
        return out;
    }

    /**
     * True when {@code d} lies in a pause period ({@code [pausedOn, resumedOn)}, open-ended while it runs). A chain
     * paused before pause periods were logged has none: it counts as paused on every day, as it did before.
     */
    static boolean paused(HabitChainEntity chain, List<HabitChainPauseEntity> pauses, LocalDate d) {
        boolean inPeriod = pauses.stream().anyMatch(p -> !d.isBefore(p.getPausedOn())
            && (p.getResumedOn() == null || d.isBefore(p.getResumedOn())));
        boolean legacyPause = !Boolean.TRUE.equals(chain.getActive())
            && pauses.stream().noneMatch(p -> p.getResumedOn() == null);
        return inPeriod || legacyPause;
    }

    private static List<HabitStreakDay> week(Result r, LocalDate today) {
        LocalDate monday = today.with(DayOfWeek.MONDAY);
        List<HabitStreakDay> out = new ArrayList<>();
        for (int i = 0; i < 7; i++) {
            LocalDate d = monday.plusDays(i);
            WeekState s = d.isAfter(today) ? WeekState.AHEAD : r.states().getOrDefault(d, WeekState.SKIPPED);
            if (d.equals(today) && s == WeekState.SKIPPED) {
                s = WeekState.AHEAD;
            }
            out.add(HabitStreakDay.builder().date(d)
                .state(HabitStreakDay.StateEnum.fromValue(s.name().toLowerCase())).build());
        }
        return out;
    }
}
