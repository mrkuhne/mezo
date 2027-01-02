package io.mrkuhne.mezo.feature.journal.service;

import io.mrkuhne.mezo.feature.journal.entity.DecisionEntryEntity;
import io.mrkuhne.mezo.feature.journal.repository.DecisionEntryRepository;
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

/**
 * The decisions as facts (mezo-r36n9.585). What it led to is a fact of the review's own day: on the day of the decision
 * nobody knew it. It says when he decided, or an old decision he looked back on today is told as today's.
 */
@Service
@RequiredArgsConstructor
public class DecisionFactReader implements FactReader {

    private static final int OUTCOME_MAX = 5;

    private final DecisionEntryRepository decisions;
    private final OwnerClock ownerClock;

    @Override
    public FactType type() {
        return FactType.DECISION;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        List<LifeFact> facts = new ArrayList<>();
        decisions.findByCreatedByAndDecidedOnBetweenAndDeletedFalseOrderByDecidedOnAsc(user, from, to)
            .forEach(d -> facts.add(LifeFact.of(FactType.DECISION, d.getId(), d.getDecidedOn())
                .headline("Döntés: " + d.getDecisionText().strip()).recordedAt(d.getCreatedAt()).build()));
        decisions.findByCreatedByAndReviewedAtGreaterThanEqualAndReviewedAtLessThanAndDeletedFalseOrderByReviewedAtAsc(
            user, ownerClock.startOf(from), ownerClock.startOf(to.plusDays(1))).forEach(d -> facts.add(outcome(d)));
        facts.sort(Comparator.comparing(LifeFact::day));
        return List.copyOf(facts);
    }

    private LifeFact outcome(DecisionEntryEntity d) {
        LocalDate day = ownerClock.dayOf(d.getReviewedAt());
        return LifeFact.of(FactType.DECISION, d.getId(), day)
            .at(ownerClock.timeOn(day, d.getReviewedAt()))
            .headline((day.equals(d.getDecidedOn()) ? "Döntés kimenete: "
                : "Korábbi döntés (" + HuText.day(d.getDecidedOn()) + ") kimenete: ") + d.getDecisionText().strip()
                + (d.getOutcomeRating() == null ? "" : ", " + d.getOutcomeRating() + "/" + OUTCOME_MAX))
            .note(d.getOutcomeText())
            .measure(Measure.OUTCOME, d.getOutcomeRating())
            .recordedAt(d.getReviewedAt())
            .build();
    }
}
