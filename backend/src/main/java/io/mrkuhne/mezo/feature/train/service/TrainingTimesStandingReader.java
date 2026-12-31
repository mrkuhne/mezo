package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import io.mrkuhne.mezo.feature.train.repository.GymScheduleSlotRepository;
import io.mrkuhne.mezo.feature.train.repository.SportScheduleSlotRepository;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.time.LocalDate;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * When he usually trains in a week, for {@link StandingType#TRAINING_TIMES}. Whether there is a workout on a given day
 * is the plan's to say: without these hours a day off the plan was told as an easy one (mezo-r36n9.585).
 */
@Service
@RequiredArgsConstructor
public class TrainingTimesStandingReader implements StandingReader {

    private static final String GYM = "gym";

    private final GymScheduleSlotRepository gym;
    private final SportScheduleSlotRepository sport;

    @Override
    public StandingType type() {
        return StandingType.TRAINING_TIMES;
    }

    @Override
    @Transactional(readOnly = true)
    public List<StandingFact> read(UUID user, LocalDate asOf) {
        Map<String, String> times = new LinkedHashMap<>();
        gym.findByCreatedByAndDeletedFalseOrderByDayOfWeekAscTimeAsc(user)
            .forEach(s -> add(times, GYM, s.getDayOfWeek(), s.getTime()));
        sport.findByCreatedByAndDeletedFalseOrderByDayOfWeekAscTimeAsc(user)
            .forEach(s -> add(times, SportKindNames.of(s.getSport()), s.getDayOfWeek(), s.getTime()));
        return times.isEmpty() ? List.of() : List.of(StandingFact.of(StandingType.TRAINING_TIMES, null,
            times.entrySet().stream().map(e -> e.getKey() + ": " + e.getValue()).collect(Collectors.joining("; "))));
    }

    private static void add(Map<String, String> times, String what, Integer day, String time) {
        times.merge(what, HuText.weekday(day) + " " + time, (a, b) -> a + ", " + b);
    }
}
