package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.api.dto.UpdateFactRequest;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.memory.service.ChatMemoryContextAdapter;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 4.2: with {@code query-intent} and {@code sensitivity-gate} off (the default) nothing is left out, no period
 * narrows the recall, no notification is reworded and nothing gets a label.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true",
    "mezo.companion.conversation.enabled=true",
    "mezo.companion.memory-platform.serving-mode=NEW",
    "mezo.companion.memory-platform.execution.retriever-timeout-ms=5000",
    "mezo.companion.atlas.user-model=true",
    "mezo.companion.atlas.context-budget=true"
})
class SensitivityGateOffIT extends AbstractIntegrationTest {

    private static final List<String> SENSITIVE = List.of("Mogyoróallergiás, a mogyoró tilos neki.",
            "A pénz miatt gyakran veszekednek Zselykével.", "Vasárnaponként templomba jár.");

    @Autowired private ChatService chat;
    @Autowired private ChatMemoryContextAdapter recall;
    @Autowired private KnowledgeFactService knowledge;
    @Autowired private SensitivityGate gate;
    @Autowired private MemoryLabeller labeller;
    @Autowired private KnowledgeFactPopulator facts;
    @Autowired private KnowledgeFactRepository factRepository;
    @Autowired private MemoryItemPopulator memories;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private DatabasePopulator users;
    @Autowired private JdbcTemplate jdbc;

    private UUID user;

    @BeforeEach
    void seed() {
        user = users.populateUser("gate-off-" + UUID.randomUUID() + "@example.com");
        SENSITIVE.forEach(text -> facts.fact(user, text, "life", 3));
        KnowledgeFactEntity labelled = facts.fact(user, "Nehéz időszakot él át.", "life", 3);
        labelled.setSensitivity("relationship");
        factRepository.saveAndFlush(labelled);
    }

    @Test
    void testChatTurn_shouldCarryEveryFact_whenTheSwitchIsOff() {
        ChatService.PreparedTurn turn = chat.prepareTurn(user, conversations.conversation(user).getId(),
                SendMessageRequest.builder().content("Milyen társasjátékot vegyek szombatra?").build());

        assertThat(turn.systemPrompt() + turn.turnContext()).contains(SENSITIVE).contains("Nehéz időszakot él át.");
        assertThat(knowledge.renderPromptBlock(user)).isEqualTo(knowledge.renderPromptBlock(user, OpenAreas.ALL));
    }

    @Test
    void testGate_shouldBeOpenEverywhere_whenTheSwitchIsOff() {
        assertThat(gate.always()).isEqualTo(OpenAreas.ALL);
        assertThat(gate.proactive()).isEqualTo(OpenAreas.ALL);
        assertThat(gate.forQuestion(user, null, "Milyen telefont vegyek?")).isEqualTo(OpenAreas.ALL);
        assertThat(gate.notice(SENSITIVE.get(1), SensitivityGate.OPEN_APP)).isEqualTo(SENSITIVE.get(1));
        String block = "- 2026-03-01: " + SENSITIVE.get(1) + "\n\n- " + SENSITIVE.get(2) + "\n";
        assertThat(OpenAreas.ALL.allowedLines(block)).isSameAs(block);
    }

    @Test
    void testRecall_shouldIgnoreTheNamedPeriod_whenTheSwitchIsOff() {
        for (int back : List.of(3, 5, 8, 200)) {
            memories.item(user, "journal_entry", UUID.randomUUID(), "Kajaktúra a tavon, " + back + " napja.",
                    LocalDate.now().minusDays(back));
        }

        String block = recall.resolve(user, conversations.conversation(user).getId(),
                "Milyen kajaktúra volt az elmúlt két hétben?", List.of(), LocalDate.now(), null).memoriesBlock();

        assertThat(block).contains("3 napja", "5 napja", "8 napja", "200 napja");
    }

    /** Not switch-gated: a label that outlived its text would mislead the gate the day it is switched on. */
    @Test
    void testEdit_shouldDropTheLabelsOfTheEarlierWording_whenOnlyTheTextChanges() {
        KnowledgeFactEntity fact = facts.fact(user, "Szeret futni", "life", 1);
        jdbc.update("update knowledge_fact set sensitivity = 'none', topic = 'edzes' where id = ?", fact.getId());

        knowledge.update(user, fact.getId(), new UpdateFactRequest().includeInPrompt(true).factText("Szeret futni"));
        assertThat(factRepository.findById(fact.getId()).orElseThrow().getTopic()).isEqualTo("edzes");

        knowledge.update(user, fact.getId(), new UpdateFactRequest().factText("A futás után szorong"));
        KnowledgeFactEntity edited = factRepository.findById(fact.getId()).orElseThrow();
        assertThat(edited.getSensitivity()).isNull();
        assertThat(edited.getTopic()).isNull();
    }

    @Test
    void testLabeller_shouldLabelNothing_whenTheSwitchIsOff() {
        memories.item(user, "journal_entry", UUID.randomUUID(), "Templomban voltam.", LocalDate.now().minusDays(2));

        assertThat(labeller.sweep(java.time.Instant.now())).isZero();

        assertThat(jdbc.queryForObject("select count(*) from memory_item where created_by = ? and sensitivity is not null",
                Integer.class, user)).isZero();
        assertThat(jdbc.queryForObject("select count(*) from knowledge_fact where created_by = ? and sensitivity is not null",
                Integer.class, user)).isEqualTo(1);
    }
}
