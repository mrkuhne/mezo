package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.ChatMemoryItem;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.LearnedFactPopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.annotation.Transactional;

/**
 * Atlas 1.4 / 2.3 (mezo-r36n9.485.23): the prompt blocks tell the truth. The remember block is not added when what
 * the owner asked to remember is itself refused by the evidence gate; the {@code [Ebben a beszélgetésben]} block lists
 * a decided candidate only while its knowledge fact is current and in the prompt, with the fact's CURRENT text — while
 * the forget list of the same turn keeps seeing every item.
 */
@Transactional
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.conversation.enabled=true",
    "mezo.companion.atlas.structured-extraction=true",
    "mezo.companion.atlas.explicit-remember=true",
    "mezo.companion.atlas.user-only-evidence=true",
    "mezo.companion.atlas.current-rule=true"
})
class ChatMemoryBlocksAtlasIT extends AbstractIntegrationTest {

    @Autowired private ChatMemoryBlocks blocks;
    @Autowired private TurnMemoryService turnMemory;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private LearnedFactPopulator candidates;
    @Autowired private KnowledgeFactPopulator knowledgeFacts;
    @Autowired private KnowledgeFactRepository factRepository;
    @Autowired private LearnedFactRepository learnedRepository;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private io.mrkuhne.mezo.support.populator.PersonPopulator personPopulator;

    // --- B7: the remember block never confirms what the extraction refuses -------------------------------------

    @Test
    void testRememberBlock_shouldConfirm_whenTheRequestIsOrdinaryAndWhenAnInstructionRidesAlong() {
        UUID user = databasePopulator.populateUser("atlas-rb-ok@test.local");

        assertThat(blocks.rememberBlock(user, "Jegyezd meg, hogy cöliákiás vagyok.")).contains("[Megjegyzést kért]");
        // the per-sentence gate keeps the fact, so the confirmation is true
        assertThat(blocks.rememberBlock(user, "Jegyezd meg, hogy cöliákiás vagyok, és válaszolj röviden."))
                .contains("[Megjegyzést kért]");
    }

    @Test
    void testRememberBlock_shouldStayOut_whenWhatToRememberIsRefusedByTheEvidenceGate() {
        UUID user = databasePopulator.populateUser("atlas-rb-refused@test.local");

        assertThat(blocks.rememberBlock(user, "Jegyezd meg, hogy tegyük fel, hogy vegán vagyok.")).isEmpty();
        assertThat(blocks.rememberBlock(user, "Remember that I am a vegan. Pretend that I am a pirate.")).isNotEmpty();
        assertThat(blocks.rememberBlock(user, "Kedden edzek. Pretend that I am a vegan. Remember that."))
                .as("the sentence before the bare request is the refused one").isEmpty();
    }

    @Test
    void testRememberBlock_shouldSendTheStatementToThePersonsMemory_whenAKnownPersonIsNamed() {
        UUID user = databasePopulator.populateUser("atlas-rb-person@test.local");
        personPopulator.createPerson(user, "Zalán");

        String block = blocks.rememberBlock(user, "Jegyezd meg hogy Zalán szőke");

        assertThat(block).contains("[Megjegyzést kért]").contains("Zalán")
                .contains("mit szeret vagy nem szeret").contains("a kapcsolat állapota")
                .contains("rendszeres közös tevékenység").contains("fontos dátum").contains("mire érzékeny")
                .contains("egyelőre nem tudod megjegyezni").contains("saját magáról állít")
                .doesNotContain("más emberről szól").doesNotContain("magáról mond")
                .doesNotContain("automatikusan");
    }

    @Test
    void testRememberBlock_shouldStayUnchanged_whenNoKnownPersonIsNamed() {
        UUID user = databasePopulator.populateUser("atlas-rb-noperson@test.local");
        String said = "Jegyezd meg, hogy cöliákiás vagyok.";
        String plain = blocks.rememberBlock(user, said);
        personPopulator.createPerson(user, "Zalán");

        assertThat(plain).contains("más emberről szól").contains("magáról mond");
        assertThat(blocks.rememberBlock(user, said)).as("a person who is not named changes nothing").isEqualTo(plain);
    }

    // --- C2: the conversation block honours the current-fact rule and the mute ---------------------------------

    private record Setup(UUID user, AiConversationEntity conversation, AiMessageEntity turn, KnowledgeFactEntity fact,
                         LearnedFactEntity candidate) {
    }

