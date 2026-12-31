package io.mrkuhne.mezo.feature.proactive;

import static io.mrkuhne.mezo.support.populator.MemoryEmbeddingPopulator.axisVector;
import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.boop.service.BoopBriefService;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryItemEntity;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryProvenanceEnvelope;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryItemRepository;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.feature.proactive.service.AdviceCandidate;
import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEntity;
import io.mrkuhne.mezo.feature.proactive.service.AdviceProseGenerator;
import io.mrkuhne.mezo.feature.proactive.service.ChallengeGenerator;
import io.mrkuhne.mezo.feature.proactive.service.CompanionMessageGenerator;
import io.mrkuhne.mezo.feature.proactive.service.DiagnosisGenerator;
import io.mrkuhne.mezo.feature.proactive.service.ExperimentProposalGenerator;
import io.mrkuhne.mezo.feature.proactive.service.FeedGenerationService;
import io.mrkuhne.mezo.feature.proactive.service.MemoirGenerator;
import io.mrkuhne.mezo.feature.proactive.service.PredictionGenerator;
import io.mrkuhne.mezo.feature.proactive.service.WeeklyReviewGenerator;
import io.mrkuhne.mezo.feature.proactive.service.WeeklySuggestionGenerator;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.DailySummaryPopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import io.mrkuhne.mezo.support.populator.PatternPopulator;
import io.mrkuhne.mezo.support.populator.SleepLogPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.math.BigDecimal;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 4.2 (mezo-r36n9.485.13), {@code sensitivity-gate} on: what Atlas writes by itself never carries a relationship
 * or special memory — one rendering test per writer; only the weekly memoir (his own diary page) does. The health
 * memories stay. Invented examples only.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.feature.contextual-feed.enabled=true",
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.user-model=true",
    "mezo.companion.atlas.query-intent=true",
    "mezo.companion.atlas.sensitivity-gate=true"
})
class SensitivityGateProactiveIT extends AbstractIntegrationTest {

    private static final LocalDate TODAY = LocalDate.now();
    private static final LocalDate WEEK = TODAY.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
    private static final String ALLERGY = "Mogyoróallergiás, a mogyoró tilos neki.";
    private static final String QUARREL = "A pénz miatt gyakran veszekednek Zselykével.";
    private static final String BELIEF = "Vasárnaponként templomba jár.";
    private static final String DAY = "Reggel tízet futott. Este összeveszett Zselykével. Lefekvés előtt olvasott.";
    /** Nothing in the words shows it: only the stored label knows. */
    private static final String LABELLED = "Zselyke napokig nem válaszolt az üzenetre.";

    @Autowired private CompanionMessageGenerator messages;
    @Autowired private BoopBriefService briefs;
    @Autowired private FeedGenerationService feed;
    @Autowired private WeeklySuggestionGenerator suggestions;
    @Autowired private WeeklyReviewGenerator reviews;
    @Autowired private MemoirGenerator memoirs;
    @Autowired private PredictionGenerator predictions;
    @Autowired private ChallengeGenerator challenges;
    @Autowired private ExperimentProposalGenerator experiments;
    @Autowired private DiagnosisGenerator diagnoses;
    @Autowired private AdviceProseGenerator advice;
    @Autowired private FakeCompanionLlm llm;
    @Autowired private KnowledgeFactPopulator facts;
    @Autowired private KnowledgeFactRepository factRepository;
    @Autowired private DailySummaryPopulator days;
    @Autowired private MemoryItemPopulator items;
    @Autowired private MemoryItemRepository itemRepository;
    @Autowired private PatternPopulator patterns;
    @Autowired private CheckInPopulator checkIns;
    @Autowired private SleepLogPopulator sleep;
    @Autowired private TrainPopulator train;
    @Autowired private DatabasePopulator users;

    private UUID user;

    @BeforeEach
    void seed() {
        user = users.populateUser("gate-proactive-" + UUID.randomUUID() + "@example.com");
        fact(ALLERGY, "fuel", "health");
        fact(QUARREL, "life", "relationship");
        fact(BELIEF, "life", "special");
        item(LABELLED, "relationship");
        item("Régen is hasonló héten pihent sokat.", "none");
        patterns.statistical(user, "sleep~rpe", PatternEntity.STATUS_CONFIRMED);
    }

    @Test
    void testMorningBrief_shouldCarryNoClosedMemory() {
        days.summary(user, TODAY.minusDays(1), DAY);
        checkIns.createCheckIn(user, TODAY, "06:30", 4, 2, "Kipihenten ébredt.");

        messages.generateMorning(user, TODAY);

        assertClosed(llm.lastUserMessage()).contains("Reggel tízet futott.", "Lefekvés előtt olvasott.");
    }

    /** The words of Ma are written unasked, and stay on the page for a whole day. */
    @Test
    void testWordsOfMa_shouldCarryNoClosedNote() {
        checkIns.createCheckIn(user, TODAY, "06:30", 4, 2, QUARREL);

        briefs.get(user, TODAY);

        assertClosed(llm.lastUserMessage()).contains("Bejelentkezés: energia 4/10", SensitivityGate.CLOSED_PART);
    }

