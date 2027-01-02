package io.mrkuhne.mezo.feature.boop;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.boop.service.BoopBriefService;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.lifelog.FactSamples;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;
import java.util.stream.Stream;
import org.junit.jupiter.api.DynamicTest;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.TestFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

/**
 * What the words of Ma were written from before the common source they are still written from (mezo-r36n9.585,
 * Task 14): one row per line of the old prompt that told something logged, plus the kinds it never told. The worked-out
 * lines (scores, usual values, targets, Ütközés, Kapacitás) are pinned by {@code BoopPromptsTest}.
 * Not {@code @Transactional}: the common source reads outside the caller's transaction.
 */
@ActiveProfiles("companion-fake")
@Import(FactSamples.class)
class BoopBriefParityIT extends AbstractIntegrationTest {

    private static final LocalDate DAY = LocalDate.parse("2026-11-10");
    private static final Instant NOW = LocalDateTime.of(DAY, LocalTime.of(8, 30)).atZone(FactSamples.ZONE).toInstant();

    /** A line of the old prompt, or a kind it left out, and the words of the sample day that carry it. */
    private record Line(String name, FactType logged, List<String> told) {}

    private static final List<Line> LINES = List.of(
        new Line("[Étkezések]", FactType.MEAL, List.of("12:40", "kcal")),
        new Line("[Edzés]", FactType.PLANNED_SESSION, List.of("19:30")),
        new Line("[Sport]", FactType.SPORT_EVENT, List.of("21:00")),
        new Line("[Elvégzett mozgás ma]", FactType.SPORT, List.of("síelés")),
        new Line("[Naptár]", FactType.CALENDAR_EVENT, List.of("10:00")),
        new Line("[Mai fókusz]", FactType.INTENTION, List.of("Türelem")),
        new Line("víz, eddig nem volt", FactType.WATER, List.of("Víz: 0,7 l")),
        new Line("kiegészítő, eddig nem volt", FactType.SUPPLEMENT, List.of("Étrend-kiegészítő: Cink")),
        new Line("futás", FactType.RUN, List.of("Futás:")),
        new Line("az óra edzése, eddig nem volt", FactType.WATCH_WORKOUT, List.of("Az óra szerint: kerékpár")),
        new Line("kitöltés, eddig csak az iránya", FactType.CHECK_IN, List.of("08:00")));

    @Autowired private FactSamples samples;
    @Autowired private BoopBriefService service;
    @Autowired private FakeCompanionLlm model;
    @Autowired private JdbcTemplate jdbc;

    @TestFactory
    Stream<DynamicTest> everyLoggedLineOfTheOldPromptIsStillTold() {
        return LINES.stream().map(line -> DynamicTest.dynamicTest(line.name(), () -> {
            UUID user = samples.owner();
            samples.facts(DAY).get(line.logged()).accept(user);
            plannedBefore(DAY);

            assertThat(prompt(user)).contains(line.told());
        }));
    }

    @Test
    void yesterdaysMovementIsStillTold() {
        UUID user = samples.owner();
        samples.facts(DAY.minusDays(1)).get(FactType.SPORT).accept(user);

        assertThat(prompt(user)).contains("2026-11-09").contains("síelés");
    }

    @Test
    void creedSeasonAndRecoveryAreStillTold() {
        UUID user = samples.owner();
        for (StandingType type : List.of(StandingType.PROFILE, StandingType.CREED, StandingType.SEASON,
                StandingType.RECOVERY)) {
            samples.standing(DAY).get(type).accept(user);
        }

        assertThat(prompt(user)).contains("Lassan, de minden nap.").contains("évad: Őszi évad").contains("most is tart")
            .contains("1. nap");
    }

    /** Decision #69: the titles of his calendar may reach the model; as a quotation, since somebody else may have written them. */
    @Test
    void anEventIsToldWithItsTitleAsAQuotation() {
        UUID user = samples.owner();
        samples.facts(DAY).get(FactType.CALENDAR_EVENT).accept(user);

        assertThat(prompt(user)).contains("„Megbeszélés”");
    }

    /** Atlas never brings up a person first. */
    @Test
    void theWordsAreNotAboutThePeopleHeWroteAbout() {
        UUID user = samples.owner();
        samples.facts(DAY).get(FactType.MENTION).accept(user);

        assertThat(prompt(user)).doesNotContain("Anna").doesNotContain("Teszt említés");
    }

    /** The timetable is of the days since it was made; the sample is made now. */
    private void plannedBefore(LocalDate day) {
        jdbc.update("update sport_schedule_slot set created_at = ?", Timestamp.valueOf(day.minusDays(30).atStartOfDay()));
    }

    private String prompt(UUID user) {
        service.get(user, DAY, NOW);
        return model.lastUserMessage();
    }
}
