package io.mrkuhne.mezo.feature.atlas.experiment.service;

import io.mrkuhne.mezo.api.dto.AtlasResponse;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResolver;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResult;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasResolveContext;
import io.mrkuhne.mezo.feature.atlas.experiment.repository.AtlasExperimentRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/** Block request kind {@code experiment_result} ({@code experimentId}): the result block of one of the owner's experiments. */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_EXPERIMENT_SWITCH, FeaturesConfiguration.COMPANION_SWITCH},
    havingValue = "true")
public class ExperimentBlockResolver implements AtlasBlockResolver {

    public static final String KIND = "experiment_result";

    private final AtlasExperimentRepository experiments;
    private final ExperimentResultService results;

    @Override
    public Set<String> kinds() {
        return Set.of(KIND);
    }

    @Override
    public AtlasBlockResult resolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        UUID id = request.uuid("experimentId").orElse(null);
        if (id == null) {
            return AtlasBlockResult.refused("experimentId is missing");
        }
        return experiments.findByIdAndCreatedByAndDeletedFalse(id, owner).map(e -> {
            ExperimentResultService.Computed c = results.compute(owner, e);
            AtlasResponse view = results.view(c);
            return AtlasBlockResult.of(view.getBlocks().getFirst(), view.getEvidence(), results.digest(c));
        }).orElseGet(() -> AtlasBlockResult.refused("no such experiment"));
    }
}
