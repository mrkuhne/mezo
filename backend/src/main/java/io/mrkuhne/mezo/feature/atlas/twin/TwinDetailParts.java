package io.mrkuhne.mezo.feature.atlas.twin;

import io.mrkuhne.mezo.api.dto.AtlasTwinEvidenceItem;
import io.mrkuhne.mezo.api.dto.AtlasTwinHistoryItem;
import io.mrkuhne.mezo.api.dto.AtlasTwinRelated;
import io.mrkuhne.mezo.api.dto.AtlasTwinUsage;
import java.util.List;

/** What a source adds to a node's detail: its evidence, where it was used, its history and what it is linked to. */
public record TwinDetailParts(List<AtlasTwinEvidenceItem> evidence, AtlasTwinUsage usage,
                              List<AtlasTwinHistoryItem> history, List<AtlasTwinRelated> related) {

    public static final TwinDetailParts EMPTY = new TwinDetailParts(List.of(), null, List.of(), List.of());
}
