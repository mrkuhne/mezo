package io.mrkuhne.mezo.feature.lifelog;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.SoftAssertions.assertSoftly;

import io.mrkuhne.mezo.api.dto.CreateConversationRequest;
import io.mrkuhne.mezo.api.dto.CreateConversationRequest.ChannelEnum;
import io.mrkuhne.mezo.api.dto.CreateConversationRequestContext;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.boop.service.BoopBriefService;
import io.mrkuhne.mezo.feature.boop.service.NightScenario;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.CompanionLlm.InlineAudio;
import io.mrkuhne.mezo.feature.companion.CompanionLlm.InlineImage;
import io.mrkuhne.mezo.feature.companion.CompanionLlm.Role;
import io.mrkuhne.mezo.feature.companion.CompanionLlm.Turn;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.companion.service.ConversationService;
import io.mrkuhne.mezo.feature.companion.service.DailySummaryService;
import io.mrkuhne.mezo.feature.companion.service.DayReviewService;
import io.mrkuhne.mezo.feature.dayclose.service.DayCloseService;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.context.RenderedContext;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.service.FindingShelf;
import io.mrkuhne.mezo.feature.lifelog.service.LifeContext;
import io.mrkuhne.mezo.feature.llmlog.context.CallLabels;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.proactive.service.ChallengeGenerator;
import io.mrkuhne.mezo.feature.proactive.service.CompanionMessageGenerator;
import io.mrkuhne.mezo.feature.proactive.service.ExperimentProposalGenerator;
import io.mrkuhne.mezo.feature.proactive.service.MemoirGenerator;
import io.mrkuhne.mezo.feature.proactive.service.PredictionGenerator;
import io.mrkuhne.mezo.feature.proactive.service.WeeklyReviewGenerator;
import io.mrkuhne.mezo.feature.proactive.service.WeeklySuggestionGenerator;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.RecordingCompanionLlm;
import io.mrkuhne.mezo.support.RecordingCompanionLlm.Call;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.DailySummaryPopulator;
import io.mrkuhne.mezo.support.populator.PatternPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import jakarta.persistence.EntityManager;
import java.time.LocalDate;
import java.util.Arrays;
import java.util.EnumMap;
import java.util.EnumSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.Consumer;
import java.util.function.Predicate;
import java.util.function.UnaryOperator;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DynamicTest;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.TestFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.annotation.Transactional;

/**
 * Guard G5 of the common source (mezo-r36n9.585, spec §6): what the model was really given. {@code SkiTest} shows that
 * the shared context holds everything; this shows that a feature sends it, whole, instead of a selection of its own.
 *
 * <p>Every personal feature is either checked by a scenario or stands on {@link #STILL_TO_MOVE}. The list can only get
 * shorter: a listed feature that passes fails the test, and a new feature starts with a scenario.
 */
@Transactional
@ActiveProfiles("companion-fake")
// as it runs live (the chat looks up what it needs before it answers), and the team chat, which is switched off there
@TestPropertySource(properties = {"mezo.companion.conversation.enabled=true", "mezo.feature.team-chat.enabled=true"})
@Import({FactSamples.class, FindingSamples.class, RecordingCompanionLlm.class, PlanningScenarios.class,
    WriterScenarios.class, NightScenario.class})
class PromptCaptureIT extends AbstractIntegrationTest {

    /** Features whose prompt is the shared context; {@link #scenarios} proves each. */
    private static final Set<AiFeature> MOVED = EnumSet.of(AiFeature.CHAT, AiFeature.CHAT_OPENING,
        AiFeature.BRIEF, AiFeature.MESSAGE, AiFeature.PREDICTION, AiFeature.CHALLENGE, AiFeature.EXPERIMENT,
        AiFeature.DAY_CLOSE_LINE, AiFeature.CHECK_IN_LINE, AiFeature.DAY_REVIEW, AiFeature.MEMOIR,
        AiFeature.WEEKLY_REVIEW, AiFeature.WEEKLY_SUGGESTION, AiFeature.DAILY_SUMMARY, AiFeature.RECIPE_WORKSHOP,
        AiFeature.RECIPE_CARD, AiFeature.SUPPLEMENT_PLACEMENT, AiFeature.MEAL_PLAN_CHECK, AiFeature.TRAINING_PLAN,
        AiFeature.TRAINING_TECHNIQUE, AiFeature.TRAINING_REVIEW, AiFeature.HABIT_SUGGESTION,
        AiFeature.LIFE_GOAL_SUGGESTION, AiFeature.NIGHT_REVIEW, AiFeature.DIAGNOSIS, AiFeature.EXPERT_EXPERIMENT,
        AiFeature.EXPERT_PREDICTION, AiFeature.CHARACTER_REPLY, AiFeature.TEAM_CHAT, AiFeature.TEAM_CHAT_REPLY,
        AiFeature.CHAT_PLAN, AiFeature.CHAT_RETRY, AiFeature.OBSERVATION);