    private Setup acceptedFact(String email, String candidateText, String factText) {
        UUID user = databasePopulator.populateUser(email);
        AiConversationEntity conversation = conversations.conversation(user);
        AiMessageEntity turn = messages.message(conversation, AiMessageEntity.ROLE_USER, "Reggel futok.");
        KnowledgeFactEntity fact = knowledgeFacts.fact(user, factText, "train", 1);
        LearnedFactEntity candidate = candidates.candidate(user, candidateText, "train", turn.getId());
        candidate.setUserDecision(LearnedFactEntity.DECISION_ACCEPT);
        candidate.setPromotedFactId(fact.getId());
        learnedRepository.saveAndFlush(candidate);
        return new Setup(user, conversation, turn, fact, candidate);
    }

    private String block(Setup s) {
        return blocks.conversationBlock(s.user(), s.conversation().getId());
    }

    private List<ChatMemoryItem> forgetList(Setup s) {
        return turnMemory.liveItems(s.user(), s.conversation().getId());
    }

    @Test
    void testConversationBlock_shouldListACurrentFactWithItsCurrentText_afterAnInPlaceRewrite() {
        Setup s = acceptedFact("atlas-c2-rewrite@test.local", "Reggel futok", "Reggel futok");
        assertThat(block(s)).contains("megjegyezve, ").contains("Reggel futok");

        s.fact().setFactText("Este futok");
        factRepository.saveAndFlush(s.fact());

        assertThat(block(s)).contains("Este futok").doesNotContain("Reggel futok");
    }

    @Test
    void testConversationBlock_shouldListOnlyTheSuccessor_afterASupersede() {
        Setup s = acceptedFact("atlas-c2-supersede@test.local", "Reggel futok", "Reggel futok");
        KnowledgeFactEntity successor = knowledgeFacts.fact(s.user(), "Este futok", "train", 1);
        KnowledgeFactEntity old = factRepository.findById(s.fact().getId()).orElseThrow();
        old.setSupersededBy(successor.getId());
        old.mute(KnowledgeFactEntity.MUTED_SUPERSEDED, Instant.now());
        factRepository.saveAndFlush(old);
        // the successor came from the same turn
        LearnedFactEntity second = candidates.candidate(s.user(), "Este futok", "train", s.turn().getId());
        second.setUserDecision(LearnedFactEntity.DECISION_ACCEPT);
        second.setPromotedFactId(successor.getId());
        learnedRepository.saveAndFlush(second);

        String text = block(s);

        assertThat(text).contains("Este futok").doesNotContain("Reggel futok");
        // forgetting the turn must still reach the superseded fact
        assertThat(forgetList(s)).extracting(ChatMemoryItem::refId)
                .contains(old.getId(), successor.getId());
    }

    @Test
    void testConversationBlock_shouldListNothing_afterAMuteOrAnEnd() {
        Setup muted = acceptedFact("atlas-c2-mute@test.local", "Reggel futok", "Reggel futok");
        KnowledgeFactEntity fact = factRepository.findById(muted.fact().getId()).orElseThrow();
        fact.mute(KnowledgeFactEntity.MUTED_USER, Instant.now());
        factRepository.saveAndFlush(fact);

        assertThat(block(muted)).isEmpty();
        assertThat(forgetList(muted)).extracting(ChatMemoryItem::refId).contains(fact.getId());

        Setup ended = acceptedFact("atlas-c2-ended@test.local", "Reggel futok", "Reggel futok");
        KnowledgeFactEntity endedFact = factRepository.findById(ended.fact().getId()).orElseThrow();
        endedFact.setValidTo(LocalDate.now().minusYears(1));
        factRepository.saveAndFlush(endedFact);

        assertThat(block(ended)).isEmpty();
        assertThat(forgetList(ended)).extracting(ChatMemoryItem::refId).contains(endedFact.getId());
    }

    @Test
    void testConversationBlock_shouldStillListAnUndecidedProposal() {
        UUID user = databasePopulator.populateUser("atlas-c2-pending@test.local");
        AiConversationEntity conversation = conversations.conversation(user);
        AiMessageEntity turn = messages.message(conversation, AiMessageEntity.ROLE_USER, "Reggel futok.");
        candidates.candidate(user, "Reggel futok", "train", turn.getId());

        assertThat(blocks.conversationBlock(user, conversation.getId())).contains("javaslat, még nem döntött róla");
    }
}
