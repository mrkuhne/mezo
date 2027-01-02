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
import java.util.stream.Collectors;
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
     * Numbers of their own kind nobody looks for a pattern in, with the reason. What is only planned did not happen, and
     * an experiment day is judged by the experiment itself. The evening close is counted through the check-in it writes.
     */
    private static final Set<FactType> NOT_IN_A_SERIES = EnumSet.of(FactType.CALENDAR_EVENT, FactType.SPORT_EVENT,
        FactType.PLANNED_SESSION, FactType.EXPERIMENT_DAY, FactType.DAY_CLOSE);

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

    /** The number half: what he logs as a number is there for the seekers of patterns, too. */
    @Test
    void everyMeasureHasASeries() {
        Set<Measure> without = EnumSet.allOf(Measure.class);
        Arrays.stream(MetricKey.values()).forEach(key -> without.removeAll(key.reading().measures()));

        assertThat(without).as("numbers nobody can look for a pattern in").isEmpty();
    }

    @Test
    void everyKindOfFactWithANumberArrivesInASeries() {
        UUID owner = samples.owner();
        samples.facts(today).values().forEach(sample -> sample.accept(owner));
        Set<FactType> withANumber = factReaders.stream().flatMap(r -> r.read(owner, today, today).stream())
            .filter(f -> !f.measures().isEmpty()).map(LifeFact::type).collect(Collectors.toSet());
        Set<FactType> read = Arrays.stream(MetricKey.values()).flatMap(key -> key.reading().types().stream())
            .collect(Collectors.toSet());

        assertThat(withANumber).contains(FactType.MEAL, FactType.DAY_MARKER, FactType.SUPPLEMENT);
        assertThat(withANumber).as("a number that no series reads").allSatisfy(type ->
            assertThat(read.contains(type) || NOT_IN_A_SERIES.contains(type)).as(type.name()).isTrue());
        assertThat(read).as("an exception that is no longer one").doesNotContainAnyElementsOf(NOT_IN_A_SERIES);
    }

    private static List<AiFeature> personal() {
        return Arrays.stream(AiFeature.values()).filter(AiFeature::personal).toList();
    }
}
