package io.mrkuhne.mezo.feature.train.service;

import java.time.Instant;
import java.util.UUID;

/** One Health workout as the day movement read sees it (mezo-r36n9.326); {@code device} from the source name. */
public record HealthWorkoutView(UUID id, String activityType, Instant start, Instant end, Integer kcal,
                                Integer avgHr, Integer maxHr, Integer distanceM, Device device) {

    public enum Device { HUAWEI, APPLE_WATCH, OTHER }
}
