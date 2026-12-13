package io.mrkuhne.mezo.feature.atlas.twin;

import static org.assertj.core.api.Assertions.assertThat;

import com.fasterxml.jackson.databind.DeserializationFeature;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.datatype.jsr310.JavaTimeModule;
import io.mrkuhne.mezo.api.dto.AtlasTwin;
import io.mrkuhne.mezo.api.dto.AtlasTwinCategorySummary;
import io.mrkuhne.mezo.api.dto.AtlasTwinDataUse;
import io.mrkuhne.mezo.api.dto.AtlasTwinNode;
import io.mrkuhne.mezo.api.dto.AtlasTwinNodeDetail;
import java.io.File;
import java.io.IOException;
import java.util.HashSet;
import java.util.Set;
import org.junit.jupiter.api.Test;

/** The mock fixtures the iOS lead builds against must deserialise strictly into the generated DTOs. */
class AtlasTwinFixturesTest {

    private static final File DIR = new File("../api/fixtures/atlas/twin");
    private final ObjectMapper mapper = new ObjectMapper().registerModule(new JavaTimeModule())
        .configure(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES, true)
        .configure(DeserializationFeature.FAIL_ON_NULL_FOR_PRIMITIVES, true);

    private <T> T read(String name, Class<T> type) throws IOException {
        return mapper.readValue(new File(DIR, name), type);
    }

    private static void assertCoherent(AtlasTwin twin) {
        Set<String> ids = new HashSet<>();
        twin.getNodes().forEach(n -> {
            assertThat(TwinCategory.ALL).contains(n.getCategory());
            assertThat(n.getId()).startsWith(n.getKind() + ":");
            assertThat(ids.add(n.getId())).isTrue();
        });
        twin.getEdges().forEach(e -> assertThat(ids).contains(e.getFromId(), e.getToId()));
        assertThat(twin.getSummary()).extracting(AtlasTwinCategorySummary::getCategory).containsExactlyElementsOf(TwinCategory.ALL);
    }

    @Test
    void testOverview_shouldDeserialize_andCoverEveryCategory() throws IOException {
        AtlasTwin twin = read("twin-overview.json", AtlasTwin.class);

        assertCoherent(twin);
        assertThat(twin.getNodes()).extracting(AtlasTwinNode::getCategory).containsExactlyInAnyOrderElementsOf(TwinCategory.ALL);
        assertThat(twin.getTotal()).isEqualTo(twin.getNodes().size());
    }

    @Test
    void testWithheld_shouldDeserialize_andNameTheDomain() throws IOException {
        AtlasTwin twin = read("twin-domain-withheld.json", AtlasTwin.class);

        assertCoherent(twin);
        assertThat(twin.getSummary()).filteredOn(AtlasTwinCategorySummary::getWithheld).isNotEmpty()
            .allSatisfy(s -> assertThat(s.getWithheldDomains()).containsExactly("sleep"));
    }

    @Test
    void testNodeDetails_shouldDeserialize() throws IOException {
        assertThat(read("node-detail-hypothesis.json", AtlasTwinNodeDetail.class).getNode().getCategory()).isEqualTo("hypothesis");
        AtlasTwinNodeDetail measured = read("node-detail-measured.json", AtlasTwinNodeDetail.class);
        assertThat(measured.getNode().getCategory()).isEqualTo("measured");
        assertThat(measured.getUsage().getTotal()).isEqualTo(2);
        AtlasTwinNodeDetail retired = read("node-detail-retired.json", AtlasTwinNodeDetail.class);
        assertThat(retired.getNode().getRetiredReason()).isNotBlank();
        assertThat(retired.getNode().getAllowedActions()).isEmpty();
    }

    @Test
    void testDataUse_shouldDeserialize() throws IOException {
        assertThat(read("data-use.json", AtlasTwinDataUse.class).getDomains()).hasSize(11);
    }
}
