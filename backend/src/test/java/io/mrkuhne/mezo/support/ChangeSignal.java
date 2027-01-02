package io.mrkuhne.mezo.support;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.lifelog.service.FactChangeDispatcher;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestComponent;
import org.springframework.jdbc.core.JdbcTemplate;

/** Tells who listens what was logged, at once; the app does it every five seconds (mezo-r36n9.585). */
@TestComponent
public class ChangeSignal {

    /** An engine that wakes itself would go round for ever. */
    private static final int MORE_THAN_ENOUGH = 20;

    @Autowired private JdbcTemplate jdbc;
    @Autowired private FactChangeDispatcher dispatcher;

    /** What other tests logged is none of this one's business. */
    public void forgetEarlier() {
        jdbc.update("update fact_change set processed_at = now() where processed_at is null");
    }

    /** Until nothing is left to tell; returns how many rounds it took. */
    public int tell() {
        int rounds = 0;
        while (dispatcher.dispatch() > 0) {
            assertThat(++rounds).as("rounds until the change signal is quiet").isLessThan(MORE_THAN_ENOUGH);
        }
        return rounds;
    }
}
