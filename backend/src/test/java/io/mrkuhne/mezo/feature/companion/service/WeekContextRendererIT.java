package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.lifelog.FactSamples;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import jakarta.persistence.EntityManager;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.transaction.annotation.Transactional;

/**
 * A conversation opened on a week or on a day of it knows what happened then, not only the week's numbers
 * (mezo-r36n9.585).
 */
@Transactional
@Import(FactSamples.class)
class WeekContextRendererIT extends AbstractIntegrationTest {

    @Autowired private WeekContextRenderer renderer;
    @Autowired private FactSamples samples;
    @Autowired private EntityManager em;

    private final LocalDate today = LocalDate.now(FactSamples.ZONE);
    private final LocalDate wednesday =
        today.minusWeeks(3).with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY)).plusDays(2);
    private UUID owner;

    @BeforeEach
    void owner() {
        owner = samples.owner();
    }

    private void logged(LocalDate day, FactType... types) {
        for (FactType type : types) {
            samples.facts(day).get(type).accept(owner);
        }
        em.flush();
    }

    private String week(LocalDate day, OpenAreas areas) {
        return renderer.render(owner, "week", day, today, areas, true);
    }

    @Test
    void anOldWeekIsToldWithWhatHappenedInIt() {
        logged(wednesday, FactType.MEAL, FactType.SPORT, FactType.JOURNAL);

        assertThat(week(wednesday, OpenAreas.ALL)).startsWith(WeekContextRenderer.HEADER)
            .contains("Heti összesítés: ", wednesday + ", szerda:\n", "12:40 ", "Mozgás: síelés", "Ma nehezen indult.")
            .doesNotContain("Csirkemell");
    }

    @Test
    void theChosenDayIsToldInDetail() {
        logged(wednesday, FactType.MEAL);

        assertThat(renderer.render(owner, "day", wednesday, today, OpenAreas.ALL, true))
            .contains("A KIJELÖLT NAP: " + wednesday, "Csirkemell");
    }

    @Test
    void whatTheConversationAlreadyHoldsIsNotToldAgain() {
        logged(today, FactType.MEAL);

        assertThat(week(today, OpenAreas.ALL)).contains("Heti összesítés: ").doesNotContain("12:40 ");
        assertThat(renderer.render(owner, "day", today, today, OpenAreas.ALL, true)).doesNotContain("Csirkemell");
    }

    @Test
    void aChosenDayOfTheLastWeekIsToldInDetailToo() {
        logged(today.minusDays(1), FactType.MEAL);

        assertThat(renderer.render(owner, "day", today.minusDays(1), today, OpenAreas.ALL, true)).contains("Csirkemell");
    }

    @Test
    void hisClosedWordsStayClosed() {
        logged(wednesday, FactType.MENTION);

        assertThat(week(wednesday, OpenAreas.NONE)).contains(SensitivityGate.CLOSED_PART)
            .doesNotContain("Teszt említés.");
        assertThat(week(wednesday, OpenAreas.ALL)).doesNotContain(SensitivityGate.CLOSED_PART);
    }
}
