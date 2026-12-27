package io.mrkuhne.mezo.feature.companion.context.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.ContextManifestEnvelope;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryItemEntity;
import io.mrkuhne.mezo.feature.companion.memory.service.MemorySourceRepairService;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.repository.ContextManifestRepository;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.companion.service.ChatStreamService;
import io.mrkuhne.mezo.feature.companion.service.ForgetService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.CompanionPreferencesPopulator;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import java.time.Duration;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 4.1 (mezo-r36n9.485.12): with {@code context-budget} on, a real chat turn — how much of the past each question
 * gets, the stable half that no question changes, the total, and the text-free manifest on both turn paths.
 * Invented examples only.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true",
    "mezo.companion.conversation.enabled=true",
    "mezo.companion.memory-platform.serving-mode=NEW",
    "mezo.companion.memory-platform.execution.retriever-timeout-ms=5000",
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.forget-v2=true",
    "mezo.companion.atlas.user-model=true",
    "mezo.companion.atlas.context-budget=true",
    "mezo.companion.atlas.context-limits.total-chars=100000"
})
class ContextBudgetTurnIT extends AbstractIntegrationTest {

    private static final String NO_DATA = " [fake-plan:{\"needsData\":false,\"steps\":[]}]";
    private static final String NARROW = "Mit vigyek a kajaktúrára?";
    private static final String WIDE = "Foglald össze a kajaktúrára készülésemet!";
    private static final String FACT = "Kajaktúrára mindig vízhatlan zsákot visz.";

    @Autowired private ChatService chat;
    @Autowired private ChatStreamService stream;
    @Autowired private ForgetService forget;
    @Autowired private ContextManifestRepository manifests;
    @Autowired private AiMessageRepository messageRepository;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private KnowledgeFactPopulator facts;
    @Autowired private MemoryItemPopulator memories;
    @Autowired private JournalPopulator journal;
    @Autowired private MemorySourceRepairService sourceRepair;
    @Autowired private CompanionPreferencesPopulator preferences;
    @Autowired private DatabasePopulator users;
    @Autowired private JdbcTemplate jdbc;

    @Test
    void testTurn_shouldGiveAnOrdinaryQuestionTwentyMemoriesAndABroadOneMore() {
        UUID user = users.populateUser("ctx-depth@example.com");
        kayakNotes(user, 30);
        UUID conversation = conversations.conversation(user).getId();

        ChatService.PreparedTurn narrow = chat.prepareTurn(user, conversation, request(NARROW));
        ChatService.PreparedTurn wide = chat.prepareTurn(user, conversation, request(WIDE));

        assertThat(narrow.recalled().items()).hasSize(20);
        assertThat(narrow.manifest().depth()).isEqualTo("NORMAL");
        assertThat(narrow.turnContext()).contains("(Válogatás: ");
        assertThat(narrow.manifest().items()).extracting(ContextManifestEnvelope.Item::form)
                .containsOnly(ContextManifestEnvelope.FULL, ContextManifestEnvelope.SHORT);
        assertThat(wide.recalled().items()).hasSizeGreaterThan(20);
        assertThat(wide.manifest().depth()).isEqualTo("WIDE");
        assertThat(wide.manifest().items()).extracting(ContextManifestEnvelope.Item::form)
                .containsOnly(ContextManifestEnvelope.FULL);
        // the item disclosed to him keeps its whole text even when the prompt carried a short line
        assertThat(narrow.recalled().items()).allSatisfy(item -> assertThat(item.gist()).endsWith("vége."));
        assertThat(narrow.turnContext().length()).isLessThan(wide.turnContext().length());
    }

    @Test
    void testTurn_shouldKeepTheStableHalfByteEqual_whateverIsAsked() {
        UUID user = users.populateUser("ctx-stable@example.com");
        kayakNotes(user, 25);
        facts.fact(user, FACT, "life", 3, true, KnowledgeFactEntity.SOURCE_MANUAL);
        UUID conversation = conversations.conversation(user).getId();

        ChatService.PreparedTurn narrow = chat.prepareTurn(user, conversation, request(NARROW));
        ChatService.PreparedTurn wide = chat.prepareTurn(user, conversation, request(WIDE));
        ChatService.PreparedTurn hello = chat.prepareTurn(user, conversation, request("Szia!"));

        assertThat(narrow.systemPrompt()).isEqualTo(wide.systemPrompt()).isEqualTo(hello.systemPrompt()).contains(FACT);
        assertThat(hello.manifest().depth()).isEqualTo("NONE");
        assertThat(hello.recalled()).isNull();
        // a greeting the memory search itself does not know as small talk
        assertThat(chat.prepareTurn(user, conversation, request("Thanks!")).recalled()).isNull();
    }

