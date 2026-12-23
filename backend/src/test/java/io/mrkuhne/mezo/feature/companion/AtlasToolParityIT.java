package io.mrkuhne.mezo.feature.companion;

import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.FactDecisionRequest;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.PersonalRecordQuery;
import io.mrkuhne.mezo.feature.companion.repository.PersonalRecordSource;
import io.mrkuhne.mezo.feature.companion.service.FactCandidateService;
import io.mrkuhne.mezo.feature.companion.service.FactExtractionService;
import io.mrkuhne.mezo.feature.companion.service.ForgetService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.companion.service.PersonalRecordService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import java.time.Instant;
import java.util.UUID;
import java.util.stream.Collectors;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 1.4 (mezo-r36n9.485.4, switch {@code tool-parity}, F19): the personal-record tool sees what the prompt sees.
 * A muted fact, an undecided or rejected proposal, and an accepted proposal whose fact was since forgotten never come
 * back through the tool; the pre-1.4 read (parity off) still returns them. Invented facts only.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.companion.atlas.tool-parity=true")
class AtlasToolParityIT extends AbstractIntegrationTest {

    @Autowired private FactExtractionService extraction;
    @Autowired private FactCandidateService candidates;
    @Autowired private ForgetService forget;
    @Autowired private PersonalRecordService records;
    @Autowired private PersonalRecordQuery query;
    @Autowired private KnowledgeFactRepository factRepository;
    @Autowired private LearnedFactRepository learnedFactRepository;
    @Autowired private KnowledgeFactPopulator factPopulator;
    @Autowired private DatabasePopulator users;
    @Autowired private OwnerToday ownerToday;
    @Autowired private io.mrkuhne.mezo.feature.companion.repository.MemoryForgetVetoRepository vetoRepository;
    @Autowired private io.mrkuhne.mezo.support.populator.GraphPopulator graphs;
    @Autowired private io.mrkuhne.mezo.support.populator.PatternPopulator patterns;
    @Autowired private io.mrkuhne.mezo.support.populator.PatternEventPopulator patternEvents;
    @Autowired private io.mrkuhne.mezo.support.populator.AiConversationPopulator conversations;
    @Autowired private io.mrkuhne.mezo.support.populator.AiMessagePopulator messages;
    @Autowired private org.springframework.jdbc.core.JdbcTemplate jdbc;
    private Instant seededAt;

    private UUID user;

    @BeforeEach
    void seed() {
        seededAt = Instant.now().minusSeconds(1);
        user = users.populateUser("atlas-14-parity-" + UUID.randomUUID().toString().substring(0, 8) + "@test.local");
        KnowledgeFactEntity muted = factPopulator.fact(user, "Például Kvarcmuted teát iszom", "fuel", 1);
        muted.mute("user", Instant.now());
        factRepository.save(muted);
        factPopulator.fact(user, "Például Kvarclive kerámiázom", "life", 1);

        decide(propose("Például Kvarcaccepted úszom reggelente"), FactDecisionRequest.DecisionEnum.ACCEPT);
        decide(propose("Például Kvarcrejected futok"), FactDecisionRequest.DecisionEnum.REJECT);
        propose("Például Kvarcpending jógázom");
        LearnedFactEntity forgotten = propose("Például Kvarcforgotten biciklizem");
        decide(forgotten, FactDecisionRequest.DecisionEnum.ACCEPT);
        forget.forgetFact(user, learnedFactRepository.findById(forgotten.getId()).orElseThrow().getPromotedFactId());
    }

    @Test
    void testKnowledgeFactTool_shouldHideMutedFacts_whenToolParityIsOn() {
        String read = records.read(user, "knowledge_fact", null, null, null, null, null, 0, 0, OpenAreas.ALL);
        assertThat(read).contains("Kvarclive", "Kvarcaccepted").doesNotContain("Kvarcmuted", "Kvarcforgotten");
        assertThat(oldRead("knowledge_fact")).contains("Kvarcmuted");
    }

    @Test
    void testLearnedFactTool_shouldReturnOnlyAcceptedVisibleProposals_whenToolParityIsOn() {
        String read = records.read(user, "learned_fact", null, null, null, null, null, 0, 0, OpenAreas.ALL);
        assertThat(read).contains("Kvarcaccepted")
                .doesNotContain("Kvarcrejected", "Kvarcpending", "Kvarcforgotten");
        // the pre-1.4 read: undecided and rejected proposals were readable (F19)
        assertThat(oldRead("learned_fact")).contains("Kvarcrejected", "Kvarcpending");
    }

