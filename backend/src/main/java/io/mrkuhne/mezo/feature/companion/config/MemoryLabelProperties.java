package io.mrkuhne.mezo.feature.companion.config;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

/**
 * Atlas 4.2 (mezo-r36n9.485.13): the sensitivity / topic labeller. It works while {@code sensitivity-gate} is on;
 * {@code backfill} lets it run with the gate still off (the one-off run over the memories that are already there).
 *
 * @param batch       lines one model call reads
 * @param linesPerDay the hard cost limit: lines sent to the model in one day, whatever is waiting
 */
@ConfigurationProperties("mezo.companion.memory-labels")
public record MemoryLabelProperties(
        @DefaultValue("false") boolean backfill,
        @DefaultValue("20") int batch,
        @DefaultValue("600") int linesPerDay) {
}