    @Test
    void testWindowMessage_shouldCarryNoClosedMemory() {
        days.summary(user, TODAY.minusDays(1), DAY);

        messages.generateWindow(user, TODAY, CompanionMessageEntity.KIND_EVENING);

        assertClosed(llm.lastUserMessage()).contains("Reggel tízet futott.");
    }

    @Test
    void testFeedMessage_shouldCarryNoClosedMemory() {
        feed.generate(user, TODAY, "weight", DAY);

        assertClosed(llm.lastUserMessage()).contains("Reggel tízet futott.", ALLERGY);
    }

    @Test
    void testWeeklySuggestion_shouldCarryNoClosedMemory() {
        days.summary(user, WEEK.minusDays(1), DAY);

        assertThat(suggestions.generate(user, WEEK)).isNotNull();

        assertClosed(llm.lastUserMessage()).contains("Reggel tízet futott.", ALLERGY);
    }

    @Test
    void testWeeklyReview_shouldCarryNoClosedMemory() {
        days.summary(user, WEEK.minusWeeks(1), DAY);
        checkIns.createCheckIn(user, WEEK.minusWeeks(1), "06:30", 4, 2, "Kipihenten ébredt.");

        assertThat(reviews.generate(user, WEEK.minusWeeks(1))).isNotNull();

        assertClosed(llm.lastUserMessage());
    }

    @Test
    void testPrediction_shouldCarryNoClosedMemory() {
        predictions.generate(user, WEEK);

        assertClosed(llm.lastUserMessage()).contains(ALLERGY);
    }

    @Test
    void testChallenge_shouldCarryNoClosedMemory() {
        var meso = train.createMesocycle(user, "Meso", "active");
        var session = train.createWorkoutSession(user, meso.getId(), "Pull", "pull", 0, "planned");
        var exercise = train.createExercise(user, session.getId(), "Chest Supported Row", 0);
        train.createExerciseSet(user, exercise.getId(), 0);

        challenges.generate(user, session.getId(), TODAY);

        assertClosed(llm.lastUserMessage()).contains(ALLERGY);
    }

    @Test
    void testExperimentProposal_shouldCarryNoClosedMemory() {
        experiments.propose(user);

        assertClosed(llm.lastUserMessage()).contains(ALLERGY);
    }

    @Test
    void testDiagnosis_shouldCarryNoClosedMemory() {
        for (int i = 0; i < 42; i++) {
            sleep.createSleepLog(user, TODAY.minusDays(i), new BigDecimal(i < 14 ? "6.0" : "7.5"), i < 14 ? 6 : 8);
            checkIns.createCheckIn(user, TODAY.minusDays(i), "08:00", i < 14 ? 4 : 8, i < 14 ? 7 : 3, null);
        }

        diagnoses.generate(user, TODAY);

        assertClosed(llm.lastUserMessage());
    }

    @Test
    void testAdvice_shouldCarryNoClosedMemory() {
        String template = "Ma este told előre a villanyoltást fél órával.";
        advice.write(user, AdviceCandidate.fromFlag("sleep_debt", "sleep_recover_tonight", "Mezo · észrevétel",
                List.of("Alvásadósság: 1,6 óra", QUARREL), List.of(template), template));

        assertClosed(llm.lastUserMessage()).contains("Alvásadósság");
    }

    /** The advice card keeps what restricts it: the health mark counts, the gate still holds (mezo-r36n9.573). */
    @Test
    void testAdvice_shouldCarryTheHealthLimitsTheGateLetsThrough() {
        String withKin = "Zselyke szerint a térde miatt nem guggolhat.";
        fact(withKin, "health", "relationship");
        String template = "Ma este told előre a villanyoltást fél órával.";

        advice.writeContextual(user, TODAY, AdviceCandidate.fromFlag("sleep_debt", "sleep_recover_tonight", "Mezo · észrevétel",
                List.of("Alvásadósság: 1,6 óra"), List.of(template), template));

        assertClosed(llm.lastUserMessage()).contains("[Egészségi korlátok:", ALLERGY).doesNotContain(withKin);
    }

    @Test
    void testMemoir_shouldKeepHisWholeWeek() {
        days.summary(user, WEEK.minusWeeks(1), DAY);

        assertThat(memoirs.generate(user, WEEK.minusWeeks(1))).isNotNull();

        assertThat(llm.lastUserMessage()).contains("összeveszett Zselykével", QUARREL, BELIEF);
    }

    // ---- helpers -------------------------------------------------------------------------------------------------

    private static org.assertj.core.api.AbstractStringAssert<?> assertClosed(String prompt) {
        return assertThat(prompt).isNotBlank().doesNotContain("összeveszett", QUARREL, BELIEF, LABELLED);
    }

    private void fact(String text, String category, String sensitivity) {
        KnowledgeFactEntity fact = facts.fact(user, text, category, 3);
        fact.setSensitivity(sensitivity);
        factRepository.saveAndFlush(fact);
    }

    private void item(String content, String sensitivity) {
        MemoryItemEntity item = items.item(user, "journal_entry", UUID.randomUUID(), "Napló", content,
                WEEK.minusDays(10), new String[0], new String[0], MemoryProvenanceEnvelope.empty());
        item.setSalience(new BigDecimal("0.900"));
        item.setSensitivity(sensitivity);
        itemRepository.saveAndFlush(item);
        items.vector(item, "gemini-embedding-001-768-v1", axisVector(0));
    }
}
