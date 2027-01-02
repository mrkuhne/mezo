package io.mrkuhne.mezo.feature.lifelog;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.ai.FreshnessPolicy;
import io.mrkuhne.mezo.feature.lifelog.context.ContextProfile;
import io.mrkuhne.mezo.feature.lifelog.context.Detail;
import io.mrkuhne.mezo.feature.lifelog.context.Window;
import io.mrkuhne.mezo.feature.lifelog.fact.Certainty;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFinding;
import io.mrkuhne.mezo.feature.lifelog.port.FindingReader;
import io.mrkuhne.mezo.feature.lifelog.service.FindingShelf;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.UUID;
import java.util.stream.IntStream;
import org.junit.jupiter.api.Test;

/** How the shelf tells what Atlas concluded earlier; {@link FindingShelfIT} checks what its readers put on it. */
class FindingShelfTest {

    private static final LocalDate DAY = LocalDate.of(2026, 6, 10);
    private static final ContextProfile PROFILE = ContextProfile.of("test").window(Window.TODAY, Detail.FULL);

    private final UUID user = UUID.randomUUID();
    private final List<LifeFinding> found = new ArrayList<>();
    private final List<LocalDate> askedFrom = new ArrayList<>();

    @Test
    void eachLineNamesSourcePeriodCertainty() {
        found.add(finding(FindingType.PATTERN, "Késői edzés után kevesebbet alszol", "mintakereső", DAY.minusDays(40),
            null, Certainty.CONFIRMED));
        found.add(finding(FindingType.PREDICTION, "7 óra fölött lesz az alvás", "heti jóslat", DAY.minusDays(2),
            DAY.plusDays(4), Certainty.OPEN));
        found.add(finding(FindingType.OBSERVATION, "Háromszor maradt ki a reggeli", "Dietetikus", DAY.minusDays(1),
            DAY.minusDays(1), Certainty.LIKELY));

        assertThat(render(PROFILE)).contains(
            "- összefüggés (mintakereső · május 1. óta · megerősített): Késői edzés után kevesebbet alszol",
            "- jóslat (heti jóslat · június 8. – június 14. · még nyitott): 7 óra fölött lesz az alvás",
            "- szakértői megfigyelés (Dietetikus · tegnap · valószínű): Háromszor maradt ki a reggeli");
    }

    @Test
    void conclusionsAndTextsHeHasReadStandInTwoBlocks() {
        found.add(finding(FindingType.PATTERN, "Összefüggés", "mintakereső", DAY, null, Certainty.CONFIRMED));
        found.add(finding(FindingType.MESSAGE, "Jó reggelt, ma könnyebb nap jön.", "reggeli üzenet", DAY, DAY,
            Certainty.TOLD));

        String text = render(PROFILE);

        assertThat(text).contains("következtetés, nem tény").contains(FindingShelf.SAID_HEADER);
        assertThat(text.indexOf("Összefüggés")).isLessThan(text.indexOf(FindingShelf.SAID_HEADER));
        assertThat(text.indexOf("Jó reggelt")).isGreaterThan(text.indexOf(FindingShelf.SAID_HEADER));
        assertThat(text).contains("- üzenet (reggeli üzenet · ma): Jó reggelt, ma könnyebb nap jön.");
    }

    @Test
    void nothingFoundNothingSaid() {
        assertThat(render(PROFILE)).isEmpty();
    }

    @Test
    void aFeatureLeavesOutWhatItHasFromElsewhere() {
        found.add(finding(FindingType.PATTERN, "Összefüggés", "mintakereső", DAY, null, Certainty.CONFIRMED));
        found.add(finding(FindingType.EFFECT, "Együttjárás", "számolás", DAY, null, Certainty.COMPUTED));

        assertThat(render(PROFILE.exclude(FindingType.PATTERN, "numbered in the prompt")))
            .contains("Együttjárás").doesNotContain("Összefüggés");
        assertThat(render(PROFILE.withoutFindings("it learns"))).isEmpty();
    }

