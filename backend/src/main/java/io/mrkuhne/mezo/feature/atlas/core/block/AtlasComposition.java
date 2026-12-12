package io.mrkuhne.mezo.feature.atlas.core.block;

import io.mrkuhne.mezo.api.dto.AtlasResponse;
import java.util.List;

/** The typed answer plus the one-line digests of the kept blocks and the reasons for every refused request. */
public record AtlasComposition(AtlasResponse response, List<String> digests, List<String> refusals) {
}
