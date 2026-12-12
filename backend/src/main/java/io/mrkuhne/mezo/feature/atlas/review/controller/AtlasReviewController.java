package io.mrkuhne.mezo.feature.atlas.review.controller;

import io.mrkuhne.mezo.api.controller.AtlasReviewApi;
import io.mrkuhne.mezo.api.dto.AtlasReviewPeriodList;
import io.mrkuhne.mezo.api.dto.AtlasReviewStoryboard;
import io.mrkuhne.mezo.feature.atlas.review.service.AtlasReviewService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.time.LocalDate;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.RestController;

/** /api/atlas/reviews/** (mezo-r36n9.420) — mappings come from the generated {@link AtlasReviewApi}. */
@RestController
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_REVIEW_SWITCH, havingValue = "true")
public class AtlasReviewController implements AtlasReviewApi {

    private final AtlasReviewService reviews;
    private final CurrentUserId currentUserId;

    @Override
    public AtlasReviewStoryboard getAtlasReviewStoryboard(String kind, LocalDate from, LocalDate to) {
        return reviews.storyboard(currentUserId.get(), kind, from, to, false);
    }

    @Override
    public AtlasReviewStoryboard refreshAtlasReviewStoryboard(String kind, LocalDate from, LocalDate to) {
        return reviews.storyboard(currentUserId.get(), kind, from, to, true);
    }

    @Override
    public AtlasReviewPeriodList listAtlasReviewPeriods() {
        return reviews.periods(currentUserId.get());
    }
}
