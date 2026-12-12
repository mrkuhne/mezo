package io.mrkuhne.mezo.feature.atlas.twin;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasTwin;
import io.mrkuhne.mezo.api.dto.AtlasTwinNode;
import io.mrkuhne.mezo.api.dto.AtlasTwinNodeDetail;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.ExperimentPopulator;
import io.mrkuhne.mezo.support.populator.GraphPopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import io.mrkuhne.mezo.support.populator.PatternPopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;

/** Shared seeding and HTTP helpers of the digital-twin integration tests. */
abstract class AtlasTwinITBase extends ApiIntegrationTest {

    @Autowired protected AppUserRepository appUserRepository;
    @Autowired protected OwnerProperties ownerProperties;
    @Autowired protected OwnerToday ownerToday;
    @Autowired protected KnowledgeFactPopulator facts;
    @Autowired protected KnowledgeFactRepository factRepository;
    @Autowired protected PatternPopulator patterns;
    @Autowired protected MemoryItemPopulator memories;
    @Autowired protected PersonPopulator people;
    @Autowired protected ExperimentPopulator experiments;
    @Autowired protected GraphPopulator graph;
    @Autowired protected SleepLogPopulator sleep;

    protected UUID ownerId() {
        return appUserRepository.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
    }

    protected AtlasTwin twin(HttpHeaders headers, String query) {
        return getForBody("/api/atlas/twin" + (query == null || query.isEmpty() ? "" : "?" + query), headers, HttpStatus.OK, AtlasTwin.class);
    }

    protected static AtlasTwinNode node(AtlasTwin twin, String id) {
        return twin.getNodes().stream().filter(n -> id.equals(n.getId())).findFirst().orElse(null);
    }

    /** {@code kind:local} to the node endpoint path. */
    protected static String path(String nodeId) {
        int colon = nodeId.indexOf(':');
        return "/api/atlas/twin/nodes/" + nodeId.substring(0, colon) + "/" + nodeId.substring(colon + 1);
    }

    protected AtlasTwinNodeDetail detail(HttpHeaders headers, String nodeId) {
        return getForBody(path(nodeId), headers, HttpStatus.OK, AtlasTwinNodeDetail.class);
    }

    protected AtlasTwinNode post(HttpHeaders headers, String nodeId, String action, Object body, HttpStatus expected) {
        if (expected != HttpStatus.OK) {
            exchangeForBody(HttpMethod.POST, path(nodeId) + "/" + action, body, headers, expected, String.class);
            return null;
        }
        return exchangeForBody(HttpMethod.POST, path(nodeId) + "/" + action, body, headers, expected, AtlasTwinNode.class);
    }

    /** A manual fact the owner stated, muted by him when {@code mutedBy} is given. */
    protected KnowledgeFactEntity fact(String text, String category, String source, String mutedBy) {
        KnowledgeFactEntity fact = facts.fact(ownerId(), text, category, 2, true, source);
        if (mutedBy != null) {
            fact.mute(mutedBy, Instant.now());
            fact = factRepository.saveAndFlush(fact);
        }
        return fact;
    }

    /** Twelve days of sleep so the owner's own baseline has something to say. */
    protected void seedSleep(UUID owner) {
        for (int i = 1; i <= 12; i++) {
            sleep.createSleepLog(owner, ownerToday.today().minusDays(i), new BigDecimal("7." + (i % 5)), 3 + i % 3);
        }
    }
}
