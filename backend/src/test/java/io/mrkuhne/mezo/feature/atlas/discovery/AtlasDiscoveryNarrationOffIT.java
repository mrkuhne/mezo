package io.mrkuhne.mezo.feature.atlas.discovery;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasDiscoveryDetail;
import io.mrkuhne.mezo.feature.atlas.discovery.service.DiscoveryNarrator;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/** With the narration switch off the model is never asked, and the template is the statement. */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.feature.atlas-narration.enabled=false")
class AtlasDiscoveryNarrationOffIT extends AtlasW4Support {

    @Autowired private FakeCompanionLlm model;

    @AfterEach
    void clearScripts() {
        model.clearAtlasScripts();
    }

    @Test
    void testDetail_shouldMakeNoModelCall_whenNarrationIsOff() {
        var owner = ownerId();
        seedStrongPair(owner, 30);
        PatternEntity row = stepsToHr(owner, PatternEntity.STATUS_MONITORING, 42, 14);
        model.scriptAtlas(DiscoveryNarrator.PROMPT_MARKER, "Valami teljesen más (r = -0,98, 30 nap).");

        AtlasDiscoveryDetail detail = getForBody("/api/atlas/discoveries/" + row.getId(), ownerAuthHeaders(), HttpStatus.OK,
            AtlasDiscoveryDetail.class);

        assertThat(model.atlasScriptCalls(DiscoveryNarrator.PROMPT_MARKER)).isZero();
        assertThat(detail.getDiscovery().getStatement()).containsIgnoringCase("együtt jár");
    }
}
