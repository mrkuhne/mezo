package io.mrkuhne.mezo.feature.lifelog;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.IOException;
import java.io.Reader;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Properties;
import java.util.Set;
import java.util.TreeMap;
import java.util.TreeSet;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Test;

/**
 * The other half of guard G6 (mezo-r36n9.585, spec §6). {@code ArchitectureTest} lets no new class of an AI area read
 * the owner's logs past the common source; this says why each class that still does may do so. A text Atlas writes is
 * not on the list for its picture of the day: that comes from {@code LifeContext}.
 */
class FactBypassReasonsTest {

    private static final Path STORE = Path.of("src/test/resources/archunit-store");
    private static final String RULE = "reaches the AI features through one source";

    private static final TreeMap<String, String> REASONS = new TreeMap<>();

    private static void because(String reason, String... classes) {
        for (String clazz : classes) {
            assertThat(REASONS.put(clazz, reason)).as(clazz + " is listed twice").isNull();
        }
    }

    static {
        because("is a source itself: the kind it reads is kept by another feature",
            "PlannedSessionFactReader", "DayAdjustmentFactReader");
        because("a rule that looks for one thing in the rows: no model sees them, only what it found",
            "AcuteBadDayRule", "CravingStreakRule", "EnergyDipMealTimingRule", "LoggingGapRule", "MealRhythmDriftRule",
            "MissedWorkoutsRule", "MomentumAtRiskRule", "MotivationSlumpRule", "PersistentPainRule",
            "PoorRestednessRule", "ProtocolLapseRule", "RapidWeightLossRule", "RecoveryNeededRule",
            "CharacterSignalReads", "FeatureAbandonmentDetector", "FlatFeedbackDetector", "HydrationShortfallProbe",
            "RetroLoggingProbe");
        because("a calculation over the rows themselves: the result is told as a standing fact, a series or a verdict",
            "DayScoreService", "MetricSeriesService", "WeightByDateSupport", "MetricWindowEvaluator",
            "ChallengeOutcomeEvaluator", "PlanFeasibilityCalculator", "WeightDecompositionInputsAssembler",
            "DailyMetricReader", "ClosedWeekTotals", "BlockPlan", "CapacityCalendarAdapter", "CapacityCheckinAdapter",
            "CapacityMetricsAdapter", "CapacitySkipAdapter", "CapacitySleepAdapter", "CapacityTrainAdapter");
        because("looks up what the model asked for, beside the picture it already has",
            "BiometricsTools", "DayTools", "FuelTools", "GoalTools", "MedicationTools", "TrainTools",
            "CharacterCouncilPeriodTools");
        because("follows one row of his: remembers it, links it, answers it or takes it back",
            "CheckInNoteSourceAdapter", "DecisionEmbeddingListener", "GratitudeEmbeddingListener",
            "JournalEmbeddingListener", "ReflectionEmbeddingListener", "TrainingNoteMentionSweep",
            "TextSignalCatchUpService", "TextSignalListener", "QuickNoticeService", "RestatingTurns",
            "EffectLinkService", "PersonExtractionService", "ProactiveMemoryBlock", "WeeklyReviewContextSources",
            "CouncilExperimentService", "LightenTomorrowAdapter", "ProactiveChallengeService");
        because("puts a page together: what the page shows is not a prompt",
            "BoopDayAssembler", "MeWeekService", "TeamEditionReads");
        because("the one thing the text is about, in more detail than the shared picture that stands beside it",
            "BoopNightService", "NightEveningReader", "ChallengeGenerator", "DiagnosisService", "MemoirGenerator",
            "FeedEvidenceAssembler");
        because("only whether and when he last logged it, to decide if a message is due; its words have the picture",
            "CompanionMessageGenerator", "DailyMessageMaker");
        because("the last one ever logged, however old: the picture of a few days would not hold it",
            "PersonalBaselineContext");
        because("reads far back: months of history, or how he decides, which no picture of some days shows",
            "CharacterHistoryReads", "ProfileAssembler");
    }

    @Test
    void everyBypassHasItsReasonAndNoReasonOutlivesItsBypass() throws IOException {
        Properties rules = new Properties();
        try (Reader reader = Files.newBufferedReader(STORE.resolve("stored.rules"))) {
            rules.load(reader);
        }
        List<String> files = rules.stringPropertyNames().stream().filter(name -> name.contains(RULE))
            .map(rules::getProperty).toList();
        assertThat(files).hasSize(1);

        Set<String> bypasses = Files.readAllLines(STORE.resolve(files.getFirst())).stream()
            .filter(line -> !line.isBlank()).map(line -> line.substring(0, line.indexOf(' ')))
            .map(name -> name.substring(name.lastIndexOf('.') + 1)).collect(Collectors.toCollection(TreeSet::new));

        assertThat(bypasses).containsExactlyInAnyOrderElementsOf(REASONS.keySet());
    }
}
