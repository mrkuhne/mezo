package io.mrkuhne.mezo.feature.companion.context;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.LocalDate;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

class QueryIntentTest {

    private static final LocalDate TODAY = LocalDate.of(2026, 12, 23);

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
            "Hol dolgoztam korábban?|true", "Régen mennyit futottam?|true", "Where did I use to work back then?|true",
            "What was my goal previously?|true", "Mit ettem múlt héten?|true", "Hol dolgozom?|false",
            "Mi a célom?|false", "What should I eat before training?|false", "Mit egyek edzés előtt?|false",
            "Mi foglalkoztat mostanában?|false"
    })
    void testOf_shouldTellPastFromNow_whenTheQuestionSaysSo(String question, boolean historical) {
        assertThat(QueryIntent.of(question, TODAY).historical()).isEqualTo(historical);
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
            "Mit edzettem?|edzes", "Mit egyek vacsorára?|etkezes", "Hogy aludtam?|alvas", "Mi a munkám?|munka",
            "How is my training?|edzes", "What's for dinner?|etkezes"
    })
    void testOf_shouldNameTheTopic_whenAWordShowsIt(String question, String topic) {
        assertThat(QueryIntent.of(question, TODAY).topics()).containsExactly(topic);
    }

    @Test
    void testHardWindow_shouldBeADayWider_whenThePeriodIsExplicit() {
        assertThat(QueryIntent.of("Mit ettem tegnap?", TODAY).hardWindow()).contains(
                new DateWindow(LocalDate.of(2026, 12, 21), LocalDate.of(2026, 12, 23), true));
        assertThat(QueryIntent.of("Hogy vagyok mostanában?", TODAY).hardWindow()).isEmpty();
        assertThat(QueryIntent.of(" ", TODAY)).isEqualTo(QueryIntent.NONE);
    }
}
