package io.mrkuhne.mezo.feature.character.service.szakertok;

import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;
import java.time.LocalDate;
import org.junit.jupiter.api.Test;

/** The wording of a new prediction's deadline line and its threshold (Szakértők S3). */
class SzakertokDeadlineTest {

    private static final LocalDate TODAY = LocalDate.of(2026, 12, 10);

    @Test
    void testDeadline_shouldSayTomorrowEvening_whenNextDay() {
        assertThat(SzakertokFeedService.deadline(TODAY.plusDays(1), TODAY)).isEqualTo("Holnap este kiderül.");
    }

    @Test
    void testDeadline_shouldNameTheDay_whenLaterWithTheRightSuffix() {
        assertThat(SzakertokFeedService.deadline(LocalDate.of(2026, 12, 14), TODAY)).isEqualTo("december 14-én kiderül.");
        assertThat(SzakertokFeedService.deadline(LocalDate.of(2026, 12, 13), TODAY)).isEqualTo("december 13-án kiderül.");
        assertThat(SzakertokFeedService.deadline(LocalDate.of(2026, 12, 12), TODAY)).isEqualTo("december 12-én kiderül.");
        assertThat(SzakertokFeedService.deadline(LocalDate.of(2027, 1, 1), TODAY)).isEqualTo("január 1-jén kiderül.");
        assertThat(SzakertokFeedService.deadline(LocalDate.of(2026, 12, 20), TODAY)).isEqualTo("december 20-án kiderül.");
    }

    @Test
    void testOnSuffix_shouldFollowVowelHarmonyOfTheOrdinal() {
        assertThat(SzakertokFeedService.onSuffix(1)).isEqualTo("jén");
        assertThat(SzakertokFeedService.onSuffix(2)).isEqualTo("án");
        assertThat(SzakertokFeedService.onSuffix(3)).isEqualTo("án");
        assertThat(SzakertokFeedService.onSuffix(4)).isEqualTo("én");
        assertThat(SzakertokFeedService.onSuffix(6)).isEqualTo("án");
        assertThat(SzakertokFeedService.onSuffix(8)).isEqualTo("án");
        assertThat(SzakertokFeedService.onSuffix(10)).isEqualTo("én");
        assertThat(SzakertokFeedService.onSuffix(21)).isEqualTo("én");
        assertThat(SzakertokFeedService.onSuffix(30)).isEqualTo("án");
    }

    @Test
    void testPlain_shouldDropTrailingZerosAndUseDecimalComma() {
        assertThat(SzakertokFeedService.plain(new BigDecimal("6.00"))).isEqualTo("6");
        assertThat(SzakertokFeedService.plain(new BigDecimal("6.50"))).isEqualTo("6,5");
        assertThat(SzakertokFeedService.plain(new BigDecimal("10.00"))).isEqualTo("10");
    }
}
