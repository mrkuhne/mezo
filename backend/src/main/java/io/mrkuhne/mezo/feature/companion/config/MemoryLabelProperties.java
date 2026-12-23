package io.mrkuhne.mezo.feature.companion.config;

import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

/**
 * Atlas 4.2 (mezo-r36n9.485.13): the sensitivity / topic labeller. It works while {@code sensitivity-gate} is on;
 * {@code backfill} lets it run with the gate still off (the one-off run over the memories that are already there).
 *
 * @param batch       lines one model call reads
 * @param linesPerDay the hard cost limit: lines sent to the model in one day, whatever is waiting
 * @param maxTries    calls about one line before it is left to the words (until the next start of the server)
 * @param retryDelay  after a failed call the next try waits this long
 */
@ConfigurationProperties("mezo.companion.memory-labels")
public record MemoryLabelProperties(
        @DefaultValue("false") boolean backfill,
        @DefaultValue("20") int batch,
        @DefaultValue("600") int linesPerDay,
        @DefaultValue("3") int maxTries,
        @DefaultValue("15m") Duration retryDelay) {
}
