package io.mrkuhne.mezo.feature.meal;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.MealItemRequest;
import io.mrkuhne.mezo.api.dto.MealRequest;
import io.mrkuhne.mezo.api.dto.MealResponse;
import io.mrkuhne.mezo.feature.biometrics.checkin.config.OwnerZoneProperties;
import io.mrkuhne.mezo.feature.meal.entity.MealEntity;
import io.mrkuhne.mezo.feature.meal.repository.MealRepository;
import io.mrkuhne.mezo.feature.meal.service.MealService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.transaction.annotation.Transactional;

/**
 * A meal request without a timestamp, in the hour(s) after the owner's midnight when the UTC date is still
 * yesterday (mezo-wui0z). The clock is pinned to 00:30 in the owner zone, so the proof does not depend on when
 * the suite runs — the bug used to redden main only between 23:00 and 24:00 UTC.
 */
@Transactional
@Import(MealMidnightDayIT.PinnedClockConfig.class)
class MealMidnightDayIT extends AbstractIntegrationTest {

    /** The application {@link Clock}: pinned by each test, the system clock otherwise. */
    static final class PinnedClock extends Clock {
        private volatile Clock delegate = Clock.systemUTC();

        void set(Instant instant) { delegate = Clock.fixed(instant, ZoneOffset.UTC); }
        void reset() { delegate = Clock.systemUTC(); }
        @Override public ZoneId getZone() { return delegate.getZone(); }
        @Override public Clock withZone(ZoneId zone) { return delegate.withZone(zone); }
        @Override public Instant instant() { return delegate.instant(); }
    }

    @TestConfiguration
    static class PinnedClockConfig {
        @Bean
        PinnedClock mealMidnightTestClock() {
            return new PinnedClock();
        }
    }

    @Autowired private MealService service;
    @Autowired private MealRepository repository;
    @Autowired private OwnerZoneProperties ownerZone;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private PinnedClock clock;

    /** A winter day: the owner zone is UTC+1, so 00:30 there is 23:30 UTC of the day before. */
    private static final LocalDate DAY = LocalDate.of(2026, 12, 13);

    private UUID owner;
    private ZonedDateTime halfPastMidnight;

    @BeforeEach
    void pinTheClockJustAfterTheOwnersMidnight() {
        owner = databasePopulator.populateUser("midnight-meal@test.local");
        halfPastMidnight = DAY.atTime(LocalTime.of(0, 30)).atZone(ownerZone.zoneId());
        clock.set(halfPastMidnight.toInstant());
        assertThat(LocalDate.ofInstant(clock.instant(), ZoneOffset.UTC))
            .as("the UTC date must still be yesterday, or this proves nothing").isEqualTo(DAY.minusDays(1));
    }

    @AfterEach
    void resetClock() {
        clock.reset();
    }

    private MealRequest eggs(String title) {
        return MealRequest.builder().slot("snack").title(title).items(List.of(
            MealItemRequest.builder().source("estimate").name("Tojás").amount(BigDecimal.ONE).unit("db")
                .kcal(new BigDecimal("78")).proteinG(BigDecimal.ONE).carbsG(BigDecimal.ONE).fatG(BigDecimal.ONE)
                .per(BigDecimal.ONE).basisUnit("db").build())).build();
    }

    @Test
    void testUpdate_shouldKeepTheMealsMomentAndDay_whenTheRequestHasNoTimestamp() {
        MealRequest logged = eggs("Éjféli tojás");
        logged.setCapturedAt(halfPastMidnight.minusMinutes(20).toOffsetDateTime());
        MealResponse created = service.create(owner, logged);
        Instant moment = repository.findById(created.getId()).orElseThrow().getLoggedAt();

        service.update(owner, created.getId(), eggs("Más"));

        MealEntity after = repository.findById(created.getId()).orElseThrow();
        assertThat(after.getTitle()).isEqualTo("Más");
        assertThat(after.getMealDate()).isEqualTo(DAY);
        assertThat(after.getLoggedAt()).isEqualTo(moment);
        assertThat(service.getDay(owner, DAY).getMeals()).hasSize(1);
        assertThat(service.getDay(owner, DAY.minusDays(1)).getMeals()).isEmpty();
    }

    @Test
    void testCreate_shouldFileTheMealOnTheOwnersDay_whenTheRequestHasNoTimestamp() {
        MealResponse created = service.create(owner, eggs("Éjféli tojás"));

        MealEntity saved = repository.findById(created.getId()).orElseThrow();
        assertThat(saved.getMealDate()).isEqualTo(DAY);
        assertThat(saved.getLoggedAt()).isEqualTo(halfPastMidnight.toInstant());
    }
}
