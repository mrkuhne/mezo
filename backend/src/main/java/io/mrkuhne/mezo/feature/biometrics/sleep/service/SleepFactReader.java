package io.mrkuhne.mezo.feature.biometrics.sleep.service;

import io.mrkuhne.mezo.feature.biometrics.sleep.entity.SleepLogEntity;
import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The nights as facts, on the day the owner woke up (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class SleepFactReader implements FactReader {

    private static final int NOON = 12;

    private final SleepLogRepository sleeps;

    @Override
    public FactType type() {
        return FactType.SLEEP;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        return sleeps.findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc(user, from, to).stream()
            .sorted(Comparator.comparing(SleepLogEntity::getDate).thenComparing(SleepLogEntity::getCreatedAt))
            .map(SleepFactReader::fact).toList();
    }

    private static LifeFact fact(SleepLogEntity s) {
        String quality = HuText.rating(s.getQuality());
        // the night ended this morning, so nothing the day brought can have caused it
        String headline = "Alvás a megelőző éjjel"
            + (s.getDurationH() == null ? "" : ": " + HuText.num(s.getDurationH().doubleValue(), 1) + " óra")
            + (quality == null ? "" : (s.getDurationH() == null ? ": " : ", ") + "minőség " + quality);
        LocalTime bed = HuText.clock(s.getBedtime());
        LocalTime wake = HuText.clock(s.getWakeup());
        return LifeFact.of(FactType.SLEEP, s.getId(), s.getDate())
            .headline(headline)
            .detail(detail(s, bed, wake))
            .note(s.getNotes())
            .measure(Measure.SLEEP_H, s.getDurationH()).measure(Measure.SLEEP_QUALITY, s.getQuality())
            .measure(Measure.AWAKENINGS, s.getAwakenings())
            .measure(Measure.BEDTIME_HOUR, eveningHour(bed)).measure(Measure.WAKEUP_HOUR, hour(wake))
            .recordedAt(s.getCreatedAt())
            .build();
    }

    private static String detail(SleepLogEntity s, LocalTime bed, LocalTime wake) {
        List<String> parts = new ArrayList<>();
        if (bed != null && wake != null) {
            parts.add(bed + "–" + wake);
        }
        if (s.getAwakenings() != null && s.getAwakenings() > 0) {
            parts.add(s.getAwakenings() + " ébredés");
        }
        minutes(parts, "mély alvás", s.getDeepMin());
        minutes(parts, "REM", s.getRemMin());
        minutes(parts, "ébren", s.getAwakeMin());
        if (s.getSleepingHr() != null) {
            parts.add("alvás alatti pulzus " + s.getSleepingHr());
        }
        return String.join(", ", parts);
    }

    private static void minutes(List<String> parts, String label, Integer value) {
        if (value != null) {
            parts.add(label + " " + value + " perc");
        }
    }

    private static Double hour(LocalTime t) {
        return t == null ? null : t.getHour() + t.getMinute() / 60.0;
    }

    /** A bedtime after midnight runs on (00:30 is 24.5), so „later” is always a larger number. */
    private static Double eveningHour(LocalTime t) {
        return t == null ? null : hour(t) + (t.getHour() < NOON ? 24 : 0);
    }
}