    /** The fact is in the picture; a note saying the same is not recalled beside it. */
    @Test
    void testTurn_shouldNotRecallWhatThePictureAlreadySays() {
        UUID user = users.populateUser("ctx-repeat@example.com");
        facts.fact(user, FACT, "life", 3, true, KnowledgeFactEntity.SOURCE_MANUAL);
        note(user, FACT);
        note(user, "Kajaktúrára a sógorától kér térképet.");
        UUID conversation = conversations.conversation(user).getId();

        ChatService.PreparedTurn turn = chat.prepareTurn(user, conversation, request(NARROW));

        assertThat(turn.systemPrompt()).contains(FACT);
        assertThat(turn.turnContext()).doesNotContain(FACT).contains("sógorától kér térképet");
    }

    /** The „Rólam” text he wrote is a block of its own; a note saying the same is not recalled beside it either. */
    @Test
    void testTurn_shouldNotRecallWhatHisOwnDescriptionAlreadySays() {
        UUID user = users.populateUser("ctx-about@example.com");
        preferences.preferences(user, "Vízhatlan zsákkal járok kajaktúrára. Szeretem a csendet.", "", true);
        note(user, "Vízhatlan zsákkal járok kajaktúrára.");
        note(user, "Kajaktúrára a sógorától kér térképet.");
        UUID conversation = conversations.conversation(user).getId();

        String context = chat.prepareTurn(user, conversation, request(NARROW)).turnContext();

        assertThat(context).contains("sógorától kér térképet").containsOnlyOnce("Vízhatlan zsákkal járok");
    }

    @Test
    void testTurn_shouldDropTheOldestMessagesOverTheTotal_andKeepTheLastTen() {
        UUID user = users.populateUser("ctx-total@example.com");
        AiConversationEntity conversation = conversations.conversation(user);
        for (int i = 0; i < 30; i++) {
            messages.message(conversation, i % 2 == 0 ? AiMessageEntity.ROLE_USER : AiMessageEntity.ROLE_ASSISTANT,
                    "üzenet-" + i + "; " + "hosszú szöveg ".repeat(200));
        }

        ChatService.PreparedTurn turn = chat.prepareTurn(user, conversation.getId(), request(NARROW));

        assertThat(turn.history().size()).isBetween(10, 29);
        assertThat(turn.history().getLast().content()).startsWith("üzenet-29;");
        int total = turn.systemPrompt().length() + turn.turnContext().length() + NARROW.length()
                + turn.history().stream().mapToInt(t -> t.content().length()).sum();
        assertThat(total).isLessThanOrEqualTo(60_000);
        assertThat(turn.manifest().totalChars()).isLessThanOrEqualTo(60_000);
        assertThat(block(turn.manifest(), "history").dropped()).isEqualTo(30 - turn.history().size());
    }

    @Test
    void testManifest_shouldBeOnTheAnswerWithoutAnyText_whenSyncAndWhenStreamed() {
        UUID user = users.populateUser("ctx-manifest@example.com");
        KnowledgeFactEntity fact = facts.fact(user, FACT, "life", 3, true, KnowledgeFactEntity.SOURCE_MANUAL);
        MemoryItemEntity note = note(user, "Kajaktúrára a sógorától kér térképet.");
        UUID conversation = conversations.conversation(user).getId();

        MessageResponse sync = chat.sendMessage(user, conversation, request(NARROW + NO_DATA));
        var events = stream.streamMessage(user, conversation, request(NARROW + NO_DATA)).collectList()
                .block(Duration.ofSeconds(30));
        MessageResponse streamed = (MessageResponse) events.getLast().data();

        for (UUID answer : List.of(sync.getId(), streamed.getId())) {
            ContextManifestEnvelope manifest = messageRepository.findById(answer).orElseThrow().getContextManifest();
            assertThat(manifest.items()).extracting(ContextManifestEnvelope.Item::id).contains(fact.getId());
            assertThat(manifest.items()).extracting(ContextManifestEnvelope.Item::memoryItemId).contains(note.getId());
            assertThat(manifest.blocks()).extracting(ContextManifestEnvelope.Block::name)
                    .contains("voice", "picture", "context", "recall", "question");
            assertThat(raw(answer).toLowerCase()).doesNotContain("kajak", "zsák", "térkép", "sógor", "vigyek");
        }
        assertThat(jdbc.queryForObject("select count(*) from ai_message where created_by = ? and role = 'user'"
                + " and context_manifest is not null", Integer.class, user)).isZero();
    }

