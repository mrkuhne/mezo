package io.mrkuhne.mezo.feature.atlas.core.block;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import java.util.List;

/**
 * One resolver's answer: the finished block with the evidence it rests on and a one-line digest for the model, or a
 * plain reason why there is nothing to show.
 */
public record AtlasBlockResult(AtlasBlock block, List<AtlasEvidenceRef> evidence, String digest, String refusal) {

    public static AtlasBlockResult of(AtlasBlock block, List<AtlasEvidenceRef> evidence, String digest) {
        return new AtlasBlockResult(block, evidence == null ? List.of() : evidence, digest, null);
    }

    /** Nothing to show, with a plain reason for the model. */
    public static AtlasBlockResult refused(String reason) {
        return new AtlasBlockResult(null, List.of(), null, reason == null || reason.isBlank() ? "no_data" : reason);
    }
}
