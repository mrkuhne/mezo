package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;

import io.mrkuhne.mezo.feature.companion.embedding.MemoryEmbeddingWriter;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.DailySummaryEntity;
import io.mrkuhne.mezo.feature.companion.entity.PeriodSummaryEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.DailySummaryPopulator;
import io.mrkuhne.mezo.support.populator.LearnedFactPopulator;
import io.mrkuhne.mezo.support.populator.MemoryEmbeddingPopulator;
import io.mrkuhne.mezo.support.populator.PeriodSummaryPopulator;
import io.mrkuhne.mezo.support.populator.WeightLogPopulator;
import java.math.BigDecimal;
import java.sql.Timestamp;
import java.time.DayOfWeek;
import java.time.Duration;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.temporal.TemporalAdjusters;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 5.2b (mezo-r36n9.485.39): a forget with {@code single-store} on. The forgotten turn, its day's summary and
 * the week above it were all written BEFORE the switch, so each has a row in the legacy table as well as a memory.
 * After the forget nothing of them can be recalled, their legacy rows are deleted for good, and what is written again
 * (the day, from what remains) goes to the memory store only. As since forget-v2, a suppressed {@code memory_item} row
 * itself stays in the database, hidden from every reader, until the account is deleted
 * ({@code MEMORY_SECURITY_AND_PRIVACY.md} §retention). Not transactional: the propagation runs after commit.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.atlas.forget-v2=true",
    "mezo.companion.atlas.single-store=true"
})
class SingleStoreForgetIT extends AbstractIntegrationTest {

    @Autowired private ChatForgetService chatForget;
    @Autowired private MemoryEmbeddingWriter writer;
    @Autowired private OwnerToday ownerToday;
    @Autowired private DatabasePopulator users;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private LearnedFactPopulator candidates;
    @Autowired private DailySummaryPopulator dailySummaries;
    @Autowired private PeriodSummaryPopulator periodSummaries;
    @Autowired private WeightLogPopulator weights;
    @Autowired private MemoryEmbeddingPopulator legacy;
    @Autowired private JdbcTemplate jdbc;

    @Test
    void testForget_shouldLeaveNothingRecallable_dropTheLegacyRows_andRewriteOnlyTheMemoryStore() {
        UUID user = users.populateUser("atlas52b-forget@test.local");
        LocalDate day = ownerToday.today().minusDays(3);
        LocalDate week = day.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        AiConversationEntity conversation = conversations.conversation(user);
        AiMessageEntity said = messages.message(conversation, AiMessageEntity.ROLE_USER, "A párom például Bence, szakács.");
        AiMessageEntity reply = messages.message(conversation, AiMessageEntity.ROLE_ASSISTANT, "Megjegyeztem: Bence szakács.");
        backdate(said, day, 0);
        backdate(reply, day, 1);
        candidates.candidate(user, "A párod Bence, szakács", "life", said.getId());
        DailySummaryEntity oldDaily = dailySummaries.summary(user, day, "Bencével főztetek vacsorát.");
        PeriodSummaryEntity oldWeek = periodSummaries.periodSummary(user, PeriodSummaryEntity.GRANULARITY_WEEK, week);
        weights.createWeightLog(user, day, new BigDecimal("70.0")); // the day keeps other material to summarise
        // the memories of all three, and the rows the two-store path left in the legacy table before the switch
        writer.embedTurnByMessageId(reply.getId());
        writer.writeSummary(oldDaily);
        writer.writePeriodSummary(oldWeek);
        legacy.embedding(user, "chat_turn", reply.getId(), "Felhasználó: A párom például Bence, szakács.", day,
                MemoryEmbeddingPopulator.axisVector(1));
        legacy.embedding(user, "daily_summary", oldDaily.getId(), "Bencével főztetek vacsorát.", day,
                MemoryEmbeddingPopulator.axisVector(2));
        legacy.embedding(user, "weekly_summary", oldWeek.getId(), oldWeek.getSummaryText(), week,
                MemoryEmbeddingPopulator.axisVector(3));
        assertThat(activeMemories(user)).isEqualTo(3);

        assertThat(chatForget.forgetLatest(user, conversation.getId())).hasSize(1);

        await().atMost(Duration.ofSeconds(20)).untilAsserted(() -> {
            assertThat(jdbc.queryForObject("select count(*) from daily_summary where created_by = ? and summary_date = ?"
                    + " and not is_deleted and id <> ?", Integer.class, user, day, oldDaily.getId()))
                    .as("the day is written again from what remains").isEqualTo(1);
            assertThat(jdbc.queryForObject("select count(*) from memory_embedding where created_by = ? and not is_deleted",
                    Integer.class, user)).as("no live legacy row: the old ones are gone, no new one was written").isZero();
            assertThat(jdbc.queryForObject("select count(*) from memory_item where created_by = ? and state = 'active'"
                    + " and source_kind = 'daily_summary' and source_id <> ?", Integer.class, user, oldDaily.getId()))
                    .as("the rewritten day is a memory").isEqualTo(1);
        });
        assertThat(jdbc.queryForObject("select count(*) from memory_embedding where created_by = ? and ref_id in (?, ?, ?)",
                Integer.class, user, reply.getId(), oldDaily.getId(), oldWeek.getId()))
                .as("the forgotten turn, its day and the stale week are removed from the legacy table for good").isZero();
        for (UUID source : new UUID[] {reply.getId(), oldDaily.getId(), oldWeek.getId()}) {
            assertThat(jdbc.queryForObject("select count(*) from memory_item i where i.created_by = ? and i.source_id = ?"
                    + " and (i.state = 'active' or exists (select 1 from memory_vector v where v.memory_item_id = i.id"
                    + " and not v.is_deleted))", Integer.class, user, source))
                    .as("nothing of the forgotten turn, day or week can be recalled").isZero();
        }
        assertThat(jdbc.queryForList("select content from memory_item where created_by = ? and state = 'active'",
                String.class, user)).as("what is recallable now does not name him").noneMatch(text -> text.contains("Bence"));
    }

    private int activeMemories(UUID user) {
        return jdbc.queryForObject("select count(*) from memory_item where created_by = ? and state = 'active'",
                Integer.class, user);
    }

    private void backdate(AiMessageEntity message, LocalDate day, int minute) {
        jdbc.update("update ai_message set created_at = ? where id = ?",
                Timestamp.from(day.atTime(LocalTime.NOON.plusMinutes(minute)).atZone(ownerToday.zone()).toInstant()),
                message.getId());
    }
}
