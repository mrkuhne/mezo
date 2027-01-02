package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.context.RenderedContext;
import io.mrkuhne.mezo.feature.lifelog.port.RewritableText;
import io.mrkuhne.mezo.feature.lifelog.service.OwnerClock;
import io.mrkuhne.mezo.feature.proactive.repository.WeeklySuggestionRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/** The suggestion for a week follows what he logs, edits or deletes about the week before it (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.PROACTIVE_SWITCH},
        havingValue = "true")
public class WeeklySuggestionText implements RewritableText {

    private final WeeklySuggestionRepository suggestions;
    private final WeeklySuggestionGenerator generator;
    private final OwnerClock clock;

    @Override
    public AiFeature feature() {
        return AiFeature.WEEKLY_SUGGESTION;
    }

    /** The one of a week that is over is not written again: it would speak of the goals of today. */
    @Override
    public List<StoredText> stored(LocalDate since) {
        LocalDate running = clock.today().minusDays(6);
        return suggestions.findByWeekStartGreaterThanEqual(since.isBefore(running) ? running : since).stream()
                .map(suggestion -> new StoredText(suggestion.getCreatedBy(), suggestion.getWeekStart())).toList();
    }

    /** It is written from the week before the one it is for. */
    @Override
    public LocalDate lastDay(LocalDate weekStart) {
        return weekStart.minusDays(1);
    }

    @Override
    public CreditFeature credit(UUID user, LocalDate weekStart) {
        return CreditFeature.BASE_AI;
    }

    @Override
    public RenderedContext context(UUID user, LocalDate weekStart) {
        return generator.facts(user, weekStart);
    }

    @Override
    public Optional<Runnable> write(UUID user, LocalDate weekStart, RenderedContext facts) {
        return generator.write(user, weekStart, facts).map(prose -> () ->
                suggestions.findByCreatedByAndWeekStart(user, weekStart).ifPresent(suggestion -> {
                    WeeklySuggestionGenerator.into(suggestion, prose);
                    suggestions.save(suggestion);
                }));
    }
}
