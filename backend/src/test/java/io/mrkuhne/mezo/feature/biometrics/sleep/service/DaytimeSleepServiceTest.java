package io.mrkuhne.mezo.feature.biometrics.sleep.service;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

/** The line between a night and a sleep of the day; the phone's {@code HealthBuildersTests} draws the same one. */
class DaytimeSleepServiceTest {

    @ParameterizedTest
    @CsvSource({
        "10:00, 11:00, true", "15:20, 20:45, true", "21:30, 23:59, true",
        "09:59, 14:00, false", "23:10, 06:50, false", "21:30, 00:00, false", "00:10, 06:50, false",
        "24:00, 06:50, false", ", 06:50, false", "15:20, , false",
    })
    void onlyASleepBegunFromTenThatEndsOnTheSameDayIsADaytimeSleep(String start, String end, boolean daytime) {
        assertThat(DaytimeSleepService.hoursOf(start, end).isPresent()).isEqualTo(daytime);
    }
}
