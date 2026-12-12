package io.mrkuhne.mezo.feature.atlas.review.model;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import java.util.List;

/**
 * A scene before it is wrapped for the wire: the computed narrative, the fact lines every number and name of that
 * narrative comes from (the fact sheet a model's wording is checked against), the typed blocks and their evidence.
 */
public record SceneDraft(String id, String kind, String title, String narrative, List<String> factLines,
                         List<AtlasBlock> blocks, List<AtlasEvidenceRef> evidence, String emphasis) {

    public SceneDraft withEmphasis(String newEmphasis) {
        return new SceneDraft(id, kind, title, narrative, factLines, blocks, evidence, newEmphasis);
    }
}