    /**
     * Two kinds of exception. An advice reads only the kinds its own suggestion is about, so there is no one text to look
     * for here. And a longer period is condensed from the summaries of its days or months: each of those was written from
     * everything logged then, and is written again when it changes, so the raw facts are not told a second time.
     */
    private static final Map<AiFeature, String> CHECKED_ELSEWHERE = Map.of(
        AiFeature.ADVICE, "FeedContextAssemblerIT and AdviceAreasTest",
        AiFeature.WEEKLY_SUMMARY, "BackgroundSynthesisIT: from the summaries of its days",
        AiFeature.MONTHLY_SUMMARY, "BackgroundSynthesisIT: from the summaries of its weeks",
        AiFeature.HYPOTHESIS, "FactEvidenceIT: one by one, each with its id",
        AiFeature.RECHECK, "FactEvidenceIT: one by one, each with its id",
        AiFeature.PEOPLE, "OwnWordsReachTheFindersIT: his own words of the day",
        AiFeature.LIFE_EVENTS, "OwnWordsReachTheFindersIT: his own words of the day");

    /** What a text about one hour leaves out: the water of a day is one sum, it has no hour. */
    private static final Map<AiFeature, Predicate<LifeFact>> NOT_OF_AN_HOUR =
        Map.of(AiFeature.CHECK_IN_LINE, fact -> fact.type() == FactType.WATER);

    /** Features that still collect the owner's day themselves (Tasks 14–21 of the plan empty it). */
    private static final Set<AiFeature> STILL_TO_MOVE = EnumSet.copyOf(
        Arrays.stream(AiFeature.values()).filter(AiFeature::personal).filter(f -> !MOVED.contains(f))
            .filter(f -> !CHECKED_ELSEWHERE.containsKey(f)).toList());

    /** How many features were on the list when it was last shortened. */
    private static final int STILL_TO_MOVE_AT_MOST = 7;

    @Autowired private RecordingCompanionLlm recorder;
    @Autowired private CompanionLlm llm;
    @Autowired private LlmCallContextHolder callContext;
    @Autowired private LifeContext context;
    @Autowired private FactSamples samples;
    @Autowired private FindingSamples findings;
    @Autowired private FindingShelf shelf;
    @Autowired private PlanningScenarios planning;
    @Autowired private WriterScenarios writers;
    @Autowired private EntityManager em;
    @Autowired private ChatService chat;
    @Autowired private ConversationService conversations;
    @Autowired private BoopBriefService briefs;
    @Autowired private DayCloseService dayCloses;
    @Autowired private CompanionMessageGenerator messages;
    @Autowired private PredictionGenerator predictions;
    @Autowired private ChallengeGenerator challenges;
    @Autowired private ExperimentProposalGenerator experiments;
    @Autowired private PatternPopulator patterns;
    @Autowired private TrainPopulator train;
    @Autowired private CheckInPopulator checkIns;
    @Autowired private DailySummaryPopulator summaries;
    @Autowired private DailySummaryService dailySummaries;
    @Autowired private DayReviewService days;
    @Autowired private MemoirGenerator memoirs;
    @Autowired private WeeklyReviewGenerator reviews;
    @Autowired private WeeklySuggestionGenerator suggestions;

    private final LocalDate today = LocalDate.now(FactSamples.ZONE);
    private final LocalDate yesterday = today.minusDays(1);
    private final Map<AiFeature, Consumer<UUID>> scenarios = new EnumMap<>(AiFeature.class);

