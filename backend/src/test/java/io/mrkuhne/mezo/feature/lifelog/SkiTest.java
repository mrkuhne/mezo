package io.mrkuhne.mezo.feature.lifelog;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.SoftAssertions.assertSoftly;

import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.context.ContextProfile;
import io.mrkuhne.mezo.feature.lifelog.context.RenderedContext;
import io.mrkuhne.mezo.feature.lifelog.fact.FactStatus;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import io.mrkuhne.mezo.feature.lifelog.service.LifeContext;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import java.time.LocalDate;
import java.util.Arrays;
import java.util.EnumMap;
import java.util.EnumSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.transaction.annotation.Transactional;

/**
 * Guard G4 of the common source (mezo-r36n9.585, spec §6). The owner went skiing without planning it, and the AI
 * features did not know. Here one example of everything he can log goes to every feature that writes about him: it is in
 * what the feature reads, or the feature's profile says why not. A new kind of fact or a new feature joins by itself.
 */
@Transactional
@Import(FactSamples.class)
class SkiTest extends AbstractIntegrationTest {

    /**
     * Numbers the seekers of patterns cannot look at yet. It may only get shorter: a new {@link Measure} needs a series
     * (Task 20 of the plan empties it).
     */
    private static final Set<Measure> WITHOUT_A_SERIES = EnumSet.of(Measure.KCAL_ESTIMATE, Measure.DURATION_MIN,
        Measure.SETS, Measure.ROUNDS, Measure.DISTANCE_M, Measure.AVG_HR, Measure.ALCOHOL, Measure.CAFFEINE,
        Measure.DONE, Measure.NEED_LEVEL, Measure.OUTCOME, Measure.CLOCK_HOUR, Measure.COUNT);

    @Autowired private LifeContext context;
    @Autowired private List<FactReader> factReaders;
    @Autowired private List<StandingReader> standingReaders;
    @Autowired private FactSamples samples;

    private final LocalDate today = LocalDate.now(FactSamples.ZONE);

    @Test
    void everyFactReachesEveryPersonalFeature() {
        var facts = samples.facts(today);
        assertThat(facts.keySet()).as("a kind of fact without an example").containsExactlyInAnyOrder(FactType.values());
        UUID owner = samples.owner();
        facts.values().forEach(sample -> sample.accept(owner));
        Map<FactType, List<String>> logged = new EnumMap<>(FactType.class);
        factReaders.forEach(r -> logged.put(r.type(),
            r.read(owner, today, today).stream().map(LifeFact::headline).toList()));

        assertSoftly(soft -> {
            logged.forEach((type, lines) -> soft.assertThat(lines).as(type + " example is read").isNotEmpty());
            personal().forEach(feature -> {
                ContextProfile profile = feature.profile().orElseThrow();
                RenderedContext read = context.assemble(owner, profile, today);
                soft.assertThat(read.complete()).as(feature + " got everything: " + read.omitted()).isTrue();
                logged.forEach((type, lines) -> lines.forEach(line -> {
                    if (profile.shows(type)) {
                        soft.assertThat(read.text()).as(feature + " reads " + type).contains(line);
                    } else {
                        soft.assertThat(read.text()).as(feature + " leaves out " + type).doesNotContain(line);
                    }
                }));
            });
        });
    }

    /** The status is not printed, so a plan has to say in its words that it has not happened (a calendar event is a time). */
    @Test
    void aPlanSaysThatItIsAPlan() {
        UUID owner = samples.owner();
        samples.facts(today).values().forEach(sample -> sample.accept(owner));

        assertThat(factReaders.stream().filter(r -> r.type() != FactType.CALENDAR_EVENT)
            .flatMap(r -> r.read(owner, today, today).stream()).filter(f -> f.status() == FactStatus.PLANNED))
            .isNotEmpty().allSatisfy(f -> assertThat(f.headline()).startsWith("Terv: "));
    }

    @Test
    void everyLongerLivedStateReachesEveryPersonalFeature() {
        var states = samples.standing(today);
        assertThat(states.keySet()).as("a state without an example").containsExactlyInAnyOrder(StandingType.values());
        UUID owner = samples.owner();
        states.values().forEach(sample -> sample.accept(owner));
        Map<StandingType, List<String>> held = new EnumMap<>(StandingType.class);
        standingReaders.forEach(r -> held.put(r.type(),
            r.read(owner, today).stream().map(StandingFact::headline).toList()));

        assertSoftly(soft -> {
            held.forEach((type, lines) -> soft.assertThat(lines).as(type + " example is read").isNotEmpty());
            personal().forEach(feature -> {
                ContextProfile profile = feature.profile().orElseThrow();
                String text = context.assemble(owner, profile, today).text();
                held.forEach((type, lines) -> lines.forEach(line -> {
                    if (profile.shows(type)) {
                        soft.assertThat(text).as(feature + " reads " + type).contains(line);
                    }
                }));
            });
        });
    }

