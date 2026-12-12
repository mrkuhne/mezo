package io.mrkuhne.mezo.feature.atlas.review.service;

import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResolver;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResult;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasResolveContext;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewPeriod;
import io.mrkuhne.mezo.feature.atlas.review.model.SceneDraft;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * Block request kind {@code review_summary}: {@code { kind, from }} becomes the key-metrics block of that period's
 * review, read from the owner's data by code (no model, nothing stored).
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_REVIEW_SWITCH, havingValue = "true")
public class ReviewSummaryBlockResolver implements AtlasBlockResolver {

    public static final String KIND = "review_summary";

    private final AtlasReviewService reviews;

    @Override
    public Set<String> kinds() {
        return Set.of(KIND);
    }

    @Override
    public AtlasBlockResult resolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        String kind = request.text("kind").orElse(ReviewPeriod.WEEK);
        Optional<LocalDate> from = request.date("from");
        List<SceneDraft> scenes;
        try {
            scenes = reviews.scenes(owner, kind, from.orElse(null), context.language());
        } catch (SystemRuntimeErrorException e) {
            return AtlasBlockResult.refused("invalid_period");
        }
        return scenes.stream().filter(s -> ReviewSceneBuilder.KEY_METRICS.equals(s.kind())).findFirst()
            .filter(s -> !s.blocks().isEmpty())
            .map(s -> AtlasBlockResult.of(s.blocks().getFirst(), s.evidence(), s.narrative()))
            .orElseGet(() -> AtlasBlockResult.refused("no_data"));
    }
}
