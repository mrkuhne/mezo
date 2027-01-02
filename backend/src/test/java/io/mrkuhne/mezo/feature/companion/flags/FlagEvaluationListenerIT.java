package io.mrkuhne.mezo.feature.companion.flags;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.SaveCheckInRequest;
import io.mrkuhne.mezo.feature.biometrics.checkin.service.CheckInService;
import io.mrkuhne.mezo.feature.companion.flags.repository.CompanionFlagLogRepository;
import io.mrkuhne.mezo.feature.companion.flags.service.FlagKey;
import io.mrkuhne.mezo.feature.lifelog.FactSamples;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.ChangeSignal;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;

/**
 * W5.1 on-write trigger (bd mezo-b3pp.18, task 6), on the shared change signal since mezo-r36n9.585: whatever he logs,
 * and whichever way it was written, the flags are looked at again at once and not only by the hourly sweep.
 */
@Import({FactSamples.class, ChangeSignal.class})
class FlagEvaluationListenerIT extends AbstractIntegrationTest {

    @Autowired private CheckInService checkInService;
    @Autowired private CheckInPopulator checkInPopulator;
    @Autowired private CompanionFlagLogRepository repository;
    @Autowired private UserPopulator userPopulator;
    @Autowired private FactSamples samples;
    @Autowired private ChangeSignal signal;
    @Autowired private JdbcTemplate jdbc;

    private final LocalDate today = LocalDate.now();

    @BeforeEach
    void nothingEarlier() {
        signal.forgetEarlier();
    }

    private UUID ownerId() {
        return userPopulator.createUser().getId();
    }

    @Test
    void a_check_in_save_raises_the_flag_with_source_write() {
        UUID owner = ownerId();
        checkInPopulator.createCheckIn(owner, today.minusDays(1), "08:00", 4, 8, null);
        checkInPopulator.createCheckIn(owner, today.minusDays(2), "08:00", 4, 8, null);

        checkInService.save(owner, checkIn(8));
        signal.tell();

        assertThat(repository
            .findFirstByCreatedByAndFlagKeyAndDeletedFalseOrderByCreatedAtDesc(owner, FlagKey.SUSTAINED_STRESS))
            .isPresent().get().extracting(r -> r.getSource()).isEqualTo(FlagKey.SOURCE_WRITE);
    }

    @Test
    void a_calm_check_in_save_raises_nothing() {
        UUID owner = ownerId();

        checkInService.save(owner, checkIn(2));
        signal.tell();

        assertThat(verdictsOf(owner)).isPositive();
        assertThat(repository.findByCreatedByAndDeletedFalseOrderByCreatedAtDesc(owner))
            .noneMatch(r -> FlagKey.SUSTAINED_STRESS.equals(r.getFlagKey()));
    }

    /** Until mezo-r36n9.585 only a check-in and a night did; the rest waited for the hourly sweep. */
    @ParameterizedTest
    @EnumSource(names = {"MEAL", "WEIGHT", "SPORT", "WATER", "SUPPLEMENT", "GYM", "MEDICATION", "JOURNAL"})
    void everythingHeLogsIsLookedAtAtOnce(FactType type) {
        UUID owner = samples.owner();
        signal.forgetEarlier();
        assertThat(verdictsOf(owner)).isZero();

        samples.facts(today).get(type).accept(owner);
        signal.tell();

        assertThat(verdictsOf(owner)).as("a verdict of every rule").isPositive();
    }

    /** The evaluation writes its own log, and nothing in it is a fact of his. */
    @Test
    void theEvaluationDoesNotWakeItself() {
        UUID owner = samples.owner();
        samples.facts(today).get(FactType.MEAL).accept(owner);

        assertThat(signal.tell()).as("rounds").isEqualTo(1);
    }

    private SaveCheckInRequest checkIn(int stress) {
        return SaveCheckInRequest.builder().date(today).slotTime("08:00").state("done").energy(4).stress(stress).build();
    }

    private int verdictsOf(UUID owner) {
        return jdbc.queryForObject("select count(*) from companion_flag_trace where created_by = ?", Integer.class, owner);
    }
}
