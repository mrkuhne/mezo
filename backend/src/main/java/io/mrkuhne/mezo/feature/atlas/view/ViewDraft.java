package io.mrkuhne.mezo.feature.atlas.view;

import io.mrkuhne.mezo.api.dto.AtlasResponse;
import java.util.List;

/** What one {@code show_view} call composed: the blocks and the digests the later calls of the turn may quote. */
public record ViewDraft(AtlasResponse response, List<String> digests) {
}
