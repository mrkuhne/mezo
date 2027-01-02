package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.lifelog.fact.FactStatus;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Kind;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity;
import io.mrkuhne.mezo.feature.train.entity.SportSlotSkipEntity;
import io.mrkuhne.mezo.feature.train.repository.PlannedSkipRepository;
import io.mrkuhne.mezo.feature.train.repository.SportSlotSkipRepository;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What the owner (or an accepted advice) skipped, with the reason, as facts (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class SkipFactReader implements FactReader {

    private final PlannedSkipRepository skips;
    private final SportSlotSkipRepository slotSkips;

    /** One occurrence of a weekly sport slot. */
    private record Slot(LocalDate date, String time) {
    }

    @Override
    public FactType type() {
        return FactType.SKIP;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        List<LifeFact> facts = new ArrayList<>();
        Set<Slot> told = new HashSet<>();
        for (PlannedSkipEntity s : skips.findByCreatedByAndDateBetweenAndDeletedFalse(user, from, to)) {
            if (s.getKind() == Kind.SPORT) {
                told.add(new Slot(s.getDate(), s.getTime()));
            }
            String reason = PlanWords.reason(s.getReasonCategory());
            facts.add(LifeFact.of(FactType.SKIP, s.getId(), s.getDate())
                .at(HuText.clock(s.getTime()))
                .status(FactStatus.SKIPPED)
                .headline("Kihagyva: " + PlanWords.kind(s.getKind()) + (reason == null ? "" : ", ok: " + reason))
                .note(s.getReasonText())
                .recordedAt(s.getCreatedAt())
                .build());
        }
        for (SportSlotSkipEntity s : slotSkips.findByCreatedByAndDateBetweenAndDeletedFalse(user, from, to)) {
            if (told.add(new Slot(s.getDate(), s.getTime()))) {
                facts.add(LifeFact.of(FactType.SKIP, s.getId(), s.getDate())
                    .at(HuText.clock(s.getTime()))
                    .status(FactStatus.SKIPPED)
                    .headline("Kihagyva: " + PlanWords.kind(Kind.SPORT))
                    .recordedAt(s.getCreatedAt())
                    .build());
            }
        }
        facts.sort(Comparator.comparing(LifeFact::day)
            .thenComparing(LifeFact::at, Comparator.nullsLast(Comparator.naturalOrder()))
            .thenComparing(LifeFact::sourceId));
        return List.copyOf(facts);
    }
}
