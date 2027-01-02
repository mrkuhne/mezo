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
import io.mrkuhne.mezo.feature.lifelog.port.FactChangeListener;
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

    /** Fully qualified class name to classification. */
    static final Map<String, Entry> REGISTRY = Map.ofEntries(
            // writes a text again, skips a period the owner paused as a whole; nothing is learned from a rewrite
            Map.entry("io.mrkuhne.mezo.feature.lifelog.service.FreshnessJob", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.lifelog.service.FreshnessGate", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.lifelog.service.FactChangeJob", neutral()), // says which day changed, keeps no content
            // ---- online learners, gated in B1
            Map.entry("io.mrkuhne.mezo.feature.companion.service.FactExtractionListener", Entry.learns("LearningPauseChatIT")),
            Map.entry("io.mrkuhne.mezo.feature.companion.service.PersonFactExtractionListener", Entry.learns("LearningPauseChatIT")),
            Map.entry("io.mrkuhne.mezo.feature.companion.service.ChatMentionListener", Entry.learns("LearningPauseChatIT")),
            Map.entry("io.mrkuhne.mezo.feature.companion.embedding.TurnEmbeddingListener", Entry.learns("LearningPauseChatIT")),
            Map.entry("io.mrkuhne.mezo.feature.companion.reflection.service.TextSignalListener", Entry.learns("LearningPauseNotesIT")),
            Map.entry("io.mrkuhne.mezo.feature.companion.embedding.JournalEmbeddingListener", Entry.learns("LearningPauseNotesIT")),
            Map.entry("io.mrkuhne.mezo.feature.companion.embedding.GratitudeEmbeddingListener", Entry.learns("LearningPauseNotesIT")),
            Map.entry("io.mrkuhne.mezo.feature.companion.embedding.DecisionEmbeddingListener", Entry.learns("LearningPauseNotesIT")),
            Map.entry("io.mrkuhne.mezo.feature.companion.embedding.ReflectionEmbeddingListener", Entry.learns("LearningPauseNotesIT")),
            Map.entry("io.mrkuhne.mezo.feature.people.service.MentionDetectionListener", Entry.learns("LearningPauseNotesIT")),
            Map.entry("io.mrkuhne.mezo.feature.people.service.ReflectionMentionListener", Entry.learns("LearningPauseNotesIT")),
            Map.entry("io.mrkuhne.mezo.feature.character.service.CharacterReplyWorker", Entry.learns("LearningPauseCharacterReplyIT")),
            Map.entry("io.mrkuhne.mezo.feature.character.service.chat.TeamChatReplyListener", Entry.learns("TeamChatReplyIT", "io.mrkuhne.mezo.feature.character.service.chat.TeamChatReplyService")),
            // ---- MAINTAINS: keeps existing knowledge healthy; must run during a pause, never learns from it
            Map.entry("io.mrkuhne.mezo.feature.character.service.CharacterReplyRecoveryJob", maintains()),
            Map.entry("io.mrkuhne.mezo.feature.companion.service.merge.FactMergeJob", maintains()),
            Map.entry("io.mrkuhne.mezo.feature.companion.graph.service.GraphPromotionListener", maintains()),
            Map.entry("io.mrkuhne.mezo.feature.companion.memory.service.MemoryProjectionListener", maintains()),
            // Atlas 1.3: rewrites derived copies after a forget from what remains (no new knowledge; profile skipped on a paused day)
            Map.entry("io.mrkuhne.mezo.feature.companion.service.ForgetPropagationListener", maintains()),
            // the forget behind a person fact he took back: forgetting is never learning
            Map.entry("io.mrkuhne.mezo.feature.companion.service.PersonFactUndoForgetListener", maintains()),
            Map.entry("io.mrkuhne.mezo.feature.proactive.service.WeeklyReviewForgetListener", maintains()),
            // Atlas 2.4 (mezo-r36n9.485.8): the writer records jobs only for unpaused turns; the sweep replays
            // extraction and skips a turn of a paused owner in MemoryJobRecovery (isPausedRecord)
            Map.entry("io.mrkuhne.mezo.feature.companion.service.MemoryJobWriter", maintains()),
            Map.entry("io.mrkuhne.mezo.feature.companion.service.MemoryJobRecoveryJob", Entry.learns("MemoryJobRecoveryIT", "io.mrkuhne.mezo.feature.companion.service.MemoryJobRecovery")),
            Map.entry("io.mrkuhne.mezo.feature.companion.memory.service.MemoryReembeddingJob", maintains()),
            Map.entry("io.mrkuhne.mezo.feature.companion.memory.service.MemoryHealthJob", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.character.service.chat.TeamChatFactMirrorListener", maintains()),
            // ---- NEUTRAL: creates no knowledge (notifications, plans, reactions to logged numbers, metrics, retention,
            //      explicit user acts such as a question answer or an undo - owner decision D4)
            Map.entry("io.mrkuhne.mezo.feature.companion.service.AboutMeUndoListener", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.capacity.service.CalendarTodoWatcher", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.proactive.service.CompanionMessageEventListener", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.proactive.service.NightArrivedListener", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.boop.service.NightReviewListener", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.capacity.service.EventScoringRunner", neutral()),
            // credit: grants and pays credits from counts of what was logged; never turns content into knowledge
            Map.entry("io.mrkuhne.mezo.feature.credit.service.MonthlyGrantJob", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.credit.service.reward.DayRewardJob", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.goal.service.ExpenditureWeekNotificationListener", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.companion.flags.service.FlagEvaluationListener", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.companion.flags.service.FlagSweepJob", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.goal.service.GoalSuggestionNotificationListener", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.habit.service.HabitJob", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.proactive.service.InterventionEventListener", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.lifegoal.service.LifeGoalEvalJob", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.lifegoal.service.LifeGoalRescoreListener", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.lifegoal.service.LifeGoalTriggerListener", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.capacity.service.LiveReplanListener", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.llmlog.service.LlmLogRetentionJob", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.llmlog.service.LlmLogWriter", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.mail.service.MailHealth", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.mail.service.MailJob", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.meal.service.MealCoachEagerListener", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.meal.service.MealDraftJobRetentionJob", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.meal.service.MealDraftJobService", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.notification.service.MealDraftReadyPushAdapter", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.companion.memory.service.MemoryRetrievalRetentionJob", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.season.service.MenuJob", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.goal.service.MesoLifecycleSuggestionListener", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.capacity.service.NewBlockListener", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.penz.service.PenzNewsJob", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.penz.service.PenzProviderHealth", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.companion.service.ProvenanceRetentionJob", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.proactive.service.QuestionAnswerListener", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.recipe.service.RecipeSnapshotRefresher", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.season.service.SeasonBlockLinkListener", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.proactive.service.SetupCheckJob", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.capacity.service.SundayPreviewJob", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.character.service.chat.TeamChatEventListener", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.character.service.chat.TeamChatExpiryJob", neutral()),
            Map.entry("io.mrkuhne.mezo.feature.train.service.TechniqueAiRefiner", neutral()),
            // ---- B2 batch gates (mezo-rrjxe "Most ne tanulj"): per paused day / per paused record, at the
            // job or at the service it calls. A job with `gatedBy` is gated in that service, so every caller is.
            Map.entry("io.mrkuhne.mezo.feature.companion.service.DailySummaryJob", Entry.learns("LearningPauseNightlyIT", "io.mrkuhne.mezo.feature.companion.service.DailySummaryService")),
            Map.entry("io.mrkuhne.mezo.feature.companion.service.ConsolidationJob", Entry.learns("LearningPauseNightlyIT", "io.mrkuhne.mezo.feature.companion.service.PeriodSummaryService")),
            Map.entry("io.mrkuhne.mezo.feature.companion.reflection.service.ReflectionJob", Entry.learns("LearningPauseReflectionIT", "io.mrkuhne.mezo.feature.companion.reflection.service.ChatDaySignalService")),
            Map.entry("io.mrkuhne.mezo.feature.companion.service.PatternDetectionJob", Entry.learns("LearningPauseReflectionIT", "io.mrkuhne.mezo.feature.companion.service.PatternDetectionService")),
            Map.entry("io.mrkuhne.mezo.feature.companion.reflection.service.KnowledgeRecheckJob", Entry.learns("LearningPauseReflectionIT", "io.mrkuhne.mezo.feature.companion.reflection.service.KnowledgeRecheckService")),
            Map.entry("io.mrkuhne.mezo.feature.companion.graph.service.GraphMaintenanceJob", Entry.learns("LearningPauseGraphIT", "io.mrkuhne.mezo.feature.companion.graph.service.LifeEventExtractionService")),
            Map.entry("io.mrkuhne.mezo.feature.proactive.service.WeeklyReviewJob", Entry.learns("LearningPauseReviewsIT", "io.mrkuhne.mezo.feature.proactive.service.WeeklyReviewGenerator")),
            Map.entry("io.mrkuhne.mezo.feature.proactive.service.MemoirJob", Entry.learns("LearningPauseReviewsIT")),
            Map.entry("io.mrkuhne.mezo.feature.proactive.service.WeeklySuggestionJob", Entry.learns("LearningPauseReviewsIT")),
            Map.entry("io.mrkuhne.mezo.feature.proactive.service.PredictionJob", Entry.learns("LearningPauseReviewsIT")),
            Map.entry("io.mrkuhne.mezo.feature.companion.service.DayReviewWarmupJob", Entry.learns("LearningPauseReviewsIT")),
            Map.entry("io.mrkuhne.mezo.feature.companion.profile.service.ProfileAssemblerJob", Entry.learns("LearningPauseReviewsIT")),
            Map.entry("io.mrkuhne.mezo.feature.companion.quarterly.service.QuarterlyReviewJob", Entry.learns("LearningPauseReviewsIT")),
            Map.entry("io.mrkuhne.mezo.feature.character.service.CharacterObservationJob", Entry.learns("LearningPauseCharacterIT", "io.mrkuhne.mezo.feature.character.service.CharacterObservationService")),
            Map.entry("io.mrkuhne.mezo.feature.character.service.CharacterCouncilJob", Entry.learns("LearningPauseCharacterIT", "io.mrkuhne.mezo.feature.character.service.CharacterCouncilService")),
            Map.entry("io.mrkuhne.mezo.feature.character.service.szakertok.SzakertokDailyJob", Entry.learns("SzakertokDailyJobPauseTest")),
            Map.entry("io.mrkuhne.mezo.feature.character.service.CharacterConferenceJob", Entry.learns("LearningPauseCharacterIT", "io.mrkuhne.mezo.feature.character.service.CharacterConferenceService")),
            Map.entry("io.mrkuhne.mezo.feature.character.service.CharacterMonthlyJob", Entry.learns("LearningPauseCharacterIT", "io.mrkuhne.mezo.feature.character.service.CharacterMonthlyService")),
            // MAINTAINS: FeedbackLearningJob learns from the owner's EXPLICIT feedback acts (thumbs, answers) - an
            // explicit act is allowed during a pause; it never reads recorded text.
            Map.entry("io.mrkuhne.mezo.feature.companion.feedback.service.FeedbackLearningJob", maintains()),
            Map.entry("io.mrkuhne.mezo.feature.auth.service.LearningPauseExpiryJob", maintains()),   // ends/reminds pauses; touches no material
            // NEUTRAL, reasons: numbers only (no text record is read, "the numbers stay") or no recorded text.
            Map.entry("io.mrkuhne.mezo.feature.goal.engine.service.AdaptiveReviewJob", neutral()),      // weekly expenditure/diet maths from weights + food
            Map.entry("io.mrkuhne.mezo.feature.proactive.service.ChallengeJob", neutral()),           // workout challenges from planned sets + results
            Map.entry("io.mrkuhne.mezo.feature.proactive.service.CompanionMessageJob", neutral()),    // feed messages are a reaction shown now, kept nowhere as knowledge
            Map.entry("io.mrkuhne.mezo.feature.proactive.service.HydrationCheckpointJob", neutral()),    // same
            Map.entry("io.mrkuhne.mezo.feature.proactive.service.PeopleObservationJob", neutral()),    // same
            Map.entry("io.mrkuhne.mezo.feature.proactive.service.ExperimentJob", neutral()),          // proactive experiments over metric series (switched off by spec)
            Map.entry("io.mrkuhne.mezo.feature.companion.service.MesoReviewListener", neutral()),     // review of a closed mesocycle report (numbers)
            Map.entry("io.mrkuhne.mezo.feature.capacity.service.OutcomeJob", neutral()),             // move-log outcomes from scored calendar events (numbers)
            Map.entry("io.mrkuhne.mezo.feature.season.service.SeasonExperimentJob", neutral()),    // season experiments over wearable metrics (numbers)
            Map.entry("io.mrkuhne.mezo.feature.train.service.TimingProfileListener", neutral()),  // workout start-time profile (numbers: timestamps of a workout)
            Map.entry("io.mrkuhne.mezo.feature.character.service.CharacterMaturityJob", neutral())    // counts existing claims per week; reads no new material
    );

    private static final JavaClasses APP = new ClassFileImporter()
            .withImportOption(ImportOption.Predefined.DO_NOT_INCLUDE_TESTS).importPackages("io.mrkuhne.mezo");

    private static Set<String> annotated(Class<? extends java.lang.annotation.Annotation> a) {
        return APP.stream().filter(c -> c.getMethods().stream().anyMatch(m -> m.isAnnotatedWith(a)))
                .map(JavaClass::getName).collect(Collectors.toCollection(TreeSet::new));
    }

    private static Set<String> found() {
        Set<String> found = new TreeSet<>(annotated(Scheduled.class));
        found.addAll(annotated(TransactionalEventListener.class));
        found.addAll(annotated(EventListener.class));
        APP.stream().filter(c -> !c.isInterface() && c.isAssignableTo(FactChangeListener.class)).map(JavaClass::getName)
                .forEach(found::add);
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
        List<String> unmentioned = new ArrayList<>();
        REGISTRY.forEach((name, e) -> {
            if (e.kind() != Kind.LEARNS) {
                return;
            }
            assertThat(e.gateTest()).as(name + " gate test").isNotBlank();
            assertThat(testSourceExists(e.gateTest())).as(name + ": gate test " + e.gateTest() + " exists").isTrue();
            JavaClass job = classNamed(name);
            JavaClass gated = classNamed(e.gatedBy() == null ? name : e.gatedBy());
            // the job must really reach the class that holds the gate
            if (e.gatedBy() != null) {
                assertThat(job.getDirectDependenciesFromSelf().stream()
                        .anyMatch(d -> d.getTargetClass().getName().equals(e.gatedBy())))
                        .as(name + " must call its gatedBy class " + e.gatedBy()).isTrue();
            }
            // the gate must be an actual call: a LearningPauseService method, or the ChatTurnCompleted accessor
            boolean gate = gated.getMethodCallsFromSelf().stream().anyMatch(c ->
                    (c.getTargetOwner().getName().equals(LEARNING_PAUSE_SERVICE) && !c.getTarget().getName().equals("<init>"))
                            || (c.getTargetOwner().getSimpleName().equals("ChatTurnCompleted")
                                    && c.getTarget().getName().equals("learningPaused")));
            assertThat(gate).as(gated.getName() + " must CALL LearningPauseService / ChatTurnCompleted.learningPaused")
                    .isTrue();
            // the gate test must be about this class
            String simple = gated.getSimpleName();
            String jobSimple = job.getSimpleName();
            String source = testSource(e.gateTest());
            if (!(source.contains(simple) || source.contains(jobSimple))) {
                unmentioned.add(e.gateTest() + " must mention " + simple
                        + (simple.equals(jobSimple) ? "" : " or " + jobSimple));
            }
        });
        assertThat(unmentioned).as("gate tests that never name the class they gate").isEmpty();
    }

    private static final String LEARNING_PAUSE_SERVICE = "io.mrkuhne.mezo.feature.auth.service.LearningPauseService";

    private static JavaClass classNamed(String fqn) {
        return APP.stream().filter(c -> c.getName().equals(fqn)).findFirst()
                .orElseThrow(() -> new AssertionError("no such class " + fqn));
    }

    private static String testSource(String simpleName) {
        try (var files = java.nio.file.Files.walk(java.nio.file.Path.of("src/test/java"))) {
            var path = files.filter(p -> p.getFileName().toString().equals(simpleName + ".java")).findFirst()
                    .orElseThrow(() -> new AssertionError("no test source " + simpleName));
            return java.nio.file.Files.readString(path);
        } catch (java.io.IOException e) {
            throw new java.io.UncheckedIOException(e);
        }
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
