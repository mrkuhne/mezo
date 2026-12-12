package io.mrkuhne.mezo.feature.atlas.experiment.entity;

import java.util.List;

/** The safety screen's answer at the time the experiment started, kept with the row (jsonb). */
public record ExperimentSafetyJson(boolean allowed, List<String> reasonCodes) {
}
