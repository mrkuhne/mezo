package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.FactDecisionRequest;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.service.FactCandidateService;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/** mezo-r36n9.485.25 with {@code settle-conflicts} off: the line, the accept and an ended fact are as they were. */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.supersede-on-correction=true",
    "mezo.companion.atlas.decision-engine=true",
    "mezo.companion.atlas.change-history=true"
})
class SettleConflictsOffIT extends AbstractIntegrationTest {

    @Autowired private FactCandidateService candidates;
    @Autowired private KnowledgeFactService facts;
    @Autowired private LearnedFactRepository learnedFactRepository;
    @Autowired private KnowledgeFactRepository factRepository;
    @Autowired private DatabasePopulator users;
    @Autowired private KnowledgeFactPopulator knowledgeFacts;
    @Autowired private OwnerToday ownerToday;

    @Test
    void testOff_shouldKeepTheOldLine_andTheAcceptedSentenceStandsBeside() {
        UUID user = users.populateUser("settle-off@test.local");
        KnowledgeFactEntity old = knowledgeFacts.fact(user, "Hetente háromszor úszom", "train", 1);
        LearnedFactEntity c = new LearnedFactEntity();
        c.setCreatedBy(user);
        c.setCandidateText("Hetente ötször úszom");
        c.setCategory("train");
        c.setSource(LearnedFactEntity.SOURCE_CHAT);
        c.setDecision("REQUEST_CONFIRMATION");
        c.setTargetFactId(old.getId());
        learnedFactRepository.saveAndFlush(c);
        assertThat(candidates.listPending(user)).singleElement().satisfies(r -> {
            assertThat(r.getRelationLine()).isEqualTo("Ehhez kapcsolódik: Hetente háromszor úszom");
            assertThat(r.getReplacesText()).isNull();
            assertThat(r.getCanKeepBoth()).isNull();
        });

        FactDecisionRequest accept = new FactDecisionRequest();
        accept.setDecision(FactDecisionRequest.DecisionEnum.ACCEPT);
        candidates.decide(user, c.getId(), accept);

        assertThat(factRepository.findById(old.getId()).orElseThrow().getSupersededBy()).isNull();
        assertThat(facts.list(user)).hasSize(2);
    }

    @Test
    void testOff_shouldNotReopenAnEndedFact() {
        UUID user = users.populateUser("settle-off-reopen@test.local");
        KnowledgeFactEntity fact = knowledgeFacts.fact(user, "Hetente háromszor úszom", "train", 1);
        fact.setValidTo(ownerToday.today().minusDays(3));
        factRepository.saveAndFlush(fact);

        assertThat(facts.list(user)).singleElement().satisfies(f -> assertThat(f.getCanReopen()).isNull());
        assertThatThrownBy(() -> facts.reopen(user, fact.getId())).isInstanceOf(SystemRuntimeErrorException.class);
        assertThat(factRepository.findById(fact.getId()).orElseThrow().getValidTo()).isNotNull();
    }
}
