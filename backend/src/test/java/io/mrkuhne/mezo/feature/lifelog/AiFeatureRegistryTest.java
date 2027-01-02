package io.mrkuhne.mezo.feature.lifelog;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.feature.companion.flags.service.FlagKey;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.ai.DerivedOperation;
import io.mrkuhne.mezo.feature.lifelog.ai.FreshnessPolicy;
import io.mrkuhne.mezo.feature.lifelog.context.ContextProfile;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEntity;
import io.mrkuhne.mezo.feature.proactive.service.OneTimeQuestionService;
import io.mrkuhne.mezo.feature.proactive.service.SetupCheckService;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.io.IOException;
import java.lang.reflect.Field;
import java.lang.reflect.Modifier;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.List;
import java.util.Set;
import java.util.TreeSet;
import java.util.function.Predicate;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;
import org.springframework.boot.env.YamlPropertySourceLoader;
import org.springframework.core.env.EnumerablePropertySource;
import org.springframework.core.io.ClassPathResource;

/** G3: every AI call has a name, says what it sees of the owner's life, and how it stays true. */
class AiFeatureRegistryTest {

    /** Settings keyed by the label a call is stored under; the pricing tables are keyed by model. */
    private static final Set<String> NOT_BY_FEATURE = Set.of("models");

    @Test
    void everyStoredLabelIsAConstant() throws IOException {
        List<String> stored = lines("lifelog/ai-labels.txt");
        assertThat(stored).hasSizeGreaterThan(100);
        assertThat(stored).allSatisfy(label -> {
            String[] pair = label.split("/", 2);
            assertThat(AiFeature.of(pair[0], pair[1])).as(label).isPresent();
        });
    }

    @Test
    void noTwoConstantsShareALabel() {
        List<String> labels = labels().toList();
        assertThat(labels).doesNotHaveDuplicates();
    }

    @Test
    void everySettingsKeyMatchesAConstant() throws IOException {
        Set<String> known = Stream.concat(labels(), Arrays.stream(AiFeature.values()).map(AiFeature::feature))
            .collect(Collectors.toSet());
        Set<String> keys = settingsKeys();
        assertThat(keys).contains("throttled-features: proactive_memoir", "exempt-features: admin_replay",
            "feature-styles: day_review/narrate");
        assertThat(keys.stream().filter(key -> !known.contains(key.substring(key.indexOf(": ") + 2))))
            .as("settings of an AI feature nobody has").isEmpty();
    }

    @Test
    void everyStrictAnswerFormBelongsToAConstant() throws IOException {
        for (String feature : List.of("recipe_breakdown", "meal_draft")) {
            assertThat(new ClassPathResource("llm-schema/" + feature + ".json").exists()).as(feature).isTrue();
            assertThat(Arrays.stream(AiFeature.values()).map(AiFeature::feature)).contains(feature);
        }
    }

    @Test
    void unknownOperationIsRefused() {
        assertThatThrownBy(() -> LlmCallContext.of(AiFeature.MEMOIR, "regenerate"))
            .isInstanceOf(SystemRuntimeErrorException.class);
        assertThatThrownBy(() -> LlmCallContext.of(AiFeature.CHAT))
            .as("a feature with several operations must say which").isInstanceOf(SystemRuntimeErrorException.class);
        assertThat(LlmCallContext.of(AiFeature.MEMOIR)).hasToString("proactive_memoir/generate");
    }

    @Test
    void aHelperCallIsBilledToItsCaller() {
        LlmCallContext caller = LlmCallContext.of(AiFeature.DAY_REVIEW, "narrate");
        assertThat(caller.derived(DerivedOperation.SECOND_LOOK)).hasToString("day_review/narrate+second_look");
        assertThat(LlmCallContext.of(AiFeature.MESSAGE, "sleep").derived(DerivedOperation.MEMORY, "policy", null)
            .operation()).isEqualTo("sleep_memory");
        assertThat(LlmCallContext.of(AiFeature.MESSAGE, "sleep").derived(DerivedOperation.MEMORY_READ).operation())
            .isEqualTo("sleep_memory_read");
        assertThat(LlmCallContext.of(AiFeature.SECOND_LOOK).operation()).isNull();
    }