    @Test
    void testLearnedFactTool_shouldHideAProposalByIdToo_whenItWasRejected() {
        UUID rejected = learnedFactRepository.findAll().stream()
                .filter(l -> user.equals(l.getCreatedBy()) && l.getCandidateText().contains("Kvarcrejected"))
                .findFirst().orElseThrow().getId();
        assertThat(records.read(user, "learned_fact", rejected.toString(), null, null, null, null, 0, 0, OpenAreas.ALL))
                .doesNotContain("Kvarcrejected");
    }

    @Test
    void testNewestForgetAt_shouldBeTheForgetJustMade_andNullForAnOwnerWhoNeverForgot() {
        assertThat(vetoRepository.newestForgetAt(user)).isAfter(seededAt);
        assertThat(vetoRepository.newestForgetAt(users.populateUser(
                "atlas-14-noforget-" + UUID.randomUUID().toString().substring(0, 8) + "@test.local"))).isNull();
    }

    /** Atlas memória review A2: a forgotten / muted fact leaves no text in the graph, pattern and chat-message reads. */
    @Test
    void testTool_shouldNotReturnForgottenOrMutedText_fromNodePatternEventAndMessageReads() {
        var node = graphs.createNodeWithStatus(user, "PREFERENCE", "Kvarcnodeactive kerámia", "active");
        var archived = graphs.createNodeWithStatus(user, "PREFERENCE", "Kvarcnodearchived biciklizés", "archived");
        graphs.createEdge(user, node.getId(), archived.getId(), "RELATES_TO");
        var forgottenPattern = patterns.statistical(user, "pair-forgotten-" + UUID.randomUUID(), "forgotten");
        forgottenPattern.setTitle("Kvarcpatternforgotten alvás");
        patterns.save(forgottenPattern);
        patternEvents.observation(user, forgottenPattern.getId(), "Kvarceventforgotten megfigyelés", java.util.List.of(), true, Instant.now());
        var livePattern = patterns.statistical(user, "pair-live-" + UUID.randomUUID(), "proposed");
        livePattern.setTitle("Kvarcpatternlive futás");
        patterns.save(livePattern);
        var conversation = conversations.conversation(user);
        var reply = messages.message(conversation, io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity.ROLE_ASSISTANT,
                "Kvarcmessagelive válasz");
        jdbc.update("update ai_message set recalled_memories = ?::jsonb where id = ?",
                "{\"items\":[{\"kind\":\"knowledge_fact\",\"gist\":\"Kvarcrecalled biciklizem\"}]}", reply.getId());

        String nodes = records.read(user, "knowledge_node", null, null, null, null, null, 0, 0, OpenAreas.ALL);
        String edges = records.read(user, "knowledge_edge", null, null, null, null, null, 0, 0, OpenAreas.ALL);
        String patternRead = records.read(user, "pattern", null, null, null, null, null, 0, 0, OpenAreas.ALL);
        String events = records.read(user, "pattern_event", null, null, null, null, null, 0, 0, OpenAreas.ALL);
        String messageRead = records.read(user, "ai_message", null, null, null, null, null, 0, 0, OpenAreas.ALL);

        assertThat(nodes).contains("Kvarcnodeactive").doesNotContain("Kvarcnodearchived");
        assertThat(edges).doesNotContain(archived.getId().toString());
        assertThat(patternRead).contains("Kvarcpatternlive").doesNotContain("Kvarcpatternforgotten");
        assertThat(events).doesNotContain("Kvarceventforgotten");
        assertThat(messageRead).contains("Kvarcmessagelive").doesNotContain("Kvarcrecalled");
    }

    private String oldRead(String source) {
        return query.read(user, PersonalRecordSource.named(source), null, null, null, null, null, 0, 50,
                        ownerToday.today(), false).stream().map(PersonalRecordQuery.Row::content)
                .collect(Collectors.joining("\n"));
    }

    private LearnedFactEntity propose(String fact) {
        extraction.extractFromTurn(user, null, "Mesélek magamról. [fake-facts:[{\"fact\":\"" + fact
                + "\",\"category\":\"life\"}]]", "Értem.");
        return learnedFactRepository.findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(user)
                .stream().filter(l -> l.getCandidateText().equals(fact)).findFirst().orElseThrow();
    }

    private void decide(LearnedFactEntity candidate, FactDecisionRequest.DecisionEnum decision) {
        FactDecisionRequest request = new FactDecisionRequest();
        request.setDecision(decision);
        candidates.decide(user, candidate.getId(), request);
    }
}
