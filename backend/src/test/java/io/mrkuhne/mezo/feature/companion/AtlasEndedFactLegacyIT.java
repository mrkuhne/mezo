package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.FactDecisionRequest;
import io.mrkuhne.mezo.feature.companion.AtlasDecisionEngineIT.ScriptedLlm;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.service.CurrentFactRule;
import io.mrkuhne.mezo.feature.companion.service.FactCandidateService;
import io.mrkuhne.mezo.feature.companion.service.FactExtractionService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/** Atlas memória B6 (mezo-r36n9.485.23), the legacy write (decision engine off): an ended fact is not reinforced. */
@ActiveProfiles("companion-fake")
@Import(AtlasDecisionEngineIT.Configuration.class)
@TestPropertySource(properties = {
    "mezo.companion.atlas.decision-engine=false",
    "mezo.companion.atlas.auto-learn=false"
})
class AtlasEndedFactLegacyIT extends AbstractIntegrationTest {

    @Autowired private FactExtractionService extraction;
    @Autowired private FactCandidateService candidates;
    @Autowired private LearnedFactRepository learnedFactRepository;
    @Autowired private KnowledgeFactRepository factRepository;
    @Autowired private DatabasePopulator users;
    @Autowired private KnowledgeFactPopulator knowledgeFacts;
    @Autowired private ScriptedLlm llm;

    @BeforeEach
    void reset() {
        llm.reset();
    }

    private void say(UUID user, String fact) {
        llm.answer.set("[{\"fact\":\"" + fact + "\",\"category\":\"train\",\"owner\":\"mocor\"}]");
        extraction.extractFromTurn(user, null, fact + ".", "Rendben.");
    }

    @Test
    void testLegacyWrite_shouldNotReinforceAnEndedFact_butProposeItAnew() {
        UUID user = users.populateUser("atlas-b6-legacy-ended@test.local");
        KnowledgeFactEntity ended = knowledgeFacts.fact(user, "Jógázni járok", "train", 2);
        ended.setValidFrom(LocalDate.now().minusDays(60));
        ended.setValidTo(LocalDate.now().minusDays(10));
        factRepository.saveAndFlush(ended);

        say(user, "Jógázni járok");
        say(user, "Jógázni járok"); // a second restatement stays one proposal (a pending twin dedupes)

        assertThat(factRepository.findById(ended.getId()).orElseThrow().getReinforcementCount()).isEqualTo(2);
        var proposals = learnedFactRepository.findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(user);
        assertThat(proposals).as("the second restatement adds no second proposal").hasSize(1);
        LearnedFactEntity proposal = proposals.getFirst();
        FactDecisionRequest accept = new FactDecisionRequest();
        accept.setDecision(FactDecisionRequest.DecisionEnum.ACCEPT);
        candidates.decide(user, proposal.getId(), accept);
        assertThat(factRepository.findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(user)
                .stream().filter(f -> CurrentFactRule.isCurrent(f, LocalDate.now()))).singleElement()
                .satisfies(f -> assertThat(f.getFactText()).isEqualTo("Jógázni járok"));
    }

    @Test
    void testLegacyWrite_shouldStillReinforceAMutedFact() {
        UUID user = users.populateUser("atlas-b6-legacy-muted@test.local");
        KnowledgeFactEntity muted = knowledgeFacts.fact(user, "Jógázni járok", "train", 0);
        muted.mute(KnowledgeFactEntity.MUTED_USER, Instant.now());
        factRepository.saveAndFlush(muted);

        say(user, "Jógázni járok");

        assertThat(factRepository.findById(muted.getId()).orElseThrow().getReinforcementCount()).isEqualTo(1);
    }
}