    @Test
    void adviceOperationsEqualTheFlagKeys() {
        Set<String> keys = constants(FlagKey.class, name -> !name.startsWith("SOURCE_"));
        keys.addAll(constants(SetupCheckService.class, name -> name.startsWith("CHECK_")));
        keys.addAll(constants(OneTimeQuestionService.class, name -> name.startsWith("QUESTION_")));
        assertThat(keys).hasSizeGreaterThan(20);
        assertThat(AiFeature.ADVICE.operations()).containsExactlyInAnyOrderElementsOf(keys);
    }

    @Test
    void messageOperationsEqualTheKindsOfMessages() {
        Set<String> kinds = constants(CompanionMessageEntity.class, name -> name.startsWith("KIND_"));
        assertThat(AiFeature.MESSAGE.operations()).containsExactlyInAnyOrderElementsOf(kinds);
    }

    @Test
    void everyPersonalConstantHasAProfile() {
        assertThat(AiFeature.values()).allSatisfy(feature ->
            assertThat(feature.profile().isPresent()).as(feature.name()).isEqualTo(feature.personal()));
        List<String> names = Arrays.stream(AiFeature.values()).flatMap(f -> f.profile().stream())
            .map(ContextProfile::name).toList();
        assertThat(names).doesNotHaveDuplicates();
    }

    @Test
    void extractionAndSnapshotNameTheirReason() {
        assertThat(AiFeature.values()).allSatisfy(feature -> {
            if (feature.policy() instanceof FreshnessPolicy.Extraction extraction) {
                assertThat(extraction.reason()).as(feature.name()).hasSizeGreaterThan(15);
            }
            if (feature.policy() instanceof FreshnessPolicy.Snapshot snapshot) {
                assertThat(snapshot.reason()).as(feature.name()).hasSizeGreaterThan(15);
            }
        });
        assertThatThrownBy(() -> new FreshnessPolicy.Snapshot(" ")).isInstanceOf(SystemRuntimeErrorException.class);
        assertThatThrownBy(() -> new FreshnessPolicy.Extraction(null))
            .isInstanceOf(SystemRuntimeErrorException.class);
    }

    @Test
    void whatIsRewrittenLooksOnlyAtItsOwnPeriod() {
        assertThat(AiFeature.values()).filteredOn(f -> f.policy() instanceof FreshnessPolicy.Rewrite r && r.days() > 1)
            .hasSizeGreaterThan(6)
            .allSatisfy(feature -> assertThat(feature.profile().orElseThrow().watches(FactType.PLANNED_SESSION))
                .as(feature.name() + " would be rewritten when a timetable changes").isFalse())
            .allSatisfy(feature -> assertThat(feature.profile().orElseThrow().watches(FactType.DAILY_METRIC))
                .as(feature.name() + " would be rewritten each time the watch corrects an old day").isFalse());
    }

    /**
     * Measured in two rounds on the same sixty messages (mezo-r36n9.585): with other conclusions in front of it a
     * message held its facts less well and was not more useful. What he has read today still keeps it from repeating.
     */
    @Test
    void aDailyMessageKnowsWhatHeHasReadAndNoConclusions() {
        ContextProfile message = AiFeature.MESSAGE.profile().orElseThrow();
        assertThat(FindingType.values()).allSatisfy(type ->
            assertThat(message.shows(type)).as(type.name()).isEqualTo(type.said()));
    }

    @Test
    void forgottenMemoryCheckIsNamed() {
        assertThat(LlmCallContext.of(AiFeature.MEMORY_EMBEDDING, "forget_check"))
            .hasToString("embed_memory/forget_check");
        assertThat(labels()).noneMatch(label -> label.contains("unknown") || label.contains("unbound"));
    }

