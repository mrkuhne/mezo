package io.mrkuhne.mezo.feature.atlas.twin;

import io.mrkuhne.mezo.api.dto.AtlasTwinNode;
import java.util.Set;

/** One node plus the data-use domains it was derived from (an empty set = it belongs to none and is never withheld). */
public record TwinItem(AtlasTwinNode node, Set<String> domains) {

    public boolean advertises(TwinAction action) {
        return node.getAllowedActions().contains(action.wire());
    }
}
