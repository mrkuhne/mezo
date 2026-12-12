package io.mrkuhne.mezo.feature.atlas.experiment.entity;

import java.util.List;

/** The metrics of an Atlas experiment as stored (jsonb): wire keys, exactly one primary. */
public record ExperimentMetricsJson(List<Item> items) {

    /** One watched metric. */
    public record Item(String metric, boolean primary) {
    }

    public List<Item> itemsOrEmpty() {
        return items == null ? List.of() : items;
    }

    public String primary() {
        return itemsOrEmpty().stream().filter(Item::primary).map(Item::metric).findFirst()
            .orElseGet(() -> itemsOrEmpty().isEmpty() ? null : itemsOrEmpty().getFirst().metric());
    }
}