    /** What is about somebody else follows the rule of the mentions: Atlas never brings up a person first. */
    @Test
    void aPersonComesUpOnlyWhereMentionsDo() {
        found.add(finding(FindingType.EFFECT, "Anna napjain nyugodtabb vagy", "számolás", DAY, null,
            Certainty.COMPUTED).aboutSomebody());

        assertThat(render(PROFILE)).contains("Anna");
        assertThat(render(PROFILE.exclude(FactType.MENTION, "never first"))).isEmpty();
        assertThat(render(PROFILE.withoutIntimate("a plan"))).isEmpty();
    }

    @Test
    void oneKindCannotCrowdOutTheRest() {
        IntStream.range(0, 12).forEach(i -> found.add(finding(FindingType.PATTERN, "Összefüggés " + i, "mintakereső",
            DAY, null, Certainty.CONFIRMED)));
        found.add(finding(FindingType.SIGNAL, "Alvásadósság", "jelzőrendszer", DAY, DAY, Certainty.COMPUTED));

        String text = render(PROFILE);

        assertThat(text.lines().filter(line -> line.contains("Összefüggés"))).hasSize(5).first().asString()
            .contains("Összefüggés 0");
        assertThat(text).contains("Alvásadósság");
    }

    @Test
    void aSourceThatFailsCostsOnlyItsOwnLines() {
        found.add(finding(FindingType.SIGNAL, "Alvásadósság", "jelzőrendszer", DAY, DAY, Certainty.COMPUTED));
        FindingReader broken = reader(FindingType.PATTERN, () -> {
            throw new IllegalStateException("down");
        });

        assertThat(new FindingShelf(List.of(broken, reader(FindingType.SIGNAL, this::signals)))
            .render(user, PROFILE, DAY)).contains("Alvásadósság").doesNotContain("down");
    }

    @Test
    void eachKindIsReadAsFarBackAsItStaysTrue() {
        render(PROFILE);

        assertThat(askedFrom).containsExactlyElementsOf(
            Arrays.stream(FindingType.values()).map(type -> DAY.minusDays(type.daysBack())).toList());
    }

    /** Spec §5.3, rule 1: a finding is never evidence, and a memory must not hand one back as a fact. */
    @Test
    void whatLearnsAndWhatRemembersGetsNoFinding() {
        assertThat(AiFeature.values()).filteredOn(AiFeature::personal)
            .filteredOn(f -> f.policy() instanceof FreshnessPolicy.Recomputed
                || List.of(AiFeature.DAILY_SUMMARY, AiFeature.WEEKLY_SUMMARY, AiFeature.MONTHLY_SUMMARY,
                    AiFeature.QUARTERLY).contains(f))
            .isNotEmpty()
            .allSatisfy(f -> assertThat(FindingType.values()).as(f.name())
                .noneMatch(f.profile().orElseThrow()::shows));
    }

    @Test
    void everyKindReachesAFeature() {
        assertThat(FindingType.values()).allSatisfy(type -> assertThat(AiFeature.values()).as(type.name())
            .filteredOn(AiFeature::personal).anyMatch(f -> f.profile().orElseThrow().shows(type)));
    }

    private String render(ContextProfile profile) {
        List<FindingReader> readers = Arrays.stream(FindingType.values())
            .map(type -> reader(type, () -> found.stream().filter(f -> f.type() == type).toList())).toList();
        return new FindingShelf(readers).render(user, profile, DAY);
    }

    private List<LifeFinding> signals() {
        return found;
    }

    private FindingReader reader(FindingType type, java.util.function.Supplier<List<LifeFinding>> lines) {
        return new FindingReader() {
            @Override
            public FindingType type() {
                return type;
            }

            @Override
            public List<LifeFinding> read(UUID owner, LocalDate from, LocalDate to) {
                askedFrom.add(from);
                assertThat(to).isEqualTo(DAY);
                return lines.get();
            }
        };
    }

    private static LifeFinding finding(FindingType type, String headline, String source, LocalDate from, LocalDate to,
                                       Certainty certainty) {
        return LifeFinding.of(type, UUID.randomUUID(), headline, source, from, to, certainty);
    }
}
