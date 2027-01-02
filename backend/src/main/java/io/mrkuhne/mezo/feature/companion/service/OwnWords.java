package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.service.LifeContext;
import java.time.LocalDate;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * What he wrote himself on one day, for the finders of people and of life events (mezo-r36n9.585). It comes from the
 * common fact source, so a new kind of fact that carries his words is read without a line here; what the learning
 * pause covers is left out there.
 */
@Component
@RequiredArgsConstructor
public class OwnWords {

    private static final Locale HUNGARIAN = Locale.of("hu");
    /** His words stand in the headline itself. */
    private static final Set<FactType> WRITTEN_BY_HIM = Set.of(FactType.DECISION, FactType.INTENTION);
    /** The names the prompts of the finders use. */
    private static final Map<FactType, String> LABELS =
        Map.of(FactType.JOURNAL, "NAPLÓ", FactType.RITUAL, "ESTI REFLEXIÓ");

    private final LifeContext lifeContext;

    /**
     * One line for each thing he wrote, labelled with where he wrote it. A day is read once, so a kind that cannot be
     * read fails it: the finder's job logs that, instead of looking for people in half of the day.
     */
    public List<String> of(AiFeature feature, UUID user, LocalDate day) {
        return feature.profile().map(profile -> lines(lifeContext.everyFact(user, profile, day))).orElse(List.of());
    }

    static List<String> lines(List<LifeFact> facts) {
        return facts.stream().map(OwnWords::line).filter(line -> !line.isEmpty()).toList();
    }

    private static String line(LifeFact fact) {
        String note = fact.note().strip();
        if (WRITTEN_BY_HIM.contains(fact.type())) {
            return fact.headline() + (note.isEmpty() ? "" : "; " + note);
        }
        return note.isEmpty() ? ""
            : LABELS.getOrDefault(fact.type(), fact.type().label().toUpperCase(HUNGARIAN)) + ": " + note;
    }
}
