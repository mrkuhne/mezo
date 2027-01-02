package io.mrkuhne.mezo.feature.companion.entity;

import java.util.List;
import java.util.Map;

/**
 * Typed jsonb envelope for the pattern's evidence chips (the ToolCallsEnvelope precedent).
 *
 * @param labels what a cited fact said when it was cited, by its reference (mezo-r36n9.585); only for the references
 *               the record catalogue cannot read again. Empty on the rows from before it
 */
public record PatternEvidenceEnvelope(List<String> items, Map<String, String> labels) {

    public PatternEvidenceEnvelope {
        labels = labels == null ? Map.of() : Map.copyOf(labels);
    }

    public PatternEvidenceEnvelope(List<String> items) {
        this(items, Map.of());
    }
}
