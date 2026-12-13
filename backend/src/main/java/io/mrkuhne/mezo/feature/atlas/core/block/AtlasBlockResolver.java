package io.mrkuhne.mezo.feature.atlas.core.block;

import java.util.Set;
import java.util.UUID;

/**
 * Turns a block request into a block whose numbers the server read from the owner's data. Implemented per
 * capability as a Spring bean; the composer collects them all.
 */
public interface AtlasBlockResolver {

    /** The request kinds this resolver answers. */
    Set<String> kinds();

    AtlasBlockResult resolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context);
}
