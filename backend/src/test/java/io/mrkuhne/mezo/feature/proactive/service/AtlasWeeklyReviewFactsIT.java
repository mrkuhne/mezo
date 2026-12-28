package io.mrkuhne.mezo.feature.proactive.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.service.ForgetService;
import io.mrkuhne.mezo.feature.proactive.entity.MemoirAnchorsEnvelope;
import io.mrkuhne.mezo.feature.proactive.entity.MemoirEntity;
import io.mrkuhne.mezo.feature.proactive.entity.WeeklyReviewEntity;
import io.mrkuhne.mezo.feature.proactive.entity.WeeklyReviewHighlightsEnvelope.Highlight;
import io.mrkuhne.mezo.feature.proactive.repository.MemoirRepository;
import io.mrkuhne.mezo.feature.proactive.repository.WeeklyReviewRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.math.BigDecimal;
import java.time.DayOfWeek;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.time.temporal.TemporalAdjusters;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/** The weekly review under the Atlas fact rules (mezo-r36n9.485.46). Invented examples only. */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.forget-v2=true"
})
class AtlasWeeklyReviewFactsIT extends AbstractIntegrationTest {

    private static final LocalDate WEEK_START = LocalDate.now()
            .with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY)).minusWeeks(1);

    @Autowired private WeeklyReviewGenerator generator;
    @Autowired private WeeklyReviewRepository repository;
    @Autowired private ForgetService forgetService;
    @Autowired private KnowledgeFactRepository knowledgeFactRepository;
    @Autowired private MemoirRepository memoirRepository;
    @Autowired private UserPopulator userPopulator;
    @Autowired private CheckInPopulator checkInPopulator;
    @Autowired private SleepLogPopulator sleepLogPopulator;
    @Autowired private JdbcTemplate jdbc;

    /** mezo-r36n9.485.46 A2 + A4: only current, unmuted facts are the week's new ones, and a forgotten one leaves the review. */
    @Test
    void highlightsListOnlyCurrentFactsAndForgetOne() {
        UUID user = userPopulator.createUser("wr-forgotten-fact@test.local").getId();
        seedDay(user, WEEK_START.plusDays(1));
        String text = "Csütörtökönként a munkahelyi kórussal próbál a művelődési házban, utána gyalog megy haza a barátaival.";
        KnowledgeFactEntity kept = weekFact(user, text);
        KnowledgeFactEntity replaced = weekFact(user, "Kedden kerámiázik.");
        replaced.replaceBy(kept.getId());
        KnowledgeFactEntity muted = weekFact(user, "Pénteken társasozik.");
        muted.mute(KnowledgeFactEntity.MUTED_USER, Instant.now());
        knowledgeFactRepository.saveAllAndFlush(List.of(replaced, muted));
        seedMemoirWithSentinel(user, WEEK_START,
                "[fake-review:{\"summary\":\"Vegyes hét.\",\"dayNotes\":[],\"anchorIndexes\":[0,1,2,3]}]");

        WeeklyReviewEntity review = generator.generate(user, WEEK_START);

        assertThat(review.getHighlights().highlights()).filteredOn(h -> Highlight.KIND_FACT.equals(h.kind()))
                .extracting(Highlight::refId).containsExactly(kept.getId());

        forgetService.forgetFact(user, kept.getId());

        assertThat(repository.findByCreatedByAndWeekStart(user, WEEK_START).orElseThrow().getHighlights().highlights())
                .extracting(Highlight::kind).containsExactly(Highlight.KIND_MEMORY);
    }

    private KnowledgeFactEntity weekFact(UUID user, String text) {
        KnowledgeFactEntity fact = new KnowledgeFactEntity();
        fact.setCreatedBy(user);
        fact.setFactText(text);
        fact.setCategory("life");
        fact.setSource(KnowledgeFactEntity.SOURCE_CHAT);
        fact = knowledgeFactRepository.saveAndFlush(fact);
        jdbc.update("update knowledge_fact set created_at = ? where id = ?", java.sql.Timestamp.from(
                WEEK_START.plusDays(2).atTime(12, 0).atZone(java.time.ZoneId.systemDefault()).toInstant()), fact.getId());
        return fact;
    }

    private void seedDay(UUID owner, LocalDate date) {
        sleepLogPopulator.createSleepLog(owner, date, new BigDecimal("7.5"), 8);
        checkInPopulator.createCheckIn(owner, date, "08:00", 8, 3, null);
    }

    private void seedMemoirWithSentinel(UUID owner, LocalDate weekStart, String sentinel) {
        MemoirEntity memoir = new MemoirEntity();
        memoir.setCreatedBy(owner);
        memoir.setWeekStart(weekStart);
        memoir.setTitle(sentinel);
        memoir.setBody("Teszt heti memoár.");
        memoir.setAnchors(new MemoirAnchorsEnvelope(List.of()));
        memoir.setGeneratedAt(Instant.now().truncatedTo(ChronoUnit.MICROS));
        memoirRepository.saveAndFlush(memoir);
    }
}
