package io.mrkuhne.mezo.feature.atlas.experiment.controller;

import io.mrkuhne.mezo.api.controller.AtlasExperimentApi;
import io.mrkuhne.mezo.api.dto.AtlasExperiment;
import io.mrkuhne.mezo.api.dto.AtlasExperimentAbortRequest;
import io.mrkuhne.mezo.api.dto.AtlasExperimentDecisionRequest;
import io.mrkuhne.mezo.api.dto.AtlasExperimentDecisionResponse;
import io.mrkuhne.mezo.api.dto.AtlasExperimentDraft;
import io.mrkuhne.mezo.api.dto.AtlasExperimentDraftRequest;
import io.mrkuhne.mezo.api.dto.AtlasExperimentList;
import io.mrkuhne.mezo.api.dto.AtlasExperimentObservationRequest;
import io.mrkuhne.mezo.api.dto.AtlasExperimentResultView;
import io.mrkuhne.mezo.api.dto.AtlasExperimentTextRequest;
import io.mrkuhne.mezo.feature.atlas.experiment.service.ExperimentDraftService;
import io.mrkuhne.mezo.feature.atlas.experiment.service.ExperimentLifecycleService;
import io.mrkuhne.mezo.feature.atlas.experiment.service.ExperimentTextParser;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.time.LocalDate;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.RestController;

/** /api/atlas/experiments (mezo-r36n9.420, W4) — mappings come from the generated {@link AtlasExperimentApi}. */
@RestController
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_EXPERIMENT_SWITCH, FeaturesConfiguration.COMPANION_SWITCH},
    havingValue = "true")
public class ExperimentController implements AtlasExperimentApi {

    private final ExperimentDraftService drafts;
    private final ExperimentTextParser parser;
    private final ExperimentLifecycleService lifecycle;
    private final CurrentUserId currentUserId;

    @Override
    public AtlasExperimentDraft draftAtlasExperiment(AtlasExperimentDraftRequest request) {
        return drafts.prepare(currentUserId.get(), ExperimentDraftService.specOf(request)).draft();
    }

    @Override
    public AtlasExperimentDraft draftAtlasExperimentFromText(AtlasExperimentTextRequest request) {
        UUID owner = currentUserId.get();
        return drafts.prepare(owner, parser.parse(owner, request.getText())).draft();
    }

    @Override
    public AtlasExperimentList listAtlasExperiments(String status) {
        return lifecycle.list(currentUserId.get(), status);
    }

    @Override
    public AtlasExperiment startAtlasExperiment(AtlasExperimentDraftRequest request) {
        return lifecycle.start(currentUserId.get(), ExperimentDraftService.specOf(request));
    }

    @Override
    public AtlasExperiment getAtlasExperiment(UUID id) {
        return lifecycle.get(currentUserId.get(), id);
    }

    @Override
    public AtlasExperiment putAtlasExperimentObservation(UUID id, LocalDate date, AtlasExperimentObservationRequest request) {
        return lifecycle.observe(currentUserId.get(), id, date, Boolean.TRUE.equals(request.getFollowed()), request.getNote());
    }

    @Override
    public AtlasExperiment abortAtlasExperiment(UUID id, AtlasExperimentAbortRequest request) {
        return lifecycle.abort(currentUserId.get(), id, request == null ? null : request.getReason());
    }

    @Override
    public AtlasExperimentResultView getAtlasExperimentResult(UUID id) {
        return lifecycle.result(currentUserId.get(), id);
    }

    @Override
    public AtlasExperimentDecisionResponse decideAtlasExperiment(UUID id, AtlasExperimentDecisionRequest request) {
        return lifecycle.decide(currentUserId.get(), id, request.getDecision(), request.getNote(), request.getExtraDays());
    }
}