    /** The last day of a text about a period that is over; every other text is about today. */
    private final Map<AiFeature, LocalDate> closed = Map.of(AiFeature.DAY_REVIEW, yesterday, AiFeature.MEMOIR, yesterday,
        AiFeature.WEEKLY_REVIEW, yesterday, AiFeature.WEEKLY_SUGGESTION, yesterday,
        AiFeature.DAILY_SUMMARY, yesterday.minusDays(1), AiFeature.OBSERVATION, yesterday);

    /** What makes each feature write. */
    @BeforeEach
    void scenarios() {
        scenarios.put(AiFeature.CHAT, o -> chat.sendMessage(o,
            conversations.create(o, new CreateConversationRequest().channel(ChannelEnum.BOOP)).getId(),
            SendMessageRequest.builder().content("Milyen napom van ma?").build()));
        scenarios.put(AiFeature.CHAT_OPENING, o -> conversations.create(o, CreateConversationRequest.builder()
            .context(CreateConversationRequestContext.builder().kind("day").date(today).build()).build()));
        scenarios.put(AiFeature.BRIEF, o -> briefs.get(o, today));
        scenarios.put(AiFeature.DAY_CLOSE_LINE, o -> dayCloses.dayLine(o, today));
        scenarios.put(AiFeature.CHECK_IN_LINE, o -> {
            checkIns.createCheckIn(o, today, "23:30", c -> c.setEnergy(5));
            dayCloses.checkInLine(o, today, "23:30");
        });
        scenarios.put(AiFeature.MESSAGE, o -> messages.generateSleepReaction(o, today));
        scenarios.put(AiFeature.PREDICTION, o -> {
            confirmedPattern(o);
            predictions.generate(o, today);
        });
        scenarios.put(AiFeature.CHALLENGE, o -> challenges.generate(o, workoutWithHistory(o), today));
        scenarios.put(AiFeature.EXPERIMENT, o -> {
            confirmedPattern(o);
            experiments.propose(o);
        });
        scenarios.put(AiFeature.DAY_REVIEW, o -> days.assemble(o, yesterday));
        scenarios.put(AiFeature.MEMOIR, o -> memoirs.generate(o, yesterday.minusDays(6)));
        scenarios.put(AiFeature.WEEKLY_REVIEW, o -> reviews.generate(o, yesterday.minusDays(6)));
        scenarios.put(AiFeature.WEEKLY_SUGGESTION, o -> suggestions.generate(o, today));
        scenarios.put(AiFeature.DAILY_SUMMARY, o -> dailySummaries.generate(o, yesterday.minusDays(1)));
        scenarios.putAll(planning.all());
        scenarios.putAll(writers.all());
    }

    private void confirmedPattern(UUID owner) {
        patterns.statistical(owner, "sleep~rpe", PatternEntity.STATUS_CONFIRMED);
    }

    private List<Call> callsOf(AiFeature feature) {
        return recorder.calls().stream().filter(c -> feature.feature().equals(c.label().feature())
            && feature.operations().contains(c.label().operation())).toList();
    }

    private UUID workoutWithHistory(UUID owner) {
        UUID session = train.createWorkoutSession(owner, train.createMesocycle(owner, "Régi", "archived").getId(),
            "Pull", "pull", 0, "planned").getId();
        train.createExerciseSet(owner, train.createExercise(owner, session, "Evezés", 0).getId(), 0);
        return session;
    }

    @TestFactory
    List<DynamicTest> everyPersonalFeatureSendsTheWholeContext() {
        return scenarios.entrySet().stream().map(s -> DynamicTest.dynamicTest(s.getKey().name(), () -> {
            AiFeature feature = s.getKey();
            UUID owner = samples.owner();
            LocalDate day = closed.getOrDefault(feature, today);
            samples.facts(day).values().forEach(sample -> sample.accept(owner));
            summaries.summary(owner, yesterday);
            em.flush();
            recorder.forget();

            s.getValue().accept(owner);
            em.flush();

            Predicate<LifeFact> leftOut = NOT_OF_AN_HOUR.getOrDefault(feature, fact -> false);
            RenderedContext expected = context.assemble(owner, feature.profile().orElseThrow(), day, leftOut.negate(),
                UnaryOperator.identity());
            List<Call> calls = callsOf(feature);
            assertThat(calls).as("the scenario makes " + feature + " write; recorded: " + recorder.calls().stream()
                .map(c -> c.label().toString()).toList()).isNotEmpty();
            boolean whole = calls.stream().allMatch(c -> c.prompt().contains(expected.text()));
            if (STILL_TO_MOVE.contains(feature)) {
                assertThat(whole).as(feature + " already sends the shared context: take it off STILL_TO_MOVE").isFalse();
            } else {
                assertThat(calls).allSatisfy(c -> assertThat(c.prompt()).contains(expected.text()));
            }
        })).toList();
    }