    @Test
    void moneyAndMailAreNeverStoredAndNeverMixed() {
        assertThat(AiFeature.values()).filteredOn(f -> !f.keepsPayload())
            .extracting(AiFeature::feature)
            .containsExactlyInAnyOrder("penz_sms", "penz_digest", "penz_proposal", "penz_weekly", "mail_classify",
                "mail_score", "mail_screen");
        assertThat(AiFeature.values()).filteredOn(f -> !f.keepsPayload())
            .noneMatch(AiFeature::personal);
        assertThat(LlmCallContext.of(AiFeature.MAIL_SCREEN).keepsPayload()).isFalse();
        assertThat(LlmCallContext.of(AiFeature.MEMOIR).keepsPayload()).isTrue();
    }

    /** A training plan, a recipe or the place of a supplement has nothing to do with whom he met. */
    @Test
    void aPlanningHelperIsNotToldAboutPeople() {
        List<AiFeature> planners = List.of(AiFeature.TRAINING_PLAN, AiFeature.TRAINING_TECHNIQUE,
            AiFeature.TRAINING_REVIEW, AiFeature.HABIT_SUGGESTION, AiFeature.LIFE_GOAL_SUGGESTION,
            AiFeature.RECIPE_WORKSHOP, AiFeature.RECIPE_CARD, AiFeature.SUPPLEMENT_PLACEMENT,
            AiFeature.MEAL_PLAN_CHECK);

        assertThat(planners).allSatisfy(planner -> {
            ContextProfile profile = planner.profile().orElseThrow();
            assertThat(profile.shows(FactType.MENTION)).as(planner + " is told whom he met").isFalse();
            assertThat(profile.showsPeople()).as(planner + " is told a finding about somebody").isFalse();
        });
    }

    /** What Atlas writes by itself never brings up somebody first; what answers him may. */
    @Test
    void whatTheExpertsOfferAndTheCauseFinderWriteDoesNotBringUpAPerson() {
        assertThat(List.of(AiFeature.EXPERT_EXPERIMENT, AiFeature.EXPERT_PREDICTION, AiFeature.DIAGNOSIS))
            .allSatisfy(f -> assertThat(f.profile().orElseThrow().showsPeople()).as(f + " brings up a person").isFalse());
        assertThat(AiFeature.CHARACTER_REPLY.profile().orElseThrow().showsPeople()).isTrue();
    }

    private static Stream<String> labels() {
        return Arrays.stream(AiFeature.values())
            .flatMap(f -> f.operations().stream().map(operation -> f.feature() + "/" + operation));
    }

    /** {@code group: key} for everything in application.yml that is keyed by, or lists, an AI feature. */
    private static Set<String> settingsKeys() throws IOException {
        Set<String> keys = new TreeSet<>();
        for (var source : new YamlPropertySourceLoader().load("application",
                new ClassPathResource("application.yml"))) {
            var properties = (EnumerablePropertySource<?>) source;
            for (String name : properties.getPropertyNames()) {
                assertThat(name).as("a key without brackets would be skipped by this test")
                    .doesNotContainPattern("\\.(feature-(models|styles)|request-timeouts|leading-system-messages)\\.");
                int open = name.lastIndexOf('[');
                if (open < 0) {
                    continue;
                }
                String group = name.substring(name.lastIndexOf('.', open) + 1, open);
                String key = name.substring(open + 1, name.indexOf(']', open));
                if (group.endsWith("-features")) {
                    keys.add(group + ": " + properties.getProperty(name));
                } else if (!key.chars().allMatch(Character::isDigit) && !NOT_BY_FEATURE.contains(group)) {
                    keys.add(group + ": " + key);
                }
            }
        }
        return keys;
    }

    private static List<String> lines(String resource) throws IOException {
        return new ClassPathResource(resource).getContentAsString(StandardCharsets.UTF_8).lines()
            .filter(line -> !line.isBlank() && !line.startsWith("#")).toList();
    }

    private static Set<String> constants(Class<?> holder, Predicate<String> named) {
        Set<String> values = new TreeSet<>();
        for (Field field : holder.getDeclaredFields()) {
            if (field.getType() == String.class && Modifier.isPublic(field.getModifiers())
                    && Modifier.isStatic(field.getModifiers()) && named.test(field.getName())) {
                try {
                    values.add((String) field.get(null));
                } catch (IllegalAccessException e) {
                    throw new AssertionError(field.getName(), e);
                }
            }
        }
        return values;
    }
}
