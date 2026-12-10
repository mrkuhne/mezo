package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.character.service.CharacterObservationService;
import io.mrkuhne.mezo.feature.companion.embedding.MemoryEmbeddingWriter;
import io.mrkuhne.mezo.feature.companion.embedding.NoteEmbeddingCatchUp;
import io.mrkuhne.mezo.feature.companion.embedding.NoteMentionCatchUp;
import io.mrkuhne.mezo.feature.companion.embedding.TrainingNoteMentionSweep;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.graph.service.LifeEventExtractionService;
import io.mrkuhne.mezo.feature.companion.reflection.service.ChatDaySignalService;
import io.mrkuhne.mezo.feature.companion.reflection.service.TextSignalCatchUpService;
import io.mrkuhne.mezo.feature.companion.service.DailySummaryService;
import io.mrkuhne.mezo.feature.companion.service.PeriodSummaryService;
import io.mrkuhne.mezo.feature.companion.service.PersonExtractionService;
import io.mrkuhne.mezo.feature.journal.entity.JournalEntryEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.CharacterReplyPopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.CreatedAtBackdater;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.PausePopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.DayOfWeek;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.TemporalAdjusters;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

/**
 * "Most ne tanulj" (mezo-rrjxe, T17): the leak matrix. A pause over two local days has a chat turn, journal,
 * gratitude, decision, check-in note, character reply and numbers inside; every LEARNS batch path then runs both
 * "a day after the pause ended" and "70 days after" (the look-back windows of the consolidation ladder), and no
 * knowledge table may hold a row derived from a paused source or day. A control journal outside the pause proves
 * the same paths do learn when they may.
 */
@ActiveProfiles("companion-fake")
class LearningPauseLeakMatrixIT extends AbstractIntegrationTest {

    @Autowired private UserPopulator users;
    @Autowired private PausePopulator pauses;
    @Autowired private JournalPopulator journal;
    @Autowired private CheckInPopulator checkIns;
    @Autowired private PersonPopulator people;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private CharacterReplyPopulator characters;
    @Autowired private CreatedAtBackdater backdater;
    @Autowired private JdbcTemplate jdbc;

    @Autowired private NoteEmbeddingCatchUp noteEmbeddings;
    @Autowired private NoteMentionCatchUp noteMentions;
    @Autowired private TrainingNoteMentionSweep trainingMentions;
    @Autowired private MemoryEmbeddingWriter writer;
    @Autowired private TextSignalCatchUpService textSignals;
    @Autowired private ChatDaySignalService chatDaySignals;
    @Autowired private DailySummaryService dailySummaries;
    @Autowired private PeriodSummaryService periodSummaries;
    @Autowired private LifeEventExtractionService lifeEvents;
    @Autowired private PersonExtractionService personExtraction;
    @Autowired private CharacterObservationService characterObservations;

    private static final ZoneId ZONE = LearningPauseService.ZONE;

    private static Instant noon(LocalDate day) {
        return day.atTime(12, 0).atZone(ZONE).toInstant();
    }

    private long countIn(String table, String column, List<UUID> ids) {
        if (ids.isEmpty()) {
            return 0;
        }
        String in = String.join(",", ids.stream().map(i -> "'" + i + "'").toList());
        return jdbc.queryForObject("select count(*) from " + table + " where " + column + " in (" + in + ")", Long.class);
    }

