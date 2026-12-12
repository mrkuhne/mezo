package io.mrkuhne.mezo.feature.atlas.safety.controller;

import io.mrkuhne.mezo.api.controller.AtlasSafetyApi;
import io.mrkuhne.mezo.api.dto.AtlasSafetyCheck;
import io.mrkuhne.mezo.api.dto.AtlasSafetyCheckRequest;
import io.mrkuhne.mezo.feature.atlas.safety.service.HealthSafetyGuard;
import io.mrkuhne.mezo.feature.atlas.safety.service.SafetyReasons;
import io.mrkuhne.mezo.feature.atlas.safety.service.SafetyVerdict;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.util.ArrayList;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.RestController;

/** POST /api/atlas/safety/check (mezo-r36n9.420): the guard for a manual entry, read-only. */
@RestController
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_SAFETY_GUARD_SWITCH, havingValue = "true")
public class AtlasSafetyController implements AtlasSafetyApi {

    private final HealthSafetyGuard guard;
    private final SafetyReasons reasons;
    private final CurrentUserId currentUserId;

    @Override
    public AtlasSafetyCheck checkAtlasSafety(AtlasSafetyCheckRequest request) {
        SafetyVerdict verdict = guard.evaluate(currentUserId.get(), request.getActionType(), request.getPayload());
        return AtlasSafetyCheck.builder().allowed(verdict.allowed()).confirmationRequired(verdict.confirmationRequired())
            .reasons(new ArrayList<>(verdict.findings().stream().map(reasons::of).toList())).build();
    }
}