    @Test
    void testManifest_shouldLoseTheForgottenFactAtOnce_andTheSuppressedMemoryWithTheRepair() {
        UUID user = users.populateUser("ctx-forget@example.com");
        KnowledgeFactEntity fact = facts.fact(user, FACT, "life", 3, true, KnowledgeFactEntity.SOURCE_MANUAL);
        // these two need a live source row: the forget's after-commit propagation (@Async) suppresses every item whose
        // source is gone, and on an unsourced "kept" note it did so at whatever point of this test it got to
        MemoryItemEntity note = sourcedNote(user, "Kajaktúrára a sógorától kér térképet.");
        MemoryItemEntity kept = sourcedNote(user, "Kajaktúrára reggel hatkor indul.");
        UUID conversation = conversations.conversation(user).getId();
        UUID answer = chat.sendMessage(user, conversation, request(NARROW + NO_DATA)).getId();
        assertThat(raw(answer)).contains(fact.getId().toString(), note.getId().toString(), kept.getId().toString());
        int blocks = messageRepository.findById(answer).orElseThrow().getContextManifest().blocks().size();

        forget.forgetFact(user, fact.getId());
        assertThat(raw(answer)).doesNotContain(fact.getId().toString()).contains(note.getId().toString());
        // the propagation's orphan step, run here as well, so the outcome does not depend on when the @Async one runs
        sourceRepair.suppressOrphans(user, 100);
        assertThat(jdbc.queryForList("select state from memory_item where id in (?, ?)", String.class,
                note.getId(), kept.getId())).containsExactly("active", "active");

        jdbc.update("update memory_item set state = 'suppressed' where id = ?", note.getId());
        manifests.removeGone(user);
        assertThat(raw(answer)).doesNotContain(note.getId().toString()).contains(kept.getId().toString());
        assertThat(messageRepository.findById(answer).orElseThrow().getContextManifest().blocks()).hasSize(blocks);
        assertThat(manifests.removeGone(user)).as("nothing left to do").isZero();
    }

    /** A memory a tool result carries whole is not in the answer's prompt a second time. */
    @Test
    void testAnswer_shouldNotCarryAMemoryTwice_whenTheSearchToolReturnedItToo() {
        UUID user = users.populateUser("ctx-tool@example.com");
        MemoryItemEntity note = note(user, "Kajaktúrára a sógorától kér térképet.");
        UUID conversation = conversations.conversation(user).getId();

        // a question about the past always searches memory, whatever the planner says
        UUID answer = chat.sendMessage(user, conversation,
                request("Emlékszel, mit meséltem a kajaktúrára készülésről?" + NO_DATA)).getId();

        ContextManifestEnvelope manifest = messageRepository.findById(answer).orElseThrow().getContextManifest();
        assertThat(manifest.items()).extracting(ContextManifestEnvelope.Item::memoryItemId).contains(note.getId());
        ContextManifestEnvelope.Block tools = block(manifest, ContextManifestEnvelope.TOOLS);
        assertThat(tools.items()).isPositive();
        assertThat(tools.dropped()).isPositive();
    }

    private static ContextManifestEnvelope.Block block(ContextManifestEnvelope manifest, String name) {
        return manifest.blocks().stream().filter(block -> block.name().equals(name)).findFirst().orElseThrow();
    }

    private String raw(UUID message) {
        return jdbc.queryForObject("select context_manifest::text from ai_message where id = ?", String.class, message);
    }

    /** Long notes about one trip, each with its own words, so none is a near duplicate of another. */
    private void kayakNotes(UUID user, int count) {
        for (int i = 0; i < count; i++) {
            StringBuilder text = new StringBuilder("Kajaktúrára készülés, ").append(i).append(". feljegyzés:");
            for (int w = 0; w < 30; w++) {
                text.append(" holmi").append((char) ('a' + i % 26)).append(i).append('x').append(w);
            }
            note(user, text.append(" vége.").toString());
        }
    }

    private MemoryItemEntity note(UUID user, String text) {
        return memories.item(user, "journal_entry", UUID.randomUUID(), text, LocalDate.now().minusDays(20));
    }

    private MemoryItemEntity sourcedNote(UUID user, String text) {
        LocalDate day = LocalDate.now().minusDays(20);
        UUID source = journal.createEntry(user, day, text, "quickinput").getId();
        return memories.item(user, "journal_entry", source, text, day);
    }

    private static SendMessageRequest request(String text) {
        return SendMessageRequest.builder().content(text).build();
    }
}