    @Test
    void noBatchPathLearnsFromAPausedSource_atPauseEndPlusOneDayOrPlusSeventy() {
        UUID owner = users.createUser().getId();
        people.createPerson(owner, "Anna");
        LocalDate day1 = LocalDate.now().minusDays(3);
        LocalDate day2 = LocalDate.now().minusDays(2);
        LocalDate controlDay = LocalDate.now().minusDays(4);
        pauses.closed(owner, day1.atTime(8, 0).atZone(ZONE).toInstant(), day2.atTime(20, 0).atZone(ZONE).toInstant());

        List<UUID> pausedSources = new ArrayList<>();
        for (LocalDate day : List.of(day1, day2)) {
            var j = journal.createEntry(owner, day, "Annával sétáltunk, Titkos kajaktúra jegyzet.",
                    JournalEntryEntity.SOURCE_QUICKINPUT);
            backdater.backdate("journal_entry", j.getId(), noon(day));
            var g = journal.createGratitude(owner, day, "Hálás vagyok Annáért.", null);
            backdater.backdate("gratitude_entry", g.getId(), noon(day));
            var d = journal.createDecision(owner, day, "Annával közösen döntöttünk.", day.plusDays(30), null);
            backdater.backdate("decision_entry", d.getId(), noon(day));
            var c = checkIns.createCheckIn(owner, day, "08:00", 2, 4, "Titkos check-in jegyzet Annáról.");
            backdater.backdate("check_in", c.getId(), noon(day));
            AiConversationEntity conv = conversations.conversation(owner);
            AiMessageEntity user = messages.message(conv, AiMessageEntity.ROLE_USER, "Annával beszéltem, Titkos téma.");
            AiMessageEntity bot = messages.message(conv, AiMessageEntity.ROLE_ASSISTANT, "Értem.");
            backdater.backdate("ai_message", user.getId(), noon(day));
            backdater.backdate("ai_message", bot.getId(), noon(day).plusSeconds(5));
            var reply = characters.savedReply(owner, characters.claim(owner), "Titkos csapatfal válasz Annáról.");
            backdater.backdate("character_reply", reply.getId(), noon(day));
            pausedSources.addAll(List.of(j.getId(), g.getId(), d.getId(), c.getId(), bot.getId(), reply.getId()));
        }
        var control = journal.createEntry(owner, controlDay, "Annával sétáltunk, rendes nap volt.",
                JournalEntryEntity.SOURCE_QUICKINPUT);
        backdater.backdate("journal_entry", control.getId(), noon(controlDay));

        for (int after : new int[] {1, 70}) {
            LocalDate today = day2.plusDays(after);
            noteEmbeddings.run(owner, today);
            noteMentions.run(owner, today);
            writer.findUnembeddedTurnIds(owner, noon(day1).minusSeconds(3600)).forEach(writer::embedTurnByMessageId);
            textSignals.catchUp(owner, today);
            for (LocalDate day : List.of(day1, day2)) {
                trainingMentions.run(owner, day);
                chatDaySignals.extractDay(owner, day);
                dailySummaries.generate(owner, day);
                lifeEvents.extractFor(owner, day);
                personExtraction.extractFor(owner, day);
                characterObservations.generateForDay(owner, day);
            }
            for (LocalDate monday = day1.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
                    !monday.isAfter(day2); monday = monday.plusWeeks(1)) {
                periodSummaries.generateWeek(owner, monday);
            }
        }

        assertThat(countIn("memory_embedding", "ref_id", pausedSources)).as("memory_embedding").isZero();
        assertThat(countIn("text_signal", "source_id", pausedSources)).as("text_signal").isZero();
        assertThat(countIn("mention", "source_ref_id", pausedSources)).as("mention").isZero();
        assertThat(countIn("memory_item", "source_id", pausedSources)).as("memory_item").isZero();
        List<UUID> chatDayIds = List.of(ChatDaySignalService.chatDaySourceId(owner, day1),
                ChatDaySignalService.chatDaySourceId(owner, day2));
        assertThat(countIn("text_signal", "source_id", chatDayIds)).as("chat-day signal").isZero();
        assertThat(jdbc.queryForObject("select count(*) from daily_summary where created_by = ?::uuid and summary_date in (?, ?)",
                Long.class, owner.toString(), day1, day2)).as("daily_summary").isZero();
        assertThat(jdbc.queryForObject("select count(*) from period_summary where created_by = ?::uuid",
                Long.class, owner.toString())).as("period_summary").isZero();
        assertThat(jdbc.queryForObject("select count(*) from knowledge_node where created_by = ?::uuid and occurred_on in (?, ?)",
                Long.class, owner.toString(), day1, day2)).as("knowledge_node").isZero();
        assertThat(jdbc.queryForObject("select count(*) from character_observation where created_by = ?::uuid and day in (?, ?)",
                Long.class, owner.toString(), day1, day2)).as("character_observation").isZero();

        // the control: the same paths DO learn from the day outside the pause
        assertThat(countIn("text_signal", "source_id", List.of(control.getId()))).as("control text_signal").isPositive();
        assertThat(countIn("memory_item", "source_id", List.of(control.getId()))).as("control memory item").isPositive();
    }
}
