package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.companion.config.MemoryLabelProperties;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryItemEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/** Atlas 4.2: the one-off labelling of what is already there (gate off, backfill on), and its rollback. */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.memory-labels.backfill=true",
    "mezo.companion.memory-labels.batch=5",
    "mezo.companion.memory-labels.lines-per-day=12"
})
class MemoryLabellerIT extends AbstractIntegrationTest {

    @Autowired private MemoryLabeller labeller;
    @Autowired private MemoryLabelProperties properties;
    @Autowired private DatabasePopulator users;
    @Autowired private MemoryItemPopulator items;
    @Autowired private KnowledgeFactPopulator facts;
    @Autowired private FakeCompanionLlm llm;
    @Autowired private LearningPauseService learningPause;
    @Autowired private JdbcTemplate jdbc;

    private static int days;
    /** A day of its own per test: the daily limit is the labeller's, and it lives as long as the context. */
    private Instant now;
    private UUID owner;

    @BeforeEach
    void owner() {
        now = Instant.now().plus(++days, ChronoUnit.DAYS);
        owner = users.populateUser("labels-" + UUID.randomUUID() + "@test.local");
        jdbc.update("update app_user set onboarded_at = now() where id = ?", owner);
    }

    @Test
    void testSweep_shouldFillOnlyEmptyFields_andAskNothingTwice() {
        UUID plain = item("Új polcot szereltem [label:none/szabadido]", new String[0]);
        UUID tagged = item("Templomban voltam [label:none/egyeb]", new String[] {"hála"});
        UUID odd = item("Valami [label:private/nemletezo]", new String[0]);
        KnowledgeFactEntity labelled = facts.fact(owner, "Szeret futni [label:special/munka]", "life", 1);
        jdbc.update("update knowledge_fact set sensitivity = 'none', topic = 'edzes' where id = ?", labelled.getId());
        KnowledgeFactEntity fact = facts.fact(owner, "Reggel hatkor kel [label:none/alvas]", "health", 1);

        assertThat(labeller.sweep(now)).isEqualTo(4);

        assertThat(itemLabel(plain)).isEqualTo("none|szabadido");
        assertThat(itemLabel(tagged)).as("the word floor raises, his own tag stays").isEqualTo("special|hála");
        assertThat(itemLabel(odd)).as("an unknown word is the strictest label").isEqualTo("special|egyeb");
        assertThat(factLabel(labelled.getId())).isEqualTo("none|edzes");
        assertThat(factLabel(fact.getId())).as("a health fact is at least health").isEqualTo("health|alvas");
        int calls = llm.labelCallCount();
        assertThat(labeller.sweep(now.plusSeconds(60))).isZero();
        assertThat(llm.labelCallCount()).isEqualTo(calls);
    }

    @Test
    void testSweep_shouldNeverReadAForgottenHiddenOrMutedRow() {
        UUID suppressed = item("Eltüntetett [label:none/munka]", new String[0]);
        jdbc.update("update memory_item set state = 'suppressed' where id = ?", suppressed);
        UUID deleted = item("Törölt [label:none/munka]", new String[0]);
        jdbc.update("update memory_item set is_deleted = true where id = ?", deleted);
        KnowledgeFactEntity muted = facts.fact(owner, "Elnémított [label:none/munka]", "life", 1, false, "manual");
        int calls = llm.labelCallCount();

        assertThat(labeller.sweep(now)).isZero();

        assertThat(llm.labelCallCount()).isEqualTo(calls);
        assertThat(factLabel(muted.getId())).isEqualTo("null|null");
    }

    @Test
    void testSweep_shouldGiveUpOnALineAfterThreeTries_andKeepItUnlabelled() {
        UUID silent = item("Kihagyott [label:-]", new String[0]);
        int calls = llm.labelCallCount();

        for (int i = 0; i < 6; i++) {
            labeller.sweep(now.plusSeconds(60L * i));
        }

        assertThat(llm.labelCallCount() - calls).isEqualTo(3);
        assertThat(itemLabel(silent)).isEqualTo("null|");
    }

    @Test
    void testSweep_shouldStopAtTheDailyLimit() {
        for (int i = 0; i < 15; i++) {
            item("Sor " + i, new String[0]);
        }

        int labelled = 0;
        for (int i = 0; i < 6; i++) {
            labelled += labeller.sweep(now.plusMillis(i));
        }

        assertThat(labelled).isEqualTo(properties.linesPerDay());
    }

    @Test
    void testSweep_shouldDoNothing_whileLearningIsPaused() {
        item("Sor", new String[0]);
        pauseNow();
        int calls = llm.labelCallCount();

        // the pause is on for real time: the sweep asks about its own instant
        assertThat(labeller.sweep(Instant.now())).isZero();
        assertThat(llm.labelCallCount()).isEqualTo(calls);
    }

    @Test
    void testRollback_shouldRemoveOnlyTheLabelsOfThisRun() throws Exception {
        UUID plain = item("Új polcot szereltem [label:none/szabadido]", new String[0]);
        UUID tagged = item("Kávéztam [label:none/etkezes]", new String[] {"hála"});
        UUID closedTag = item("Úsztam [label:none/edzes]", new String[] {"edzes"});
        KnowledgeFactEntity before = facts.fact(owner, "Szeret futni", "life", 1);
        jdbc.update("update knowledge_fact set sensitivity = 'none', topic = 'edzes' where id = ?", before.getId());
        KnowledgeFactEntity fact = facts.fact(owner, "Reggel hatkor kel [label:none/alvas]", "life", 1);
        String script = Files.readString(Path.of("../scripts/atlas-memory/label_backfill_rollback.sql"))
                .replace(":'items_with_topics'", "'" + tagged + "," + closedTag + "'")
                .replace(":'facts_with_labels'", "'" + before.getId() + "'");
        labeller.sweep(now);
        assertThat(itemLabel(plain)).isEqualTo("none|szabadido");

        jdbc.execute(script);

        assertThat(itemLabel(plain)).isEqualTo("null|");
        assertThat(itemLabel(tagged)).isEqualTo("null|hála");
        assertThat(itemLabel(closedTag)).isEqualTo("null|edzes");
        assertThat(factLabel(before.getId())).isEqualTo("none|edzes");
        assertThat(factLabel(fact.getId())).isEqualTo("null|null");
    }

    private void pauseNow() {
        learningPause.start(owner, "UNTIL_RESUMED");
    }

    private UUID item(String text, String[] topics) {
        MemoryItemEntity item = items.item(owner, "journal_entry", UUID.randomUUID(), null, text,
                LocalDate.of(2026, 12, 1), topics, new String[0],
                io.mrkuhne.mezo.feature.companion.memory.entity.MemoryProvenanceEnvelope.empty());
        return item.getId();
    }

    private String itemLabel(UUID id) {
        return jdbc.queryForObject("select coalesce(sensitivity, 'null') || '|' || array_to_string(topics, ',')"
                + " from memory_item where id = ?", String.class, id);
    }

    private String factLabel(UUID id) {
        return jdbc.queryForObject("select coalesce(sensitivity, 'null') || '|' || coalesce(topic, 'null')"
                + " from knowledge_fact where id = ?", String.class, id);
    }
}
