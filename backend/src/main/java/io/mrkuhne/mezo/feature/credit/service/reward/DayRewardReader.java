package io.mrkuhne.mezo.feature.credit.service.reward;

import io.mrkuhne.mezo.api.dto.HabitChainStreak;
import io.mrkuhne.mezo.api.dto.HabitStreakDay;
import io.mrkuhne.mezo.feature.biometrics.checkin.entity.CheckInEntity;
import io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInRepository;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.DayFacts;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.Part;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.Session;
import io.mrkuhne.mezo.feature.habit.service.HabitStreakService;
import io.mrkuhne.mezo.feature.season.port.SeasonTrainPort;
import io.mrkuhne.mezo.feature.season.port.SeasonTrainPort.SessionKind;
import io.mrkuhne.mezo.feature.season.service.AdherenceService;
import io.mrkuhne.mezo.feature.season.service.AdherenceService.AdherenceDay;
import java.time.LocalDate;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * mezo-r36n9.480 — gathers one day's facts for {@link DayRewardRules}: the habit chains (read through the Szokások
 * streaks, so pauses and kímélő days count as they do there), the four check-in slots, and the season's day judgement
 * (food, planned sessions, kímélő). Read-only; it never writes into those features.
 */
@Component
@RequiredArgsConstructor
public class DayRewardReader {

    static final Set<String> SLOTS = Set.of("06:30", "10:00", "14:00", "20:00");
    private static final String DONE = "done";

    private final HabitStreakService habits;
    private final CheckInRepository checkIns;
    private final AdherenceService adherence;
    private final SeasonTrainPort train;

    /** The facts of {@code day} as of {@code today} (today itself: food not judged yet, sessions done so far). */
    @Transactional(readOnly = true)
    public DayFacts facts(UUID userId, LocalDate day, LocalDate today) {
        List<HabitChainStreak> chains = habits.streaks(userId, day).getChains();
        Part morning = chain(chains, HabitChainStreak.DaypartEnum.MORNING, day);
        Part evening = chain(chains, HabitChainStreak.DaypartEnum.EVENING, day);
        int checkins = (int) checkIns.findByCreatedByAndDeletedFalseAndDateBetween(userId, day, day).stream()
                .filter(c -> DONE.equals(c.getState()) && SLOTS.contains(c.getSlotTime()))
                .map(CheckInEntity::getSlotTime).distinct().count();
        AdherenceDay a = adherence.range(userId, day, day).days().get(0);
        List<Session> sessions;
        if (day.isBefore(today)) {
            sessions = a.sessions().stream().map(s -> new Session(s.kind(), s.excused(), s.done())).toList();
        } else {
            Set<String> done = train.doneSessions(userId, day, day).getOrDefault(day, Set.of()).stream()
                    .map(SessionKind::key).collect(Collectors.toSet());
            sessions = a.sessions().stream()
                    .map(s -> new Session(s.kind(), s.excused(), s.excused() ? null : done.contains(s.kind())))
                    .toList();
        }
        boolean judged = day.isBefore(today) && a.judged();
        return new DayFacts(day, a.excused(), morning, evening, checkins, judged, a.kcal(), a.targetKcal(),
                a.proteinG(), a.targetProteinG(), sessions);
    }

    /** done → DONE; missed / forgiven → OPEN; skipped, ahead or no such chain → not part of the day. */
    static Part chain(List<HabitChainStreak> chains, HabitChainStreak.DaypartEnum daypart, LocalDate day) {
        List<HabitStreakDay.StateEnum> states = chains.stream().filter(c -> c.getDaypart() == daypart)
                .flatMap(c -> c.getWeek().stream()).filter(d -> day.equals(d.getDate()))
                .map(HabitStreakDay::getState).toList();
        List<HabitStreakDay.StateEnum> planned = states.stream()
                .filter(s -> s != HabitStreakDay.StateEnum.SKIPPED && s != HabitStreakDay.StateEnum.AHEAD).toList();
        if (planned.isEmpty()) {
            return Part.NONE;
        }
        return planned.stream().allMatch(s -> s == HabitStreakDay.StateEnum.DONE) ? Part.DONE : Part.OPEN;
    }
}
