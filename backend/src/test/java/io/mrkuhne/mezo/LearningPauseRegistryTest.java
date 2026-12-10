package io.mrkuhne.mezo;

import static org.assertj.core.api.Assertions.assertThat;

import com.tngtech.archunit.core.domain.JavaClass;
import com.tngtech.archunit.core.domain.JavaClasses;
import com.tngtech.archunit.core.importer.ClassFileImporter;
import com.tngtech.archunit.core.importer.ImportOption;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeSet;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Test;
import org.springframework.context.event.EventListener;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.transaction.event.TransactionalEventListener;

/**
 * "Most ne tanulj" leak guard (mezo-rrjxe, spec 4.3): every scheduled job and every event listener
 * in the app must be classified. A new one that nobody classified fails here, so the pause cannot
 * quietly leave a write path open (the documented trust-breaker of pause switches).
 *
 * <ul>
 *   <li>{@code LEARNS} - turns the user's text or numbers into knowledge. Must name the test that
 *       proves its gate AND depend (itself, or through {@code gatedBy}) on the pause gate.</li>
 *   <li>{@code PENDING} - a LEARNS path whose gate ships in slice B2 (batch look-back windows).
 *       Must be empty when B2 is done.</li>
 *   <li>{@code MAINTAINS} - keeps existing knowledge healthy (merge, mirror, decay, expiry); it must
 *       keep running during a pause and never reads paused material as new input.</li>
 *   <li>{@code NEUTRAL} - creates no knowledge (notifications, plans, metrics, logs, retention).</li>
 * </ul>
 */
class LearningPauseRegistryTest {

    enum Kind { LEARNS, PENDING, MAINTAINS, NEUTRAL }

    record Entry(Kind kind, String gateTest, String gatedBy) {
        /** Gated in the class itself. */
        static Entry learns(String gateTest) { return new Entry(Kind.LEARNS, gateTest, null); }
        /** Gated in a class it delegates to (the listener only schedules). */
        static Entry learns(String gateTest, String gatedBy) { return new Entry(Kind.LEARNS, gateTest, gatedBy); }
        static Entry of(Kind kind) { return new Entry(kind, null, null); }
    }

    private static Entry maintains() { return Entry.of(Kind.MAINTAINS); }
    private static Entry neutral() { return Entry.of(Kind.NEUTRAL); }
    private static Entry pending() { return Entry.of(Kind.PENDING); }

