package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.PeriodSummaryResponse;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.companion.entity.PeriodSummaryEntity;
import io.mrkuhne.mezo.feature.companion.repository.PeriodSummaryRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.PeriodSummaryPopulator;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;

import java.time.LocalDate;
import java.util.UUID;

/** Boop „A heted" (mezo-r36n9.320): the monthly/weekly consolidation rung read — own rows only. */
class CompanionPeriodSummaryApiIT extends ApiIntegrationTest {

    private static final LocalDate NOV = LocalDate.of(2026, 11, 1);

    @Autowired private PeriodSummaryPopulator periodSummaryPopulator;
    @Autowired private PeriodSummaryRepository periodSummaryRepository;
    @Autowired private AppUserRepository appUserRepository;
    @Autowired private OwnerProperties ownerProperties;

    private UUID ownerId() {
        return appUserRepository.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
    }

    private static String uri(String granularity, LocalDate start) {
        return "/api/companion/memory/period-summary?granularity=" + granularity + "&start=" + start;
    }

    @Test
    void ownMonthRowIsReturned() {
        periodSummaryPopulator.periodSummary(ownerId(), PeriodSummaryEntity.GRANULARITY_MONTH, NOV, "Egy hónap, például.");

        PeriodSummaryResponse body = getForBody(uri("month", NOV), ownerAuthHeaders(), HttpStatus.OK,
                PeriodSummaryResponse.class);

        assertThat(body.getGranularity()).isEqualTo("month");
        assertThat(body.getPeriodStart()).isEqualTo(NOV);
        assertThat(body.getText()).isEqualTo("Egy hónap, például.");
    }

    @Test
    void weekRowIsReturnedByItsMonday() {
        LocalDate monday = LocalDate.of(2026, 11, 30);
        periodSummaryPopulator.periodSummary(ownerId(), PeriodSummaryEntity.GRANULARITY_WEEK, monday, "Egy hét.");

        PeriodSummaryResponse body = getForBody(uri("week", monday), ownerAuthHeaders(), HttpStatus.OK,
                PeriodSummaryResponse.class);

        assertThat(body.getText()).isEqualTo("Egy hét.");
    }

    @Test
    void missingRowIs404() {
        getForBody(uri("month", NOV), ownerAuthHeaders(), HttpStatus.NOT_FOUND, String.class);
    }

    @Test
    void anotherUsersRowIs404() {
        RegisteredUser other = registerUser("Másik");
        periodSummaryPopulator.periodSummary(other.id(), PeriodSummaryEntity.GRANULARITY_MONTH, NOV, "Nem a tiéd.");

        getForBody(uri("month", NOV), ownerAuthHeaders(), HttpStatus.NOT_FOUND, String.class);
    }

    @Test
    void softDeletedRowIs404() {
        PeriodSummaryEntity row = periodSummaryPopulator.periodSummary(ownerId(),
                PeriodSummaryEntity.GRANULARITY_MONTH, NOV, "Törölt.");
        periodSummaryRepository.delete(row);
        periodSummaryRepository.flush();

        getForBody(uri("month", NOV), ownerAuthHeaders(), HttpStatus.NOT_FOUND, String.class);
    }

    @Test
    void unknownGranularityIs400() {
        getForBody(uri("year", NOV), ownerAuthHeaders(), HttpStatus.BAD_REQUEST, String.class);
    }
}
