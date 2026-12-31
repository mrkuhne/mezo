package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.repository.MemoryJobQuery;
import io.mrkuhne.mezo.feature.people.entity.PersonEntity;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import io.mrkuhne.mezo.feature.people.service.PersonFactService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 2.3 follow-up (mezo-r36n9.485.29): the honest follow-up line. It shows on the very next turn only, and only
 * when the previous message asked to remember, its extraction finished with nothing stored / proposed / known, and no
 * person fact came from it. Invented examples only.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.conversation.enabled=true",
    "mezo.companion.atlas.durable-jobs=true",
    "mezo.companion.atlas.structured-extraction=true",
    "mezo.companion.atlas.explicit-remember=true"
})
class RememberFailedBlockIT extends AbstractIntegrationTest {

    private static final String ASKED = "Jegyezd meg hogy én balkezes vagyok.";
    private static final String NOTHING = "{\"outcome\":{\"extracted\":0,\"stored\":0,\"proposed\":0,\"known\":0,"
            + "\"dropped\":0}}";

    @Autowired private ChatMemoryBlocks blocks;
    @Autowired private MemoryJobQuery jobs;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private AiMessageRepository messageRepository;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private PersonPopulator persons;
    @Autowired private PersonFactService personFacts;
    @Autowired private DatabasePopulator users;
    @Autowired private ChatService chatService;

    private record Chat(UUID user, AiConversationEntity conversation, AiMessageEntity asked) {
    }

    private int minute;

    /** A user message at a fixed, increasing time (a test transaction gives every row the same now()). */
    private AiMessageEntity say(Chat chat, String role, String text) {
        AiMessageEntity message = messages.message(chat.conversation(), role, text);
        jdbc.update("update ai_message set created_at = ? where id = ?",
                java.sql.Timestamp.from(Instant.parse("2026-12-19T08:00:00Z").plusSeconds(60L * minute++)),
                message.getId());
        return message;
    }

    /** The previous turn: the request, its assistant reply, and the FACT_EXTRACTION job finished with {@code payload}. */
    private Chat askedAndExtracted(String email, String payload) {
        UUID user = users.populateUser(email);
        Chat start = new Chat(user, conversations.conversation(user), null);
        AiMessageEntity asked = say(start, "user", ASKED);
        AiMessageEntity reply = say(start, "assistant", "Megjegyeztem, hogy balkezes vagy.");
        jobs.insert(user, MemoryJobs.FACT_EXTRACTION, asked.getId(), reply.getId(), null);
        if (payload != null) {
            jobs.recordOutcome(MemoryJobs.FACT_EXTRACTION, asked.getId(), payload);
        }
        jobs.markWritten(MemoryJobs.FACT_EXTRACTION, asked.getId(), Instant.now());
        return new Chat(user, start.conversation(), asked);
    }

    private String followUp(Chat chat) {
        return blocks.rememberFailedBlock(chat.user(), chat.conversation().getId(), "Na, és mit tudsz rólam?");
    }

    @Test
    void testBlock_shouldAppear_whenTheNextTurnFollowsARequestThatKeptNothing() {
        Chat chat = askedAndExtracted("atlas-485-29-b1@test.local", NOTHING);

        assertThat(followUp(chat)).startsWith("\n\n[Megjegyzés nem sikerült]").contains("SEMMIT")
                .doesNotContain("{{NÉV}}");
    }

    @Test
    void testBlock_shouldAppear_whenTheOnlyThingDoneWasDroppingFacts() {
        Chat chat = askedAndExtracted("atlas-485-29-b2@test.local",
                "{\"outcome\":{\"extracted\":2,\"stored\":0,\"proposed\":0,\"known\":0,\"dropped\":2}}");

        assertThat(followUp(chat)).contains("[Megjegyzés nem sikerült]");
    }

