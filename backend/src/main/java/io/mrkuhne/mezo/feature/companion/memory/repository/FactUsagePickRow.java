package io.mrkuhne.mezo.feature.companion.memory.repository;

import java.time.Instant;
import java.util.UUID;

/** One recent pick of a fact: when, under which consumer policy, and the start of the run's query. */
public interface FactUsagePickRow {

    UUID getFactId();

    String getConsumerPolicy();

    String getQueryHead();

    Instant getUsedAt();
}
