package io.mrkuhne.mezo.feature.atlas.view;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasResponse;
import io.mrkuhne.mezo.api.dto.AtlasViewBlockRequest;
import io.mrkuhne.mezo.api.dto.AtlasViewRequest;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.TestPropertySource;

/** With the old habit feature switched off the application still starts and the typed answers still work. */
@TestPropertySource(properties = "mezo.feature.habit.enabled=false")
class AtlasViewHabitOffIT extends ApiIntegrationTest {

    @Test
    void testCreateView_shouldAnswer200_whenTheHabitSwitchIsOff() {
        var request = AtlasViewRequest.builder().blocks(new ArrayList<>(List.of(
            AtlasViewBlockRequest.builder().kind("daily_summary").params(Map.of()).build(),
            AtlasViewBlockRequest.builder().kind("routine_progress").params(Map.of()).build()))).build();

        AtlasResponse r = postForBody("/api/atlas/views", request, ownerAuthHeaders(), HttpStatus.OK, AtlasResponse.class);

        assertThat(r.getBlocks()).extracting(b -> b.getType()).contains("daily_summary");
    }
}
