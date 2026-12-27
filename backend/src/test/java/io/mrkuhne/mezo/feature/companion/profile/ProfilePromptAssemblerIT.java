package io.mrkuhne.mezo.feature.companion.profile;

import static io.mrkuhne.mezo.support.populator.MemoryEmbeddingPopulator.axisVector;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryProvenanceEnvelope;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryItemEntity;
import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphNodeEntity;
import io.mrkuhne.mezo.feature.companion.graph.repository.GraphNodeRepository;
import io.mrkuhne.mezo.feature.companion.profile.service.ProfileAssembler;
import io.mrkuhne.mezo.feature.companion.profile.service.ProfilePromptAssembler;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.GraphPopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * W4.3 (mezo-b3pp.17): the injected [Rólad tanultam] block — present, capped, empty once
 * archived, and correctly positioned (after the fact blocks, before the memory block) on a real turn.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
        "mezo.companion.conversation.enabled=true"})
class ProfilePromptAssemblerIT extends AbstractIntegrationTest {

    @Autowired
    private ProfilePromptAssembler assembler;
    @Autowired
    private GraphNodeRepository nodeRepository;
    @Autowired
    private GraphPopulator graphPopulator;
    @Autowired
    private DatabasePopulator databasePopulator;
    @Autowired
    private AiConversationPopulator conversationPopulator;
    @Autowired
    private MemoryItemPopulator memoryPopulator;
    @Autowired
    private KnowledgeFactPopulator knowledgeFactPopulator;
    @Autowired
    private ChatService chatService;

    private GraphNodeEntity seedProfile(UUID owner, String prose) {
        return graphPopulator.createSourcedNode(owner, GraphNodeEntity.KIND_INSIGHT,
                ProfileAssembler.PROFILE_TITLE, prose, ProfileAssembler.SOURCE_PROFILE, owner);
    }

    @Test
    void renders_the_header_and_the_prose() {
        UUID owner = databasePopulator.populateUser("profile-prompt-render@test.local");
        seedProfile(owner, "A rövid reggeli üzenet válik be nálad.");

        String block = assembler.render(owner);

        assertThat(block).startsWith(ProfilePromptAssembler.PROFILE_HEADER)
                .contains("A rövid reggeli üzenet válik be nálad.");
    }

    @Test
    void no_profile_means_an_empty_block() {
        UUID owner = databasePopulator.populateUser("profile-prompt-none@test.local");

        assertThat(assembler.render(owner)).isEmpty();
    }

    @Test
    void an_archived_profile_empties_the_block() {
        UUID owner = databasePopulator.populateUser("profile-prompt-archived@test.local");
        GraphNodeEntity node = seedProfile(owner, "A rövid reggeli üzenet válik be nálad.");
        node.setStatus(GraphNodeEntity.STATUS_ARCHIVED);
        nodeRepository.saveAndFlush(node);

        assertThat(assembler.render(owner)).isEmpty();
    }

    @Test
    void the_block_stays_under_the_token_cap_even_for_an_oversized_row() {
        UUID owner = databasePopulator.populateUser("profile-prompt-cap@test.local");
        seedProfile(owner, "szó ".repeat(2000));

        // Spec §8.3: the WHOLE block — header included — must fit under 400 tokens, not the header
        // plus a full 400-token prose on top of it (review fix, mezo-b3pp.17).
        assertThat(assembler.render(owner).length()).isLessThanOrEqualTo(400 * 3);
    }

    /**
     * No production test seam was added (per the review's ambiguity resolution) — instead this
     * pins the block's POSITION the same way {@code ChatServiceGraphBlockIT} pins [Összefüggések]:
     * a real turn through {@link ChatService#prepareTurn}, asserting on its joined instructions.
     */
    @Test
    void the_chat_prompt_carries_the_block_after_the_fact_blocks_and_before_memories() {
        UUID owner = databasePopulator.populateUser("profile-prompt-order@test.local");
        seedProfile(owner, "A rövid reggeli üzenet válik be nálad.");
        knowledgeFactPopulator.fact(owner, "Reggel fut, ha teheti.", "train", 3);
        AiConversationEntity conversation = conversationPopulator.conversation(owner);
        memory(owner, "futás után jobban aludtam",
                LocalDate.now().minusDays(3));

        ChatService.PreparedTurn turn = chatService.prepareTurn(owner, conversation.getId(),
                SendMessageRequest.builder().content("[fake-embed:1] mi a mai terv?").build());

        // mezo-ozri.5: the instructions now travel in two halves (stable prompt for the provider's
        // cache prefix, volatile context behind it) — the ordering claim is about what the model
        // reads, which is the join.
        String prompt = CompanionLlm.joinInstructions(turn.systemPrompt(), turn.turnContext());
        String factsHeader = KnowledgeFactService.FACTS_HEADER
                .replace(PromptPersona.NAME_TOKEN, "profile-prompt-order@test.local");
        assertThat(prompt).contains(ProfilePromptAssembler.PROFILE_HEADER);
        // Guard (review fix): both ends of the ordering comparison must be real hits, not -1 —
        // an unseeded facts/memories block would make isGreaterThan/isLessThan vacuously true.
        assertThat(prompt.indexOf(factsHeader)).isPositive();
        assertThat(prompt.indexOf("[Hosszú távú memória]")).isPositive();
        assertThat(prompt.indexOf(ProfilePromptAssembler.PROFILE_HEADER))
                .isGreaterThan(prompt.indexOf(factsHeader))
                .isLessThan(prompt.indexOf("[Hosszú távú memória]"));
    }

    private MemoryItemEntity memory(UUID owner, String content, LocalDate day) {
        MemoryItemEntity item = memoryPopulator.item(owner, "journal_entry", UUID.randomUUID(), "napló", content,
                day, new String[0], new String[0], MemoryProvenanceEnvelope.empty());
        memoryPopulator.vector(item, "gemini-embedding-001-768-v1", axisVector(0));
        return item;
    }
}
