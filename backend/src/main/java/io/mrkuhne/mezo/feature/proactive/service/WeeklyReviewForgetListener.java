package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity;
import io.mrkuhne.mezo.feature.companion.service.ForgottenTextEvent;
import io.mrkuhne.mezo.feature.proactive.entity.WeeklyReviewEntity;
import io.mrkuhne.mezo.feature.proactive.entity.WeeklyReviewHighlightsEnvelope;
import io.mrkuhne.mezo.feature.proactive.entity.WeeklyReviewHighlightsEnvelope.Highlight;
import io.mrkuhne.mezo.feature.proactive.repository.WeeklyReviewRepository;
import java.time.LocalDate;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Component;

/**
 * "Elfelejtem" for the stored weekly reviews (mezo-r36n9.485.46 A2): a highlight's label is the fact's own sentence (or
 * the pattern's title), read back by the record tools and the next week's context, so it leaves with what it names.
 * Runs inside the forget's transaction, whatever the proactive switches say: old rows outlive them.
 */
@Component
@RequiredArgsConstructor
public class WeeklyReviewForgetListener {

    private final WeeklyReviewRepository repository;

    @EventListener
    public void onForgotten(ForgottenTextEvent event) {
        for (WeeklyReviewEntity review : repository.findByCreatedByAndWeekStartGreaterThanEqual(
                event.userId(), LocalDate.EPOCH)) {
            List<Highlight> all = review.getHighlights().highlights();
            List<Highlight> kept = all.stream().filter(highlight -> !names(highlight, event)).toList();
            if (kept.size() < all.size()) {
                review.setHighlights(new WeeklyReviewHighlightsEnvelope(kept));
                repository.save(review);
            }
        }
    }

    private static boolean names(Highlight highlight, ForgottenTextEvent event) {
        if (highlight.refId() != null && event.refIds().contains(highlight.refId())) {
            return true;
        }
        if (event.textKey() == null || highlight.label() == null || !Highlight.KIND_FACT.equals(highlight.kind())) {
            return false;
        }
        String key = MemoryForgetVetoEntity.factTextVetoKey(highlight.label());
        return key.equals(event.textKey()) || (highlight.label().length() >= WeeklyReviewGenerator.FACT_LABEL_MAX
                && !key.isEmpty() && event.textKey().startsWith(key));
    }
}