    /** Simple class name to classification. */
    static final Map<String, Entry> REGISTRY = Map.ofEntries(
            // ---- online learners, gated in B1
            Map.entry("FactExtractionListener", Entry.learns("LearningPauseChatIT")),
            Map.entry("PersonFactExtractionListener", Entry.learns("LearningPauseChatIT")),
            Map.entry("ChatMentionListener", Entry.learns("LearningPauseChatIT")),
            Map.entry("TurnEmbeddingListener", Entry.learns("LearningPauseChatIT")),
            Map.entry("TextSignalListener", Entry.learns("LearningPauseNotesIT")),
            Map.entry("JournalEmbeddingListener", Entry.learns("LearningPauseNotesIT")),
            Map.entry("GratitudeEmbeddingListener", Entry.learns("LearningPauseNotesIT")),
            Map.entry("DecisionEmbeddingListener", Entry.learns("LearningPauseNotesIT")),
            Map.entry("ReflectionEmbeddingListener", Entry.learns("LearningPauseNotesIT")),
            Map.entry("MentionDetectionListener", Entry.learns("LearningPauseNotesIT")),
            Map.entry("ReflectionMentionListener", Entry.learns("LearningPauseNotesIT")),
            Map.entry("CharacterReplyWorker", Entry.learns("LearningPauseCharacterReplyIT")),
            Map.entry("TeamChatReplyListener", Entry.learns("TeamChatReplyIT", "TeamChatReplyService")),
            // ---- MAINTAINS: keeps existing knowledge healthy; must run during a pause, never learns from it
            Map.entry("CharacterReplyRecoveryJob", maintains()),
            Map.entry("FactMergeJob", maintains()),
            Map.entry("GraphPromotionListener", maintains()),
            Map.entry("MemoryProjectionListener", maintains()),
            Map.entry("MemoryReembeddingJob", maintains()),
            Map.entry("TeamChatFactMirrorListener", maintains()),
            // ---- NEUTRAL: creates no knowledge (notifications, plans, reactions to logged numbers, metrics, retention,
            //      explicit user acts such as a question answer or an undo - owner decision D4)
            Map.entry("AboutMeUndoListener", neutral()),
            Map.entry("CalendarTodoWatcher", neutral()),
            Map.entry("CompanionMessageEventListener", neutral()),
            Map.entry("EventScoringRunner", neutral()),
            Map.entry("ExpenditureWeekNotificationListener", neutral()),
            Map.entry("FlagEvaluationListener", neutral()),
            Map.entry("FlagSweepJob", neutral()),
            Map.entry("GoalSuggestionNotificationListener", neutral()),
            Map.entry("HabitJob", neutral()),
            Map.entry("InterventionEventListener", neutral()),
            Map.entry("LifeGoalEvalJob", neutral()),
            Map.entry("LifeGoalTriggerListener", neutral()),
            Map.entry("LiveReplanListener", neutral()),
            Map.entry("LlmLogRetentionJob", neutral()),
            Map.entry("LlmLogWriter", neutral()),
            Map.entry("MailHealth", neutral()),
            Map.entry("MailJob", neutral()),
            Map.entry("MealCoachEagerListener", neutral()),
            Map.entry("MealDraftJobRetentionJob", neutral()),
            Map.entry("MealDraftJobService", neutral()),
            Map.entry("MealDraftReadyPushAdapter", neutral()),
            Map.entry("MemoryRetrievalRetentionJob", neutral()),
            Map.entry("MenuJob", neutral()),
            Map.entry("MesoLifecycleSuggestionListener", neutral()),
            Map.entry("NewBlockListener", neutral()),
            Map.entry("PenzNewsJob", neutral()),
            Map.entry("PenzProviderHealth", neutral()),
            Map.entry("ProvenanceRetentionJob", neutral()),
            Map.entry("QuestionAnswerListener", neutral()),
            Map.entry("RecipeSnapshotRefresher", neutral()),
            Map.entry("SeasonBlockLinkListener", neutral()),
            Map.entry("SetupCheckJob", neutral()),
            Map.entry("SundayPreviewJob", neutral()),
            Map.entry("TeamChatEventListener", neutral()),
            Map.entry("TeamChatExpiryJob", neutral()),
            Map.entry("TechniqueAiRefiner", neutral()),
            // ---- B2 batch gates (mezo-rrjxe "Most ne tanulj"): per paused day / per paused record, at the
            // job or at the service it calls. A job with `gatedBy` is gated in that service, so every caller is.
            Map.entry("DailySummaryJob", Entry.learns("LearningPauseNightlyIT", "DailySummaryService")),
            Map.entry("ConsolidationJob", Entry.learns("LearningPauseNightlyIT", "PeriodSummaryService")),
            Map.entry("ReflectionJob", Entry.learns("LearningPauseReflectionIT", "ChatDaySignalService")),
            Map.entry("PatternDetectionJob", Entry.learns("LearningPauseReflectionIT", "PatternDetectionService")),
            Map.entry("KnowledgeRecheckJob", Entry.learns("LearningPauseReflectionIT", "KnowledgeRecheckService")),
            Map.entry("GraphMaintenanceJob", Entry.learns("LearningPauseGraphIT", "LifeEventExtractionService")),
            Map.entry("WeeklyReviewJob", Entry.learns("LearningPauseReviewsIT", "WeeklyReviewGenerator")),
            Map.entry("MemoirJob", Entry.learns("LearningPauseReviewsIT")),
            Map.entry("WeeklySuggestionJob", Entry.learns("LearningPauseReviewsIT")),
            Map.entry("PredictionJob", Entry.learns("LearningPauseReviewsIT")),
            Map.entry("DayReviewWarmupJob", Entry.learns("LearningPauseReviewsIT")),
            Map.entry("ProfileAssemblerJob", Entry.learns("LearningPauseReviewsIT")),
            Map.entry("QuarterlyReviewJob", Entry.learns("LearningPauseReviewsIT")),
            Map.entry("CharacterObservationJob", Entry.learns("LearningPauseCharacterIT", "CharacterObservationService")),
            Map.entry("CharacterCouncilJob", Entry.learns("LearningPauseCharacterIT", "CharacterCouncilService")),
            Map.entry("CharacterConferenceJob", Entry.learns("LearningPauseCharacterIT", "CharacterConferenceService")),
            Map.entry("CharacterMonthlyJob", Entry.learns("LearningPauseCharacterIT", "CharacterMonthlyService")),
            // MAINTAINS: FeedbackLearningJob learns from the owner's EXPLICIT feedback acts (thumbs, answers) - an
            // explicit act is allowed during a pause; it never reads recorded text.
            Map.entry("FeedbackLearningJob", maintains()),
            Map.entry("LearningPauseExpiryJob", maintains()),   // ends/reminds pauses; touches no material
            // NEUTRAL, reasons: numbers only (no text record is read, "the numbers stay") or no recorded text.
            Map.entry("AdaptiveReviewJob", neutral()),      // weekly expenditure/diet maths from weights + food
            Map.entry("ChallengeJob", neutral()),           // workout challenges from planned sets + results
            Map.entry("CompanionMessageJob", neutral()),    // feed messages are a reaction shown now, kept nowhere as knowledge
            Map.entry("ExperimentJob", neutral()),          // proactive experiments over metric series (switched off by spec)
            Map.entry("MesoReviewListener", neutral()),     // review of a closed mesocycle report (numbers)
            Map.entry("OutcomeJob", neutral()),             // move-log outcomes from scored calendar events (numbers)
            Map.entry("SeasonExperimentJob", neutral()),    // season experiments over wearable metrics (numbers)
            Map.entry("TimingProfileListener", neutral()),  // workout start-time profile (numbers: timestamps of a workout)
            Map.entry("CharacterMaturityJob", neutral())    // counts existing claims per week; reads no new material
    );

