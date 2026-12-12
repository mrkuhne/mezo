package io.mrkuhne.mezo.feature.atlas.core.inference;

import io.mrkuhne.mezo.feature.atlas.core.config.AtlasTaskClass;
import java.util.EnumMap;
import java.util.Map;
import java.util.concurrent.atomic.AtomicLong;
import org.springframework.stereotype.Component;

/** In-memory counters of the structured model calls since the server started, per task class and outcome. */
@Component
public class AtlasInferenceStats {

    public static final String VALID = "valid";
    public static final String REPAIRED = "repaired";
    public static final String INVALID = "invalid";
    public static final String UNAVAILABLE = "unavailable";

    /** The counters of one task class. */
    public record Counters(long valid, long repaired, long invalid, long unavailable) {
    }

    private final Map<AtlasTaskClass, Map<String, AtomicLong>> counters = new EnumMap<>(AtlasTaskClass.class);
    private final AtomicLong repairLaps = new AtomicLong();

    public AtlasInferenceStats() {
        for (AtlasTaskClass taskClass : AtlasTaskClass.values()) {
            counters.put(taskClass, Map.of(
                VALID, new AtomicLong(), REPAIRED, new AtomicLong(), INVALID, new AtomicLong(), UNAVAILABLE, new AtomicLong()));
        }
    }

    /** {@code outcome} is one of the constants above. */
    public void record(AtlasTaskClass taskClass, String outcome, int repairLapsRun) {
        counters.get(taskClass).get(outcome).incrementAndGet();
        if (repairLapsRun > 0) {
            repairLaps.addAndGet(repairLapsRun);
        }
    }

    public Counters of(AtlasTaskClass taskClass) {
        Map<String, AtomicLong> c = counters.get(taskClass);
        return new Counters(c.get(VALID).get(), c.get(REPAIRED).get(), c.get(INVALID).get(), c.get(UNAVAILABLE).get());
    }

    public Map<AtlasTaskClass, Counters> snapshot() {
        Map<AtlasTaskClass, Counters> all = new EnumMap<>(AtlasTaskClass.class);
        for (AtlasTaskClass taskClass : AtlasTaskClass.values()) {
            all.put(taskClass, of(taskClass));
        }
        return all;
    }

    public long repairLaps() {
        return repairLaps.get();
    }
}
