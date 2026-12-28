package io.mrkuhne.mezo.feature.companion.context;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.LocalDate;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

/** Fixed today: Wednesday, 23 December 2026. Invented sentences. */
class RelativeDatesTest {

    private static final LocalDate TODAY = LocalDate.of(2026, 12, 23);

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
            "Mit ettem tegnap?|2026-12-22|2026-12-22",
            "Mi volt tegnapelőtt?|2026-12-21|2026-12-21",
            "What did I eat the day before yesterday?|2026-12-21|2026-12-21",
            "How did I sleep last night?|2026-12-22|2026-12-23",
            "Mit ettem ma?|2026-12-23|2026-12-23",
            "Miről beszéltünk múlt héten?|2026-12-14|2026-12-20",
            "Miről beszéltünk az előző héten?|2026-12-14|2026-12-20",
            "What did I train last week?|2026-12-14|2026-12-20",
            "Hogy aludtam ezen a héten?|2026-12-21|2026-12-23",
            "Hogy ment a futás múlt hónapban?|2026-11-01|2026-11-30",
            "How was my running last month?|2026-11-01|2026-11-30",
            "Mi történt 3 napja?|2026-12-20|2026-12-20",
            "Mit mondtam három héttel ezelőtt?|2026-11-29|2026-12-05",
            "What did I say two months ago?|2026-10-08|2026-11-07",
            "Mit ettem az elmúlt 5 napban?|2026-12-18|2026-12-23",
            "Mit edzettem kedden?|2026-12-22|2026-12-22",
            "Mit edzettem szerdán?|2026-12-16|2026-12-16",
            "Mit edzettem múlt kedden?|2026-12-15|2026-12-22",
            "What did I say on Friday?|2026-12-18|2026-12-18",
            "Hol voltam vasárnap?|2026-12-20|2026-12-20",
            "Mit csináltam a hétvégén?|2026-12-19|2026-12-20",
            "Hogy aludtam márciusban?|2026-03-01|2026-03-31",
            "How did I sleep in March?|2026-03-01|2026-03-31",
            "Mennyit futottam nyáron?|2026-06-01|2026-08-31",
            "Mennyit futottam tavaly nyáron?|2025-06-01|2025-08-31",
            "Mennyit futottam télen?|2026-12-01|2026-12-23",
            "Mennyit futottam idén?|2026-01-01|2026-12-23",
            "Mi volt tavaly?|2025-01-01|2025-12-31",
            "Mi volt 2026-12-14-én?|2026-12-14|2026-12-14",
            "Mi volt 12. 14-én?|2026-12-14|2026-12-14",
            "Mi volt 12. 14.?|2026-12-14|2026-12-14",
            "Mi volt december 28-án?|2025-12-28|2025-12-28",
            "Mi történt 2025 novemberében?|2025-11-01|2025-11-30",
            "What happened on December 14th?|2026-12-14|2026-12-14",
            "Mennyit futottam múlt télen?|2025-12-01|2026-02-28",
            "How much did I run last winter?|2025-12-01|2026-02-28",
            "Mi volt múlt decemberben?|2025-12-01|2025-12-31", "What did I say last December?|2025-12-01|2025-12-31",
            "Mi volt múlt novemberben?|2026-11-01|2026-11-30", "Mennyit futottam múlt nyáron?|2026-06-01|2026-08-31",
            "Mennyit futottam 2025-ben?|2025-01-01|2025-12-31", "What did I weigh in 2025?|2025-01-01|2025-12-31",
            "In 2025 what was my goal?|2025-01-01|2025-12-31", "Mit ettetek tegnap?|2026-12-22|2026-12-22",
            "Mit olvastam tegnap?|2026-12-22|2026-12-22", "What have I skipped today?|2026-12-23|2026-12-23"
    })
    void testFind_shouldNameThePeriod_whenThePhraseIsExplicit(String question, LocalDate from, LocalDate to) {
        assertThat(RelativeDates.find(question, TODAY)).contains(new DateWindow(from, to, true));
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
            "Mi foglalkoztat mostanában?|2026-11-23|2026-12-23",
            "Hogy vagyok a napokban?|2026-12-09|2026-12-23",
            "How have I been lately?|2026-11-23|2026-12-23",
            "Két hete fáj a vállam, mit tegyek?|2026-12-06|2026-12-12",
            "Tegnap óta fáj a fejem|2026-12-22|2026-12-23",
            "Mit egyek ma?|2026-12-23|2026-12-23", "I'm tired today, what should I train?|2026-12-23|2026-12-23",
            "Milyen étel lenne jó ma edzés előtt?|2026-12-23|2026-12-23", "Milyen ital jó ma?|2026-12-23|2026-12-23",
            "What speed is good today?|2026-12-23|2026-12-23", "I'm stressed today|2026-12-23|2026-12-23",
            "Tegnap rosszul aludtam, mit eddzek ma?|2026-12-22|2026-12-23",
            "I slept badly last night, can I lift?|2026-12-22|2026-12-23",
            "Kedden mit eddzek?|2026-12-22|2026-12-22",
            "Hogy szoktam aludni márciusban?|2026-03-01|2026-03-31"
    })
    void testFind_shouldOnlyHint_whenThePhraseIsVagueOrNotAboutThePast(String question, LocalDate from, LocalDate to) {
        assertThat(RelativeDates.find(question, TODAY)).contains(new DateWindow(from, to, false));
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
            "Mit eddzek jövő héten?", "Mit eddzek jövő kedden?", "What should I train next week?", "Mit egyek holnap?",
            "Szeretem a kávét", "Mi az a kreatin?", "May I eat pizza?", "Mi volt 2026-02-31-én?", "Minden kedden futok",
            "Mi a hét legjobb edzése?", "How much protein in 2000 kcal?", "How far is it in 2000 steps?", "3.5 kg-ot fogytam", "Futottam 12.5 km-t"
    })
    void testFind_shouldFindNothing_whenNoPastPeriodIsNamed(String question) {
        assertThat(RelativeDates.find(question, TODAY)).isEmpty();
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
            "2027-01-01|Mi volt tegnap?|2026-12-31|2026-12-31",
            "2027-01-04|Mi volt múlt héten?|2026-12-28|2027-01-03",
            "2027-01-15|Mi volt múlt hónapban?|2026-12-01|2026-12-31",
            "2027-01-15|Mennyit futottam télen?|2026-12-01|2027-01-15",
            "2027-03-31|Mi volt múlt hónapban?|2027-02-01|2027-02-28",
            "2026-12-20|Mit csináltam a hétvégén?|2026-12-19|2026-12-20",
            "2026-12-19|Mit csináltam múlt hétvégén?|2026-12-12|2026-12-13",
            "2026-12-20|What did I do last weekend?|2026-12-12|2026-12-13",
            "2026-12-21|Mit csináltam múlt hétvégén?|2026-12-19|2026-12-20",
            "2026-12-21|Mit edzettem vasárnap?|2026-12-20|2026-12-20"
    })
    void testFind_shouldCrossTheEdge_whenTheYearOrMonthTurns(LocalDate today, String question, LocalDate from, LocalDate to) {
        assertThat(RelativeDates.find(question, today)).contains(new DateWindow(from, to, true));
    }

    @Test
    void testFind_shouldCoverBoth_whenTwoPeriodsAreNamed() {
        assertThat(RelativeDates.find("Mi változott 2026-12-01 és 2026-12-10 között? Mit ettem akkor?", TODAY))
                .contains(new DateWindow(LocalDate.of(2026, 12, 1), LocalDate.of(2026, 12, 10), true));
    }

    @Test
    void testFind_shouldBeEmpty_whenThereIsNothingToRead() {
        assertThat(RelativeDates.find(null, TODAY)).isEmpty();
        assertThat(RelativeDates.find(" ", TODAY)).isEmpty();
    }
}
