package io.mrkuhne.mezo.feature.companion.memory.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.micrometer.core.instrument.MeterRegistry;
import io.mrkuhne.mezo.feature.companion.memory.controller.MemoryHealthController;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 5.1 (mezo-r36n9.485.16): with {@code memory-health} off (the default) there is no check, no job, no meter and
 * no row, and the status endpoint is a 404 even for a caller that knows the token.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true",
    "mezo.companion.memory-health.token=it-watch-token"
})
class MemoryHealthOffIT extends AbstractIntegrationTest {

    @Autowired private ObjectProvider<MemoryHealthService> health;
    @Autowired private ObjectProvider<MemoryHealthJob> job;
    @Autowired private MemoryHealthController controller;
    @Autowired private RecallFallbackCounter fallbacks;
    @Autowired private MeterRegistry meters;
    @Autowired private JdbcTemplate jdbc;

    @Test
    void testSwitchOff_shouldLeaveNoCheckNoJobNoMeterNoRow() {
        assertThat(health.getIfAvailable()).isNull();
        assertThat(job.getIfAvailable()).isNull();
        assertThat(meters.find(MemoryHealthService.STATUS_GAUGE).gauge()).isNull();
        assertThat(meters.find(MemoryHealthService.SIGNAL_GAUGE).gauges()).isEmpty();
        assertThat(jdbc.queryForObject("select count(*) from memory_health_check", Long.class)).isZero();
        assertThatThrownBy(() -> controller.getMemoryHealthStatus("it-watch-token"))
                .isInstanceOf(SystemRuntimeErrorException.class);
    }

    @Test
    void testFallbackCounter_shouldCountWithoutTheSwitch() {
        fallbacks.drain();
        fallbacks.increment();
        fallbacks.increment();

        assertThat(fallbacks.drain()).isEqualTo(2);
        assertThat(fallbacks.drain()).isZero();
    }
}
