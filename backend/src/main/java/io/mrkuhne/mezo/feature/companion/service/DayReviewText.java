package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.repository.DayReviewRepository;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.context.RenderedContext;
import io.mrkuhne.mezo.feature.lifelog.port.RewritableText;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/** The words about a closed day, written again when he logs something for it later (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class DayReviewText implements RewritableText {

    private final DayReviewRepository reviews;
    private final DayReviewService service;

    @Override
    public AiFeature feature() {
        return AiFeature.DAY_REVIEW;
    }

    @Override
    public List<StoredText> stored(LocalDate since) {
        return reviews.findByDateGreaterThanEqual(since).stream()
            .map(review -> new StoredText(review.getCreatedBy(), review.getDate())).toList();
    }

    @Override
    public LocalDate lastDay(LocalDate date) {
        return date;
    }

    @Override
    public CreditFeature credit(UUID user, LocalDate date) {
        return CreditFeature.BASE_AI;
    }

    @Override
    public RenderedContext context(UUID user, LocalDate date) {
        return service.facts(user, date);
    }

    @Override
    public Optional<Runnable> write(UUID user, LocalDate date, RenderedContext facts) {
        return service.rewrite(user, date, facts);
    }
}
