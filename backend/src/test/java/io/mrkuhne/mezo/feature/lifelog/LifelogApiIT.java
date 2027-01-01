package io.mrkuhne.mezo.feature.lifelog;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.DayVersion;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.service.AiOutputStates;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;

/** The phone learns from one light question which days are worth reading again (mezo-r36n9.585). */
@Import(FactSamples.class)
class LifelogApiIT extends ApiIntegrationTest {

    private static final LocalDate DAY = LocalDate.of(2026, 6, 10); // a Wednesday

    @Autowired private FactSamples samples;
    @Autowired private AiOutputStates texts;
    @Autowired private JdbcTemplate jdbc;

    private Map<LocalDate, String> versions(RegisteredUser user, LocalDate from, LocalDate to) {
        List<DayVersion> days = getForList("/api/lifelog/versions?from=" + from + "&to=" + to, user.headers(),
            HttpStatus.OK, DayVersion.class);
        assertThat(days).extracting(DayVersion::getDate).isSorted();
        return days.stream().collect(Collectors.toMap(DayVersion::getDate, DayVersion::getVersion));
    }

    @Test
    void versionMovesOnLogAndOnRewrite() {
        RegisteredUser user = registerUser("versions");
        assertThat(versions(user, DAY, DAY)).isEmpty();

        samples.facts(DAY).get(FactType.WATER).accept(user.id());
        Map<LocalDate, String> logged = versions(user, DAY.minusDays(1), DAY);
        assertThat(logged).as("only the day of the log").containsOnlyKeys(DAY);
        assertThat(versions(user, DAY, DAY)).as("nothing happened").isEqualTo(logged);

        jdbc.update("delete from water_log where created_by = ?", user.id());
        Map<LocalDate, String> deleted = versions(user, DAY, DAY);
        assertThat(deleted.get(DAY)).isNotEqualTo(logged.get(DAY));

        texts.written(user.id(), AiFeature.DAY_REVIEW, DAY, "facts");
        Map<LocalDate, String> written = versions(user, DAY, DAY);
        assertThat(written.get(DAY)).isNotEqualTo(deleted.get(DAY));

        texts.written(user.id(), AiFeature.DAY_REVIEW, DAY, "other facts");
        assertThat(versions(user, DAY, DAY).get(DAY)).isNotEqualTo(written.get(DAY));
    }

    @Test
    void aTextOfAWeekMovesEveryDayOfIt() {
        RegisteredUser user = registerUser("weekly");

        texts.written(user.id(), AiFeature.WEEKLY_REVIEW, DAY.minusDays(2), "facts");

        assertThat(versions(user, DAY.minusDays(3), DAY.plusDays(5)))
            .containsOnlyKeys(DAY.minusDays(2).datesUntil(DAY.plusDays(5)).toList());
    }

    @Test
    void whatHasNoDayMovesEveryDay() {
        RegisteredUser user = registerUser("standing");

        samples.standing(DAY).get(StandingType.TRAINING_TIMES).accept(user.id());

        assertThat(versions(user, DAY, DAY.plusDays(1))).containsOnlyKeys(DAY, DAY.plusDays(1));
    }

    @Test
    void versionIsOnlyMine() {
        RegisteredUser user = registerUser("mine");
        samples.facts(DAY).get(FactType.WATER).accept(registerUser("other").id());

        assertThat(versions(user, DAY, DAY)).isEmpty();
    }

    @Test
    void aRangeThatIsTurnedOrTooLongIsRefused() {
        RegisteredUser user = registerUser("range");

        assertThat(versions(user, DAY, DAY.plusDays(61))).isEmpty();
        for (LocalDate to : List.of(DAY.minusDays(1), DAY.plusDays(62))) {
            assertHasFieldError(getForBody("/api/lifelog/versions?from=" + DAY + "&to=" + to, user.headers(),
                HttpStatus.BAD_REQUEST, String.class), "to", "VALIDATION_INVALID_VALUE");
        }
    }
}