    private static final JavaClasses APP = new ClassFileImporter()
            .withImportOption(ImportOption.Predefined.DO_NOT_INCLUDE_TESTS).importPackages("io.mrkuhne.mezo");

    private static Set<String> annotated(Class<? extends java.lang.annotation.Annotation> a) {
        return APP.stream().filter(c -> c.getMethods().stream().anyMatch(m -> m.isAnnotatedWith(a)))
                .map(JavaClass::getSimpleName).collect(Collectors.toCollection(TreeSet::new));
    }

    private static Set<String> found() {
        Set<String> found = new TreeSet<>(annotated(Scheduled.class));
        found.addAll(annotated(TransactionalEventListener.class));
        found.addAll(annotated(EventListener.class));
        return found;
    }

    @Test
    void everyScheduledJobAndEventListenerIsClassified() {
        List<String> unclassified = new ArrayList<>(found());
        unclassified.removeAll(REGISTRY.keySet());
        assertThat(unclassified).as("classify new jobs/listeners in LearningPauseRegistryTest.REGISTRY "
                + "(LEARNS needs a gate + a gate test)").isEmpty();
        assertThat(REGISTRY.keySet()).as("stale registry entries").isSubsetOf(found());
    }

    @Test
    void everyLearnsPathNamesItsGateTest_andReallyDependsOnThePauseGate() {
        REGISTRY.forEach((name, e) -> {
            if (e.kind() != Kind.LEARNS) {
                return;
            }
            assertThat(e.gateTest()).as(name + " gate test").isNotBlank();
            assertThat(testSourceExists(e.gateTest())).as(name + ": gate test " + e.gateTest() + " exists").isTrue();
            JavaClass gated = APP.stream().filter(c -> c.getSimpleName().equals(
                    e.gatedBy() == null ? name : e.gatedBy())).findFirst().orElseThrow();
            boolean gate = gated.getDirectDependenciesFromSelf().stream().anyMatch(d ->
                            d.getTargetClass().getSimpleName().equals("LearningPauseService"))
                    || gated.getMethodCallsFromSelf().stream().anyMatch(c ->
                            c.getTarget().getName().equals("learningPaused"));
            assertThat(gate).as(name + " must consult LearningPauseService / ChatTurnCompleted.learningPaused")
                    .isTrue();
        });
    }

    @Test
    void nothingIsLeftPending() {
        assertThat(REGISTRY.entrySet().stream().filter(e -> e.getValue().kind() == Kind.PENDING)
                .map(Map.Entry::getKey).toList()).as("every PENDING path must be gated or classified").isEmpty();
    }

    private static boolean testSourceExists(String simpleName) {
        try (var files = java.nio.file.Files.walk(java.nio.file.Path.of("src/test/java"))) {
            return files.anyMatch(p -> p.getFileName().toString().equals(simpleName + ".java"));
        } catch (java.io.IOException e) {
            throw new java.io.UncheckedIOException(e);
        }
    }
}
