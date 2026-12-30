package io.mrkuhne.mezo.feature.dayclose.service;

import io.mrkuhne.mezo.feature.dayclose.entity.DayCloseEntity;
import io.mrkuhne.mezo.feature.dayclose.repository.DayCloseRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.lifelog.service.OwnerClock;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** How the owner closed the day, as a fact (mezo-r36n9.585); Boop's own line under it is not one. */
@Service
@RequiredArgsConstructor
public class DayCloseFactReader implements FactReader {

    private static final int RATING_MAX = 5;

    private final DayCloseRepository days;
    private final OwnerClock ownerClock;

    @Override
    public FactType type() {
        return FactType.DAY_CLOSE;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        return days.findByCreatedByAndCloseDateBetween(user, from, to).stream()
            .filter(d -> !d.isDeleted())
            .sorted(Comparator.comparing(DayCloseEntity::getCloseDate))
            .map(this::fact).toList();
    }

    private LifeFact fact(DayCloseEntity d) {
        List<String> parts = new ArrayList<>();
        if (d.getDayRating() != null) {
            parts.add("a nap " + d.getDayRating() + "/" + RATING_MAX);
        }
        if (d.getEveningEnergy() != null) {
            parts.add("esti energia " + HuText.rating(d.getEveningEnergy()));
        }
        String goal = goal(d.getGoalOutcome());
        if (goal != null) {
            parts.add(goal);
        }
        return LifeFact.of(FactType.DAY_CLOSE, d.getId(), d.getCloseDate())
            .at(ownerClock.timeOn(d.getCloseDate(), d.getClosedAt()))
            .headline("Napzárás" + (parts.isEmpty() ? "" : ": " + String.join(", ", parts)))
            .detail(d.getGoalText() == null || d.getGoalText().isBlank() ? "" : "cél: " + d.getGoalText().strip())
            .measure(Measure.DAY_RATING, d.getDayRating())
            .measure(Measure.ENERGY, d.getEveningEnergy())
            .recordedAt(d.getClosedAt())
            .build();
    }

    private static String goal(String outcome) {
        return outcome == null ? null : switch (outcome) {
            case "done" -> "a cél sikerült";
            case "partial" -> "a cél részben sikerült";
            case "no" -> "a cél nem sikerült";
            default -> null;
        };
    }
}
