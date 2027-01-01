package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.service.ChatDay;
import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.feature.lifelog.FactSamples;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import java.util.stream.Stream;
import org.junit.jupiter.api.DynamicTest;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.TestFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.transaction.annotation.Transactional;

/**
 * What the chat knew of the day before the common source it still knows (mezo-r36n9.585, Task 14): one row per line of the
 * retired {@code BoopDayContext}, with what that line said about the sample day, plus the four kinds of fact the old block
 * never told.
 */
@Transactional
@Import(FactSamples.class)
class ChatDayParityIT extends AbstractIntegrationTest {

    /** A line of the old block, or a kind it left out, and the words of the sample day that carry it. */
    private record Line(String name, List<FactType> logged, List<String> told) {}

    private static final List<Line> OLD = List.of(
        new Line("Alvás ma éjjel", List.of(FactType.SLEEP), List.of("7 óra")),
        new Line("Óra: pulzus, lépés", List.of(FactType.DAILY_METRIC), List.of("8 432 lépés", "nyugalmi pulzus 58")),
        new Line("Kitöltések ma", List.of(FactType.CHECK_IN), List.of("08:00")),
        new Line("A nap célja", List.of(FactType.INTENTION), List.of("Türelem")),
        new Line("Edzés ma, terv", List.of(FactType.PLANNED_SESSION), List.of("19:30", "90 perc")),
        new Line("Egyszeri sportesemény", List.of(FactType.SPORT_EVENT), List.of("21:00", "45 perc")),
        new Line("Elvégzett mozgás ma", List.of(FactType.SPORT, FactType.GYM), List.of("síelés")),
        new Line("Étkezés eddig", List.of(FactType.MEAL), List.of("12:40", "kcal", "fehérje")),
        new Line("Naptár", List.of(FactType.CALENDAR_EVENT), List.of("10:00", "Naptári elfoglaltság")),
        new Line("Súly", List.of(FactType.WEIGHT), List.of("81,2 kg")));

    private static final List<Line> NEW = List.of(
        new Line("Víz", List.of(FactType.WATER), List.of("Víz: 0,7 l")),
        new Line("Kiegészítő", List.of(FactType.SUPPLEMENT), List.of("Étrend-kiegészítő: Cink")),
        new Line("Futás", List.of(FactType.RUN), List.of("Futás:")),
        new Line("Az óra edzése", List.of(FactType.WATCH_WORKOUT), List.of("Az óra szerint: kerékpár, 32 perc")));

    @Autowired private FactSamples samples;
    @Autowired private ChatDay chatDay;

    private final LocalDate today = LocalDate.now(FactSamples.ZONE);

    /** The facts reach back a week, the chain counts a month. */
    @Test
    void theHabitsOfTheMonthAreStillCounted() {
        UUID user = samples.owner();

        assertThat(chatDay.render(chatDay.read(user, today), OpenAreas.ALL))
            .contains("[Napi gyakorlat] szokás-lánc: reggeli 0, esti 0 tökéletes nap (30 nap)");
    }

    /** Kihagyás S3: a sick day has no calorie target to print, only what was eaten. */
    @Test
    void aSickDayHasNoTarget() {
        UUID user = samples.owner();
        samples.facts(today).get(FactType.MEAL).accept(user);
        samples.standing(today).get(StandingType.RECOVERY).accept(user);

        ChatDay.Day day = chatDay.read(user, today);

        assertThat(chatDay.render(day, OpenAreas.ALL)).contains("Étkezés eddig: 1 étkezés").doesNotContain("(cél ");
        assertThat(chatDay.chips(day)).filteredOn(c -> c.key().equals("fuel")).singleElement()
            .satisfies(c -> assertThat(c.sub()).isNull());
    }

    @TestFactory
    Stream<DynamicTest> everyLineOfTheOldBlockIsStillTold() {
        return Stream.concat(OLD.stream(), NEW.stream()).map(line -> DynamicTest.dynamicTest(line.name(), () -> {
            UUID user = samples.owner();
            line.logged().forEach(type -> samples.facts(today).get(type).accept(user));

            String block = chatDay.render(chatDay.read(user, today), OpenAreas.ALL);

            assertThat(block).contains(line.told());
        }));
    }
}
