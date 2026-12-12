package io.mrkuhne.mezo.feature.atlas.chain;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasResponse;
import io.mrkuhne.mezo.api.dto.AtlasTwin;
import io.mrkuhne.mezo.api.dto.AtlasViewBlockRequest;
import io.mrkuhne.mezo.api.dto.AtlasViewRequest;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;

/**
 * Brief §20 "Digital Twin → Generative UI": an item the twin lists is shown as a typed answer block with the SAME id as
 * its evidence reference, and the twin's privacy rules hold in the view too (someone else's item, a switched-off data
 * domain). No model is involved anywhere on this path.
 */
class AtlasChainTwinToViewIT extends ApiIntegrationTest {

    @Autowired private AppUserRepository appUserRepository;
    @Autowired private OwnerProperties ownerProperties;
    @Autowired private KnowledgeFactPopulator facts;
    @Autowired private AtlasDataUseService dataUse;

    private UUID ownerId() {
        return appUserRepository.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
    }

    private static AtlasViewRequest twinNode(String kind, String id) {
        return AtlasViewRequest.builder().blocks(new ArrayList<>(List.of(
            AtlasViewBlockRequest.builder().kind("twin_node").params(Map.of("kind", kind, "id", id)).build()))).build();
    }

    @Test
    void testView_shouldShowATwinNodeAsAnInsight_withTheSameEvidenceId() {
        KnowledgeFactEntity fact = facts.fact(ownerId(), "Reggel edzek a legszívesebben.", "train", 2, true, "manual");
        String nodeId = "fact:" + fact.getId();

        AtlasTwin twin = getForBody("/api/atlas/twin", ownerAuthHeaders(), HttpStatus.OK, AtlasTwin.class);
        assertThat(twin.getNodes()).anySatisfy(n -> assertThat(n.getId()).isEqualTo(nodeId));

        AtlasResponse view = postForBody("/api/atlas/views", twinNode("fact", fact.getId().toString()), ownerAuthHeaders(),
            HttpStatus.OK, AtlasResponse.class);

        assertThat(view.getBlocks()).singleElement().satisfies(b -> {
            assertThat(b.getType()).isEqualTo("insight");
            assertThat(b.getFallbackText()).contains("Reggel edzek a legszívesebben.");
            assertThat(b.getPayload()).containsEntry("basis", "stated");
        });
        AtlasBlock block = view.getBlocks().getFirst();
        assertThat(block.getEvidenceRefs()).contains(nodeId);
        assertThat(view.getEvidence()).extracting(AtlasEvidenceRef::getId).contains(nodeId);
    }

    @Test
    void testView_shouldRefuseTheNode_whenItIsSomeoneElsesOrItsDomainIsSwitchedOff() {
        KnowledgeFactEntity fact = facts.fact(ownerId(), "Heti négyszer edzek.", "train", 2, true, "manual");

        RegisteredUser other = registerUser("chain-twin-other");
        AtlasResponse foreign = postForBody("/api/atlas/views", twinNode("fact", fact.getId().toString()), other.headers(),
            HttpStatus.OK, AtlasResponse.class);
        assertThat(foreign.getBlocks()).isEmpty();
        assertThat(String.valueOf(foreign.getNarrative())).doesNotContain("Heti négyszer");

        dataUse.set(ownerId(), Map.of("training", false));
        try {
            AtlasResponse withheld = postForBody("/api/atlas/views", twinNode("fact", fact.getId().toString()),
                ownerAuthHeaders(), HttpStatus.OK, AtlasResponse.class);
            assertThat(withheld.getBlocks()).isEmpty();
            assertThat(String.valueOf(withheld.getNarrative())).doesNotContain("Heti négyszer");
        } finally {
            dataUse.set(ownerId(), Map.of("training", true));
        }
    }
}
