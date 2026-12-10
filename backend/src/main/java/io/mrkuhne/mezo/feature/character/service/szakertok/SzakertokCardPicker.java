package io.mrkuhne.mezo.feature.character.service.szakertok;

import io.mrkuhne.mezo.feature.character.entity.CharacterClaimEntity;
import java.util.Optional;
import java.util.UUID;

/**
 * Pure ordering of the day's single Szakértők card (mezo-r36n9.362): experiment result, then prediction result, then
 * an experiment offer, then a new prediction, then the „Így van?” opinion question. The running experiment's tick is
 * not part of this pick — it is always shown on top of it.
 */
public final class SzakertokCardPicker {

    public static final String EXPERIMENT_RESULT = "EXPERIMENT_RESULT";
    public static final String PREDICTION_RESULT = "PREDICTION_RESULT";
    public static final String EXPERIMENT_OFFER = "EXPERIMENT_OFFER";
    public static final String PREDICTION_NEW = "PREDICTION_NEW";
    public static final String CONFIRM = "CONFIRM";

    /** Everything that could be today's card; each empty when there is nothing of that kind to show. */
    public record Candidates(Optional<UUID> experimentResult, Optional<UUID> predictionResult, Optional<UUID> offer,
                             Optional<UUID> newPrediction, Optional<CharacterClaimEntity> confirm) {}

    /** The chosen card: its kind, the row it points at and the expert behind it. */
    public record Pick(String kind, UUID refId, String expertKey) {}

    private SzakertokCardPicker() {}

    public static Optional<Pick> pick(Candidates c) {
        if (c.experimentResult().isPresent()) {
            return Optional.of(new Pick(EXPERIMENT_RESULT, c.experimentResult().get(), null));
        }
        if (c.predictionResult().isPresent()) {
            return Optional.of(new Pick(PREDICTION_RESULT, c.predictionResult().get(), null));
        }
        if (c.offer().isPresent()) {
            return Optional.of(new Pick(EXPERIMENT_OFFER, c.offer().get(), null));
        }
        if (c.newPrediction().isPresent()) {
            return Optional.of(new Pick(PREDICTION_NEW, c.newPrediction().get(), null));
        }
        return c.confirm().map(claim -> new Pick(CONFIRM, claim.getId(), claim.getProposedBy()));
    }
}
