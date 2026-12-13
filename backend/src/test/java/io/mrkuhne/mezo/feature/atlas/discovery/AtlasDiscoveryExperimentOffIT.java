package io.mrkuhne.mezo.feature.atlas.discovery;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasDiscoveryList;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.TestPropertySource;

/** With the experiment switch off alone the application still starts, discoveries still list, and no draft is offered. */
@TestPropertySource(properties = "mezo.feature.atlas-experiment.enabled=false")
class AtlasDiscoveryExperimentOffIT extends AtlasW4Support {

    @Test
    void testDiscoveries_shouldStartAndList_andRefuseTheExperimentDraft_whenExperimentsAreOff() {
        var auth = ownerAuthHeaders();
        var owner = ownerId();
        seedStrongPair(owner, 30);
        PatternEntity row = stepsToHr(owner, PatternEntity.STATUS_MONITORING, 42, 14);

        var list = getForBody("/api/atlas/discoveries", auth, HttpStatus.OK, AtlasDiscoveryList.class);
        assertThat(list.getDiscoveries()).hasSize(1);

        postForBody("/api/atlas/discoveries/" + row.getId() + "/experiment-draft", null, auth, HttpStatus.CONFLICT, String.class);
    }
}
