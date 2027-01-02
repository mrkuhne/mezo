package io.mrkuhne.mezo.feature.companion;

import static java.util.concurrent.TimeUnit.SECONDS;
import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;

import io.mrkuhne.mezo.api.dto.KnowledgeFactResponse;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphNodeEntity;
import io.mrkuhne.mezo.feature.companion.graph.repository.GraphNodeRepository;
import io.mrkuhne.mezo.feature.companion.graph.service.GraphPromotionService;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/** mezo-r36n9.485.25: the HTTP answers of „Megint igaz”. Invented examples only. */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {"mezo.companion.atlas.settle-conflicts=true", "mezo.companion.atlas.current-rule=true"})
class SettleConflictsApiIT extends ApiIntegrationTest {

    @Autowired private KnowledgeFactPopulator facts;
    @Autowired private KnowledgeFactRepository repository;
    @Autowired private AppUserRepository users;
    @Autowired private OwnerProperties owner;
    @Autowired private GraphNodeRepository nodes;
    @Autowired private GraphPromotionService promotion;

    private UUID ownerId() {
        return users.findByEmail(owner.ownerEmail()).orElseThrow().getId();
    }

    private UUID ended(String text) {
        KnowledgeFactEntity fact = facts.fact(ownerId(), text, "train", 1);
        fact.setValidFrom(LocalDate.now().minusDays(60));
        fact.setValidTo(LocalDate.now().minusDays(10));
        return repository.saveAndFlush(fact).getId();
    }

    private static String path(UUID id) {
        return "/api/companion/fact/" + id + "/reopen";
    }

    @Test
    void testReopen_shouldReturn401_whenNoToken() {
        postForBody(path(UUID.randomUUID()), null, null, HttpStatus.UNAUTHORIZED, Void.class);
    }

    @Test
    void testReopen_shouldReturnTheCurrentFact() {
        KnowledgeFactResponse reopened = postForBody(path(ended("Vasárnaponként társasozom")), null,
                ownerAuthHeaders(), HttpStatus.OK, KnowledgeFactResponse.class);
        assertThat(reopened.getFactText()).isEqualTo("Vasárnaponként társasozom");
        assertThat(reopened.getValidTo()).isNull();
    }

    @Test
    void testReopen_shouldReturn404_whenThereIsNoSuchFact() {
        postForBody(path(UUID.randomUUID()), null, ownerAuthHeaders(), HttpStatus.NOT_FOUND, String.class);
    }

    @Test
    void testReopen_shouldReturn409_whenACurrentFactSaysTheSame() {
        UUID old = ended("Szerdánként sakkozom");
        facts.fact(ownerId(), "Szerdánként sakkozom", "train", 1);
        assertThat(postForBody(path(old), null, ownerAuthHeaders(), HttpStatus.CONFLICT, String.class))
                .contains("COMPANION_FACT_ALREADY_CURRENT");
    }

    /** The recall reads a fact through its node: it leaves with the fact's end, and „Megint igaz” brings the same one back. */
    @Test
    void testReopen_shouldBringTheFactBackIntoTheRecall() {
        KnowledgeFactEntity fact = facts.fact(ownerId(), "Péntekenként falat mászom", "train", 1);
        promotion.syncFact(ownerId(), fact.getId());
        UUID node = nodes.findAll().stream().filter(n -> fact.getId().equals(n.getSourceId())).findFirst().orElseThrow().getId();
        fact.setValidTo(LocalDate.now().minusDays(10));
        repository.saveAndFlush(fact);
        promotion.syncFact(ownerId(), fact.getId());
        assertThat(nodes.findById(node).orElseThrow().getStatus()).isEqualTo(GraphNodeEntity.STATUS_ARCHIVED);

        postForBody(path(fact.getId()), null, ownerAuthHeaders(), HttpStatus.OK, KnowledgeFactResponse.class);

        await().atMost(10, SECONDS).untilAsserted(() ->
                assertThat(nodes.findById(node).orElseThrow().getStatus()).isEqualTo(GraphNodeEntity.STATUS_ACTIVE));
        assertThat(nodes.findAll().stream().filter(n -> fact.getId().equals(n.getSourceId()))).hasSize(1);
    }
}