    @Test
    void testBlock_shouldStayOut_whenSomethingWasStoredProposedOrAlreadyKnown() {
        for (String counts : List.of("\"stored\":1,\"proposed\":0,\"known\":0", "\"stored\":0,\"proposed\":1,\"known\":0",
                "\"stored\":0,\"proposed\":0,\"known\":1")) {
            Chat chat = askedAndExtracted("atlas-485-29-b3-" + counts.hashCode() + "@test.local",
                    "{\"outcome\":{\"extracted\":1," + counts + ",\"dropped\":0}}");

            assertThat(followUp(chat)).as(counts).isEmpty();
        }
    }

    @Test
    void testBlock_shouldStayOut_whenTheJobIsNotDoneYet() {
        UUID user = users.populateUser("atlas-485-29-b4@test.local");
        Chat start = new Chat(user, conversations.conversation(user), null);
        AiMessageEntity asked = say(start, "user", ASKED);
        jobs.insert(user, MemoryJobs.FACT_EXTRACTION, asked.getId(), null, null);
        jobs.recordOutcome(MemoryJobs.FACT_EXTRACTION, asked.getId(), NOTHING);

        assertThat(followUp(start)).isEmpty();
    }

    @Test
    void testBlock_shouldStayOut_whenTheJobRecordedNoOutcome() {
        assertThat(followUp(askedAndExtracted("atlas-485-29-b5@test.local", null))).isEmpty();
    }

    @Test
    void testBlock_shouldWaitForThePersonJob_andStayOutWhenAPersonFactCameFromTheMessage() {
        Chat chat = askedAndExtracted("atlas-485-29-b6@test.local", NOTHING);
        jobs.insert(chat.user(), MemoryJobs.PERSON_FACT_EXTRACTION, chat.asked().getId(), null, null);
        assertThat(followUp(chat)).as("the person job has not finished").isEmpty();

        jobs.markWritten(MemoryJobs.PERSON_FACT_EXTRACTION, chat.asked().getId(), Instant.now());
        assertThat(followUp(chat)).as("the person job finished with nothing").isNotEmpty();

        PersonEntity person = persons.createPerson(chat.user(), "Barbara");
        personFacts.capture(chat.user(), PersonFactEntity.SOURCE_CHAT_TURN, chat.asked().getId().toString(),
                List.of(new PersonFactService.PersonFactCapture(person.getId(), "preference", "Szereti a teát", "high")));
        assertThat(followUp(chat)).as("a person fact was kept from that message").isEmpty();
    }

    /** Final review 1: a person request that was a duplicate or a retraction DID something — no false „nem sikerült”. */
    @Test
    void testBlock_shouldStayOut_whenThePersonJobRecordedAKnownOrRetiredFact() {
        Chat chat = askedAndExtracted("atlas-485-29-b6b@test.local", NOTHING);
        jobs.insert(chat.user(), MemoryJobs.PERSON_FACT_EXTRACTION, chat.asked().getId(), null, null);
        jobs.recordOutcome(MemoryJobs.PERSON_FACT_EXTRACTION, chat.asked().getId(),
                "{\"outcome\":{\"extracted\":1,\"stored\":0,\"proposed\":0,\"known\":1,\"dropped\":0}}");
        jobs.markWritten(MemoryJobs.PERSON_FACT_EXTRACTION, chat.asked().getId(), Instant.now());

        assertThat(followUp(chat)).isEmpty();
    }

    /** Final review 2: he simply asks again — the remember block answers that turn, not two opposite orders. */
    @Test
    void testBlock_shouldStayOut_whenTheCurrentMessageAsksAgain() {
        Chat chat = askedAndExtracted("atlas-485-29-b6c@test.local", NOTHING);

        assertThat(blocks.rememberFailedBlock(chat.user(), chat.conversation().getId(), "Jegyezd meg: balkezes vagyok."))
                .isEmpty();
    }

    @Test
    void testBlock_shouldShowOnTheVeryNextTurnOnly() {
        Chat chat = askedAndExtracted("atlas-485-29-b7@test.local", NOTHING);
        assertThat(followUp(chat)).isNotEmpty();

        say(chat, "user", "Na, és mit tudsz rólam?"); // the next turn has been sent: the one after it is not the very next
        say(chat, "assistant", "Még nem sokat.");

        assertThat(followUp(chat)).isEmpty();
    }

