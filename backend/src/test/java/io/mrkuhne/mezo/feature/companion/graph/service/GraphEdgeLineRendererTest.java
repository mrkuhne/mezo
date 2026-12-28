package io.mrkuhne.mezo.feature.companion.graph.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.graph.entity.GraphEdgeEntity;
import java.math.BigDecimal;
import org.junit.jupiter.api.Test;

class GraphEdgeLineRendererTest {

    private static String line(String from, String to, String kind, String weight) {
        return GraphEdgeLineRenderer.renderLine(kind, from, to, new BigDecimal(weight));
    }

    @Test
    void testRenderLine_shouldNameTheRelationAndItsStrength() {
        assertThat(line("Késői evés", "Rossz alvás", GraphEdgeEntity.KIND_TRIGGERS, "0.800"))
                .isEqualTo("Késői evés → kiváltja → Rossz alvás · erős");
        assertThat(line("Rossz alvás", "Gyenge edzés", GraphEdgeEntity.KIND_SUPPORTS, "0.400"))
                .isEqualTo("Rossz alvás → támogatja → Gyenge edzés · közepes");
        assertThat(line("Esti séta", "Rossz alvás", GraphEdgeEntity.KIND_CONFLICTS, "0.100"))
                .isEqualTo("Esti séta → ütközik vele → Rossz alvás · gyenge");
    }

    /** W2.4 review fix: `from PRECEDED_BY to` means the TO-node happened FIRST, so it leads the line. */
    @Test
    void testRenderLine_shouldSwapEndpointsForPrecededBy_soTheLineReadsCauseFirst() {
        assertThat(line("Stressz", "Költözés", GraphEdgeEntity.KIND_PRECEDED_BY, "0.800"))
                .isEqualTo("Költözés → megelőzte → Stressz · erős");
    }
}
