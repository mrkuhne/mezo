package io.mrkuhne.mezo.feature.atlas.vision.controller;

import io.mrkuhne.mezo.api.controller.AtlasMovementApi;
import io.mrkuhne.mezo.api.dto.AtlasMovementAnalysis;
import io.mrkuhne.mezo.feature.atlas.vision.service.MovementAnalysisService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

/** /api/atlas/movement-analyses (mezo-r36n9.420, W6) — mappings come from the generated {@link AtlasMovementApi}. */
@RestController
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_MOVEMENT_SWITCH, havingValue = "true")
public class AtlasMovementController implements AtlasMovementApi {

    private final MovementAnalysisService service;
    private final CurrentUserId currentUserId;

    @Override
    public AtlasMovementAnalysis createAtlasMovementAnalysis(List<MultipartFile> frames, String exercise, String frameTimesMs,
                                                             String view, Boolean consent) {
        return service.analyze(currentUserId.get(), frames, exercise, frameTimesMs, view, consent);
    }
}
