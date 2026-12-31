package io.mrkuhne.mezo.feature.intention.service;

import io.mrkuhne.mezo.feature.intention.repository.DailyIntentionRepository;
import io.mrkuhne.mezo.feature.intention.repository.IntentionFocusRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The day's focuses, and how living by them went, as facts (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class IntentionFactReader implements FactReader {

    /** A focus begins with this; the rest is what the owner wrote. */
    public static final String FOCUS = "Napi fókusz: ";

    private final IntentionFocusRepository focuses;
    private final DailyIntentionRepository days;

    @Override
    public FactType type() {
        return FactType.INTENTION;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        List<LifeFact> facts = new ArrayList<>();
        focuses.findByCreatedByAndFocusDateBetweenAndDeletedFalseOrderByFocusDateAsc(user, from, to)
            .forEach(f -> facts.add(LifeFact.of(FactType.INTENTION, f.getId(), f.getFocusDate())
                .headline(FOCUS + f.getText().strip()).recordedAt(f.getCreatedAt()).build()));
        days.findByCreatedByAndIntentionDateBetweenAndDeletedFalseOrderByIntentionDateAsc(user, from, to).stream()
            .filter(d -> words(d.getReflection()) != null)
            .forEach(d -> facts.add(LifeFact.of(FactType.INTENTION, d.getId(), d.getIntentionDate())
                .headline("Napi szándék sikerült: " + words(d.getReflection())).recordedAt(d.getCreatedAt()).build()));
        facts.sort(Comparator.comparing(LifeFact::day));
        return List.copyOf(facts);
    }

    private static String words(String reflection) {
        return reflection == null ? null : switch (reflection) {
            case "yes" -> "igen";
            case "partial" -> "részben";
            case "no" -> "nem";
            default -> null;
        };
    }
}
