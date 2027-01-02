package io.mrkuhne.mezo.feature.season;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.MesoDay;
import io.mrkuhne.mezo.api.dto.MesoTemplateResponse;
import io.mrkuhne.mezo.api.dto.MesoTemplateStartRequest;
import io.mrkuhne.mezo.api.dto.MesocycleResponse;
import io.mrkuhne.mezo.api.dto.RutinApprove;
import io.mrkuhne.mezo.api.dto.SeasonResponse;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.season.entity.SeasonDraftJson;
import io.mrkuhne.mezo.feature.season.mapper.SeasonMapper;
import io.mrkuhne.mezo.feature.train.service.PlannedBlockStarter;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.fixture.AbBlock;
import io.mrkuhne.mezo.support.populator.MesoTemplatePopulator;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.DayOfWeek;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.TemporalAdjusters;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;

/**
 * A Rutin with a block of two alternating weeks over a running block of one week (mezo-r36n9.593), the way the app does
 * it: the running block goes on until Monday, then the new one takes over by itself. The Rutin starts on a Tuesday, so
 * the result never depends on the weekday the test runs on. Values invented.
 */
@Import({SeasonFixture.class, RutinAbBlockApiIT.ClockConfig.class})
class RutinAbBlockApiIT extends ApiIntegrationTest {

    private static final ZoneId BUD = ZoneId.of("Europe/Budapest");
    private static final String TEMPLATES = "/api/train/meso-templates";

    /** The real time until a test moves it. */
    static final class MovableClock extends Clock {
        private volatile Instant at;

        @Override public ZoneId getZone() { return BUD; }
        @Override public Clock withZone(ZoneId z) { return at == null ? Clock.system(z) : Clock.fixed(at, z); }
        @Override public Instant instant() { return at == null ? Instant.now() : at; }
    }

    @TestConfiguration
    static class ClockConfig {
        @Bean
        MovableClock rutinAbClock() {
            return new MovableClock();
        }
    }

    @Autowired private OwnerProperties ownerProperties;
    @Autowired private SeasonFixture fixture;
    @Autowired private SeasonMapper mapper;
    @Autowired private MesoTemplatePopulator templates;
    @Autowired private PlannedBlockStarter starter;
    @Autowired private MovableClock clock;

    @AfterEach
    void resetClock() {
        clock.at = null;
    }

    @Test
    void theRunningBlockGoesOnUntilTheNewOnesMonday() {
        UUID owner = fixture.owner(ownerProperties.ownerEmail());
        HttpHeaders auth = ownerAuthHeaders();
        LocalDate today = LocalDate.now(BUD);
        MesocycleResponse running = postForBody(TEMPLATES + "/" + templates.template(owner).getId() + "/start",
            MesoTemplateStartRequest.builder().startDate(today.minusWeeks(2))
                .status(MesoTemplateStartRequest.StatusEnum.ACTIVE).build(), auth, HttpStatus.OK, MesocycleResponse.class);
        UUID template = postForBody(TEMPLATES, AbBlock.template(7), auth, HttpStatus.OK, MesoTemplateResponse.class).getId();
        LocalDate tuesday = today.with(TemporalAdjusters.nextOrSame(DayOfWeek.TUESDAY));
        LocalDate monday = tuesday.with(TemporalAdjusters.next(DayOfWeek.MONDAY));

        SeasonResponse rutin = postForBody("/api/seasons/rutin",
            new RutinApprove().draft(mapper.toDto(draft(tuesday, template))).mealsPerDay(4), auth, HttpStatus.OK,
            SeasonResponse.class);

        assertThat(rutin.getWeeks()).isEqualTo(7);
        assertThat(rutin.getBlockAlternates()).isTrue();
        assertThat(block(auth, running.getId()).getStatus()).isEqualTo(MesocycleResponse.StatusEnum.ACTIVE);
        MesocycleResponse planned = list(auth).stream().filter(m -> template.equals(m.getTemplateId())).findFirst().orElseThrow();
        assertThat(planned.getStatus()).isEqualTo(MesocycleResponse.StatusEnum.PLANNED);
        assertThat(planned.getStartDate()).isEqualTo(monday);
        assertThat(planned.getEndDate()).isEqualTo(monday.plusWeeks(7));
        assertThat(planned.getDays()).extracting(MesoDay::getWeekVariant)
            .containsExactly("A", "A", "A", "A", "A", "A", "A", "B", "B", "B", "B", "B", "B", "B");

        clock.at = monday.minusDays(1).atTime(20, 0).atZone(BUD).toInstant();
        starter.startDue(owner);
        assertThat(block(auth, planned.getId()).getStatus()).isEqualTo(MesocycleResponse.StatusEnum.PLANNED);

        clock.at = monday.atTime(5, 0).atZone(BUD).toInstant();
        starter.startDue(owner);
        assertThat(block(auth, planned.getId()).getStatus()).isEqualTo(MesocycleResponse.StatusEnum.ACTIVE);
        assertThat(block(auth, planned.getId()).getStartDate()).isEqualTo(monday);
        assertThat(block(auth, running.getId()).getStatus()).isEqualTo(MesocycleResponse.StatusEnum.ARCHIVED);
    }

    private List<MesocycleResponse> list(HttpHeaders auth) {
        return getForList("/api/train/mesocycles", auth, HttpStatus.OK, MesocycleResponse.class);
    }

    private MesocycleResponse block(HttpHeaders auth, UUID id) {
        return list(auth).stream().filter(m -> id.equals(m.getId())).findFirst().orElseThrow();
    }

    private static SeasonDraftJson draft(LocalDate start, UUID template) {
        return new SeasonDraftJson("Téli Rutin", "cut", new BigDecimal("82.0"), null, null, start, 7, SeasonFixture.GYM,
            "17:30", SeasonFixture.SPORT, new SeasonDraftJson.SleepAnchor("WAKE", "06:30"), List.of(),
            new SeasonDraftJson.Block("template", null, template),
            new SeasonDraftJson.Rutin("cut", "by_day", null, 75, List.of(new SeasonDraftJson.GymTime(0, "17:30")),
                List.of(new SeasonDraftJson.SportDetail(1, "hard", "match"))));
    }
}