    @Test
    void testBlock_shouldStayOut_whenThePreviousMessageAskedNothingOrWasForgotten() {
        UUID user = users.populateUser("atlas-485-29-b8@test.local");
        Chat start = new Chat(user, conversations.conversation(user), null);
        AiMessageEntity plain = say(start, "user", "Kedden úszom.");
        jobs.insert(user, MemoryJobs.FACT_EXTRACTION, plain.getId(), null, null);
        jobs.recordOutcome(MemoryJobs.FACT_EXTRACTION, plain.getId(), NOTHING);
        jobs.markWritten(MemoryJobs.FACT_EXTRACTION, plain.getId(), Instant.now());
        assertThat(followUp(start)).as("no remember request in it").isEmpty();

        Chat forgotten = askedAndExtracted("atlas-485-29-b8b@test.local", NOTHING);
        forgotten.asked().setExtractionBlocked(true); // what a forget marks (the entity is the one the block reads)
        messageRepository.saveAndFlush(forgotten.asked());
        assertThat(followUp(forgotten)).as("the request was forgotten").isEmpty();
    }

    @Test
    void testBlock_shouldStayOut_whenTheCurrentMessageIsAForgetRequest() {
        Chat chat = askedAndExtracted("atlas-485-29-b9@test.local", NOTHING);

        assertThat(blocks.rememberFailedBlock(chat.user(), chat.conversation().getId(), "Ezt felejtsd el.")).isEmpty();
    }

    @Test
    void testBlock_shouldNeverThrow_andStayOutWithoutAConversation() {
        UUID user = users.populateUser("atlas-485-29-b10@test.local");

        assertThat(blocks.rememberFailedBlock(user, UUID.randomUUID(), "Szia")).isEmpty();
        assertThat(blocks.rememberFailedBlock(user, null, "Szia")).isEmpty();
    }

    private static String ownSystemPrompt(String echo) {
        return echo.substring(0, echo.indexOf("history=["));
    }

    @Test
    void testChatService_shouldPutTheLineIntoTheNextReply_onlyWhenTheRequestKeptNothing() {
        UUID user = users.populateUser("atlas-485-29-wired@test.local");
        AiConversationEntity conversation = conversations.conversation(user);
        var first = chatService.sendMessage(user, conversation.getId(),
                io.mrkuhne.mezo.api.dto.SendMessageRequest.builder().content(ASKED).build());
        assertThat(first.getContent()).doesNotContain(ChatMemoryBlocks.REMEMBER_FAILED_HEADER);
        UUID asked = first.getTurnUserMessageId();
        // the turn's own fact and person jobs run on another thread; the line stays out while either is unfinished
        org.awaitility.Awaitility.await().atMost(java.time.Duration.ofSeconds(10)).until(() -> Integer.valueOf(0).equals(
                jdbc.queryForObject("select count(*) from memory_job where source_id = ? and status <> 'done'",
                        Integer.class, asked)));
        jobs.insert(user, MemoryJobs.FACT_EXTRACTION, asked, null, null);
        jobs.recordOutcome(MemoryJobs.FACT_EXTRACTION, asked, NOTHING);
        jobs.markWritten(MemoryJobs.FACT_EXTRACTION, asked, Instant.now());

        var second = chatService.sendMessage(user, conversation.getId(),
                io.mrkuhne.mezo.api.dto.SendMessageRequest.builder().content("Mit tudsz rólam?").build());
        var third = chatService.sendMessage(user, conversation.getId(),
                io.mrkuhne.mezo.api.dto.SendMessageRequest.builder().content("És most?").build());

        // the fake model echoes its own system prompt first, then the history (which carries the earlier echo)
        assertThat(ownSystemPrompt(second.getContent())).contains(ChatMemoryBlocks.REMEMBER_FAILED_HEADER);
        assertThat(ownSystemPrompt(third.getContent())).doesNotContain(ChatMemoryBlocks.REMEMBER_FAILED_HEADER);
    }
}
