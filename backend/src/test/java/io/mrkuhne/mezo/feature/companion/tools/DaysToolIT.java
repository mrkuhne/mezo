package io.mrkuhne.mezo.feature.companion.tools;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.lifelog.FactSamples;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import java.time.LocalDate;
import java.util.EnumSet;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.transaction.annotation.Transactional;

/** The chat can ask back any day of any kind, new kinds included, without a tool of their own (mezo-r36n9.585). */
@Transactional
@Import(FactSamples.class)
class DaysToolIT extends AbstractIntegrationTest {

    @Autowired private DayTools dayTools;
    @Autowired private FactSamples samples;
    @Autowired private OwnerToday ownerToday;

    private ToolContext ctx(UUID user) {
        return new ToolContext(Map.of(ToolContexts.USER_ID, user, ToolContexts.AUDIT, new ToolCallAudit(6, 10)));
    }

    @Test
    void aDayWeeksAgoIsToldWithEveryKindThatWasLogged() {
        LocalDate day = ownerToday.today().minusDays(40);
        for (FactType type : EnumSet.of(FactType.MEAL, FactType.WATER, FactType.SLEEP, FactType.SPORT)) {
            UUID user = samples.owner();
            samples.facts(day).get(type).accept(user);

            assertThat(dayTools.days(day, day, null, ctx(user))).as(type.name()).startsWith("Napok, " + day)
                .contains("\n- ").doesNotContain("Nincs bejegyzés");
        }
    }

    @Test
    void onlyTheKindsAskedForAreTold() {
        LocalDate day = ownerToday.today().minusDays(3);
        UUID user = samples.owner();
        samples.facts(day).get(FactType.WATER).accept(user);
        samples.facts(day).get(FactType.SLEEP).accept(user);

        String water = dayTools.days(day, day, List.of("víz"), ctx(user));

        assertThat(water).containsIgnoringCase("víz").doesNotContain("Alvás");
    }

    @Test
    void anUnknownKindIsAnsweredWithTheOnesThereAre() {
        LocalDate day = ownerToday.today();

        assertThat(dayTools.days(day, day, List.of("időjárás"), ctx(samples.owner())))
            .startsWith("Ismeretlen").contains("időjárás", "étkezés", "víz", "kihagyás");
    }

    @Test
    void aLongPeriodIsCutToTheLatestDaysAndSaysSo() {
        LocalDate today = ownerToday.today();

        assertThat(dayTools.days(today.minusDays(200), today, null, ctx(samples.owner())))
            .contains(today.minusDays(DayTools.MAX_DAYS - 1).toString()).contains("legfeljebb " + DayTools.MAX_DAYS);
    }

    @Test
    void theDatesMayComeInAnyOrderAndOneIsEnough() {
        LocalDate day = ownerToday.today().minusDays(5);
        UUID user = samples.owner();
        samples.facts(day).get(FactType.SLEEP).accept(user);

        assertThat(dayTools.days(day.plusDays(1), day, null, ctx(user))).contains("Alvás");
        assertThat(dayTools.days(day, null, null, ctx(user))).startsWith("Napok, " + day).contains("Alvás");
    }
}
