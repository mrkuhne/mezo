package io.mrkuhne.mezo.feature.atlas.view.resolver;

import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasSourceListPayload;
import io.mrkuhne.mezo.api.dto.AtlasSourceListPayloadSourcesInner;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResult;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlocks;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasResolveContext;
import io.mrkuhne.mezo.feature.atlas.core.block.StandardBlockPayloads;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceBag;
import io.mrkuhne.mezo.feature.atlas.view.metric.ViewFormat;
import io.mrkuhne.mezo.feature.atlas.view.service.ViewToolkit;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/** {@code sources}: where the numbers of the other blocks of the same view come from. */
@Component
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_VIEW_SWITCH, havingValue = "true")
public class SourceResolver extends ScopedResolver {

    public SourceResolver(ViewToolkit kit) {
        super(kit);
    }

    @Override
    public Set<String> kinds() {
        return Set.of("sources");
    }

    @Override
    protected AtlasBlockResult doResolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        String lang = lang(context);
        EvidenceBag bag = new EvidenceBag();
        kit.scope().evidence().forEach(bag::add);
        List<AtlasEvidenceRef> refs = bag.all().stream().limit(20).toList();
        if (refs.isEmpty()) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "Ebben a nézetben nincs adatblokk, aminek forrását fel lehetne sorolni.",
                "This view has no data block whose sources could be listed."));
        }
        List<AtlasSourceListPayloadSourcesInner> sources = refs.stream().map(r -> AtlasSourceListPayloadSourcesInner.builder()
            .evidenceId(r.getId()).label(r.getLabel())
            .detail(r.getFrom() == null ? null : r.getFrom() + ".." + r.getTo()).build()).toList();
        String plain = String.join("; ", refs.stream().map(AtlasEvidenceRef::getLabel).toList());
        return AtlasBlockResult.of(AtlasBlocks.of(StandardBlockPayloads.SOURCE_LIST, ViewFormat.pick(lang, "Források", "Sources"),
            ViewFormat.pick(lang, "Források: ", "Sources: ") + plain, AtlasSourceListPayload.builder().sources(sources).build(), refs, null),
            refs, null);
    }
}