    @Test
    void everyFeatureThatWritesAboutHimHasAProfile() {
        assertThat(personal()).hasSizeGreaterThan(40).allSatisfy(f -> assertThat(f.profile()).as(f.name()).isPresent());
    }

    @Test
    void everyMeasureHasASeries() {
        Set<Measure> without = EnumSet.allOf(Measure.class);
        without.removeAll(SERIES.keySet());

        assertThat(without).as("numbers nobody can look for a pattern in").isEqualTo(WITHOUT_A_SERIES);
    }

    private static List<AiFeature> personal() {
        return Arrays.stream(AiFeature.values()).filter(AiFeature::personal).toList();
    }

    /** Which series holds the number today; from Task 20 on the series itself says it. */
    private static final Map<Measure, MetricKey> SERIES = new EnumMap<>(Measure.class);

    static {
        SERIES.put(Measure.KCAL, MetricKey.DAILY_KCAL);
        SERIES.put(Measure.PROTEIN_G, MetricKey.DAILY_PROTEIN_G);
        SERIES.put(Measure.CARBS_G, MetricKey.DAILY_CARBS_G);
        SERIES.put(Measure.FAT_G, MetricKey.DAILY_FAT_G);
        SERIES.put(Measure.FIBER_G, MetricKey.DAILY_FIBER_G);
        SERIES.put(Measure.SUGAR_G, MetricKey.DAILY_SUGAR_G);
        SERIES.put(Measure.SALT_G, MetricKey.DAILY_SALT_G);
        SERIES.put(Measure.NOVA_KNOWN_KCAL, MetricKey.NOVA4_KCAL_PCT);
        SERIES.put(Measure.NOVA4_KCAL, MetricKey.NOVA4_KCAL_PCT);
        SERIES.put(Measure.MEAL_SCORE, MetricKey.MEAL_SCORE);
        SERIES.put(Measure.WATER_ML, MetricKey.DAILY_WATER_ML);
        SERIES.put(Measure.DOSE, MetricKey.MEDICATION_DOSE_MG);
        SERIES.put(Measure.WEIGHT_KG, MetricKey.WEIGHT_DELTA_KG);
        SERIES.put(Measure.SLEEP_H, MetricKey.SLEEP_DURATION_H);
        SERIES.put(Measure.SLEEP_QUALITY, MetricKey.SLEEP_QUALITY);
        SERIES.put(Measure.AWAKENINGS, MetricKey.SLEEP_AWAKENINGS);
        SERIES.put(Measure.BEDTIME_HOUR, MetricKey.BEDTIME_HOUR);
        SERIES.put(Measure.WAKEUP_HOUR, MetricKey.WAKEUP_HOUR);
        SERIES.put(Measure.ENERGY, MetricKey.CHECKIN_ENERGY);
        SERIES.put(Measure.MOOD, MetricKey.CHECKIN_MOOD);
        SERIES.put(Measure.STRESS, MetricKey.CHECKIN_STRESS);
        SERIES.put(Measure.BODY, MetricKey.CHECKIN_BODY);
        SERIES.put(Measure.MENTAL, MetricKey.CHECKIN_MENTAL);
        SERIES.put(Measure.RESTED, MetricKey.CHECKIN_RESTED);
        SERIES.put(Measure.SORENESS, MetricKey.CHECKIN_SORENESS);
        SERIES.put(Measure.PAIN, MetricKey.CHECKIN_PAIN);
        SERIES.put(Measure.MOTIVATION, MetricKey.CHECKIN_MOTIVATION);
        SERIES.put(Measure.HUNGER, MetricKey.CHECKIN_HUNGER);
        SERIES.put(Measure.CRAVING, MetricKey.CHECKIN_CRAVING);
        SERIES.put(Measure.DIGESTION, MetricKey.CHECKIN_DIGESTION);
        SERIES.put(Measure.CONNECTION, MetricKey.CHECKIN_CONNECTION);
        SERIES.put(Measure.DAY_RATING, MetricKey.CHECKIN_DAY);
        SERIES.put(Measure.RPE, MetricKey.TRAINING_RPE);
        SERIES.put(Measure.SHOULDER_STRAIN, MetricKey.SHOULDER_STRAIN);
        SERIES.put(Measure.VOLUME_KG, MetricKey.GYM_VOLUME_KG);
        SERIES.put(Measure.WORKLOAD, MetricKey.GYM_WORKLOAD);
        SERIES.put(Measure.JOINT_PAIN, MetricKey.GYM_JOINT_PAIN);
        SERIES.put(Measure.HR_RECOVERY_S, MetricKey.RUN_HR_RECOVERY_S);
        SERIES.put(Measure.STEPS, MetricKey.STEPS);
        SERIES.put(Measure.RESTING_HR, MetricKey.RESTING_HR);
        SERIES.put(Measure.ACTIVE_KCAL, MetricKey.ACTIVE_KCAL);
        SERIES.put(Measure.EXERCISE_MIN, MetricKey.EXERCISE_MIN);
        SERIES.put(Measure.HRV_MS, MetricKey.HRV_MS);
    }
}