    /**
     * The features know of each other: each is told what the others concluded and what he has read, as far as its
     * profile lets it. What learns and what remembers is told nothing of it (spec §5.3).
     */
    @TestFactory
    List<DynamicTest> everyPersonalFeatureIsToldWhatTheOthersFoundAndSaid() {
        return scenarios.entrySet().stream().map(s -> DynamicTest.dynamicTest(s.getKey().name(), () -> {
            AiFeature feature = s.getKey();
            UUID owner = samples.owner();
            LocalDate day = closed.getOrDefault(feature, today);
            samples.facts(day).values().forEach(sample -> sample.accept(owner));
            findings.findings(day).values().forEach(sample -> sample.accept(owner));
            summaries.summary(owner, yesterday);
            em.flush();
            String expected = shelf.render(owner, feature.profile().orElseThrow(), day);
            recorder.forget();

            s.getValue().accept(owner);
            em.flush();

            List<Call> calls = callsOf(feature);
            assertThat(calls).isNotEmpty();
            if (expected.isEmpty()) {
                assertThat(calls).allSatisfy(c -> assertThat(c.prompt()).doesNotContain(FindingShelf.FOUND_HEADER,
                    FindingShelf.SAID_HEADER));
            } else {
                // what the scenario itself makes (the page, a pattern) may add a line between: each line on its own
                assertThat(calls).allSatisfy(c -> assertThat(c.prompt().lines()).containsAll(expected.lines().toList()));
            }
        })).toList();
    }

    @Test
    void aFeatureIsCheckedOrOnTheListAndTheListOnlyGetsShorter() {
        Set<AiFeature> unchecked = EnumSet.copyOf(
            Arrays.stream(AiFeature.values()).filter(AiFeature::personal).toList());
        unchecked.removeAll(STILL_TO_MOVE);
        unchecked.removeAll(scenarios.keySet());
        unchecked.removeAll(CHECKED_ELSEWHERE.keySet());

        assertThat(unchecked).as("features without a scenario").isEmpty();
        assertThat(STILL_TO_MOVE).hasSizeLessThanOrEqualTo(STILL_TO_MOVE_AT_MOST);
    }

    @Test
    void everyWayToTheModelIsRecorded() {
        recorder.forget();
        List<Turn> history = List.of(new Turn(Role.USER, "korábbi"));

        callContext.runWith(CallLabels.direct(), () -> {
            llm.complete("rendszer", "sima");
            llm.completeSmart("rendszer", "okos");
            llm.completeSmart("rendszer", " a mai nap", history, "okos beszélgetés");
            llm.complete("rendszer", "kép", List.of(new InlineImage(new byte[] {1}, "image/png")));
            llm.complete("rendszer", "hang", new InlineAudio(new byte[] {1}, "audio/mp4"));
            llm.stream("rendszer", " a mai nap", history, "folyamatos", List.of(), Map.of()).blockLast();
            llm.streamSmart("rendszer", " a mai nap", history, "okos folyamatos").blockLast();
            return null;
        });

        assertSoftly(soft -> {
            soft.assertThat(recorder.calls()).hasSize(7);
            soft.assertThat(recorder.calls()).extracting(Call::method).containsExactly("complete", "completeSmart",
                "completeSmart", "complete", "complete", "stream", "streamSmart");
            soft.assertThat(recorder.calls().get(6).prompt()).contains("rendszer", "a mai nap", "korábbi",
                "okos folyamatos");
        });
    }
}
