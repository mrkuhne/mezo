package io.mrkuhne.mezo.feature.atlas.living;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;

/**
 * One settable application {@link Clock} for every W2 integration test (one shared Spring context). It reads the
 * system clock until a test sets it; every test resets it in {@code @AfterEach}.
 */
@TestConfiguration
public class AtlasLivingClockConfig {

    public static final ZoneId BUDAPEST = ZoneId.of("Europe/Budapest");
    /** A Monday, so "today" has a fixed weekday for the schedule slots. */
    public static final LocalDate DAY = LocalDate.of(2026, 12, 14);

    public static final class MutableClock extends Clock {
        private volatile Clock delegate = Clock.systemUTC();

        public void set(LocalDate date, int hour, int minute) {
            delegate = Clock.fixed(date.atTime(LocalTime.of(hour, minute)).atZone(BUDAPEST).toInstant(), BUDAPEST);
        }

        public void reset() {
            delegate = Clock.systemUTC();
        }

        @Override
        public ZoneId getZone() {
            return delegate.getZone();
        }

        @Override
        public Clock withZone(ZoneId zone) {
            return delegate.withZone(zone);
        }

        @Override
        public Instant instant() {
            return delegate.instant();
        }
    }

    @Bean
    MutableClock atlasLivingTestClock() {
        return new MutableClock();
    }
}
