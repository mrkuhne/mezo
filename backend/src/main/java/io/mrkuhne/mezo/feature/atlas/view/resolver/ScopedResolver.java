package io.mrkuhne.mezo.feature.atlas.view.resolver;

import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResolver;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResult;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlocks;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasResolveContext;
import io.mrkuhne.mezo.feature.atlas.view.service.ViewToolkit;
import java.util.UUID;

/**
 * Base of the view resolvers: gives the block the stable id of its request slot and tells the view scope what the
 * block showed, so a later text block or source list can rely on it.
 */
abstract class ScopedResolver implements AtlasBlockResolver {

    /** Param the view composer sets so a block keeps its place in the answer; never read from a model. */
    public static final String SLOT = "_slot";

    protected final ViewToolkit kit;

    protected ScopedResolver(ViewToolkit kit) {
        this.kit = kit;
    }

    @Override
    public final AtlasBlockResult resolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        AtlasBlockResult result = doResolve(owner, request, context);
        if (result == null || result.block() == null) {
            return result;
        }
        int slot = request.integer(SLOT).orElse(-1);
        if (slot >= 0) {
            AtlasBlocks.withId("v" + slot, result.block());
        }
        kit.scope().record(slot, result);
        return result;
    }

    protected abstract AtlasBlockResult doResolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context);

    protected static String lang(AtlasResolveContext context) {
        return context.language();
    }
}
