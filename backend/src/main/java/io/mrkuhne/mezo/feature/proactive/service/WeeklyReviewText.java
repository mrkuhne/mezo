package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.context.RenderedContext;
import io.mrkuhne.mezo.feature.lifelog.port.RewritableText;
import io.mrkuhne.mezo.feature.proactive.entity.WeeklyReviewEntity;
import io.mrkuhne.mezo.feature.proactive.repository.WeeklyReviewRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * The review of a week follows what he logs, edits or deletes about it later (mezo-r36n9.585). Only the text: the lessons
 * of the week were offered with the first one, and he may have answered them.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.PROACTIVE_SWITCH},
        havingValue = "true")
public class WeeklyReviewText implements RewritableText {

    private final WeeklyReviewRepository reviews;
    private final WeeklyReviewGenerator generator;

    @Override
    public AiFeature feature() {
        return AiFeature.WEEKLY_REVIEW;
    }

    @Override
    public List<StoredText> stored(LocalDate since) {
        return reviews.findByWeekStartGreaterThanEqual(since).stream()
                .map(review -> new StoredText(review.getCreatedBy(), review.getWeekStart())).toList();
    }

    @Override
    public LocalDate lastDay(LocalDate weekStart) {
        return weekStart.plusDays(6);
    }

    /** A full review is only written again as a full one: without the right to it, it stays as it is. */
    @Override
    public CreditFeature credit(UUID user, LocalDate weekStart) {
        return isShort(user, weekStart) ? CreditFeature.BASE_AI : CreditFeature.WEEKLY_REVIEW;
    }

    @Override
    public RenderedContext context(UUID user, LocalDate weekStart) {
        return generator.facts(user, weekStart);
    }

    @Override
    public Optional<Runnable> write(UUID user, LocalDate weekStart, RenderedContext facts) {
        return generator.write(user, weekStart, isShort(user, weekStart), facts).map(written -> () ->
                reviews.findByCreatedByAndWeekStart(user, weekStart).ifPresent(review -> {
                    written.into(review);
                    reviews.save(review);
                }));
    }

    private boolean isShort(UUID user, LocalDate weekStart) {
        return reviews.findByCreatedByAndWeekStart(user, weekStart).map(WeeklyReviewEntity::getDayNotes)
                .map(notes -> Boolean.TRUE.equals(notes.shortForm())).orElse(false);
    }
}
