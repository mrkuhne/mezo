package io.mrkuhne.mezo.feature.atlas.core.stats;

import io.mrkuhne.mezo.api.dto.AtlasUncertainty;
import io.mrkuhne.mezo.feature.atlas.core.config.AtlasProperties;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * How far a statement can be trusted, computed from the data and never taken from a model. Levels, best to worst:
 * {@code low} (solid), {@code moderate}, {@code high}, {@code insufficient} (too little to say anything).
 */
@Component
@RequiredArgsConstructor
public class UncertaintyRules {

    public static final String LOW = "low";
    public static final String MODERATE = "moderate";
    public static final String HIGH = "high";
    public static final String INSUFFICIENT = "insufficient";
    public static final String SMALL_SAMPLE = "small_sample";
    public static final String LOW_COVERAGE = "low_coverage";

    private static final List<String> ORDER = List.of(LOW, MODERATE, HIGH, INSUFFICIENT);

    private final AtlasProperties properties;

    /**
     * {@code insufficient} below {@code min-sample}; {@code high} when coverage is below {@code low-coverage};
     * {@code low} at {@code solid-sample} and {@code solid-coverage}; else {@code moderate}. Reasons added on their
     * own: {@code small_sample} (below solid-sample) and {@code low_coverage} (below solid-coverage), then the extra
     * reasons, de-duplicated.
     */
    public AtlasUncertainty of(int sampleSize, double coverage, String... extraReasons) {
        AtlasProperties.Uncertainty t = properties.uncertainty();
        int n = Math.max(0, sampleSize);
        double cov = Double.isFinite(coverage) ? Math.max(0.0, Math.min(1.0, coverage)) : 0.0;
        String level;
        if (n < t.minSample()) {
            level = INSUFFICIENT;
        } else if (cov < t.lowCoverage()) {
            level = HIGH;
        } else if (n >= t.solidSample() && cov >= t.solidCoverage()) {
            level = LOW;
        } else {
            level = MODERATE;
        }
        Set<String> reasons = new LinkedHashSet<>();
        if (n < t.solidSample()) {
            reasons.add(SMALL_SAMPLE);
        }
        if (cov < t.solidCoverage()) {
            reasons.add(LOW_COVERAGE);
        }
        if (extraReasons != null) {
            for (String reason : extraReasons) {
                if (reason != null && !reason.isBlank()) {
                    reasons.add(reason);
                }
            }
        }
        return AtlasUncertainty.builder()
            .level(level)
            .reasons(List.copyOf(reasons))
            .sampleSize(n)
            .coverage(BigDecimal.valueOf(cov).setScale(2, RoundingMode.HALF_UP))
            .build();
    }

    /** The least certain of them (low &lt; moderate &lt; high &lt; insufficient); {@code insufficient} for none. */
    public AtlasUncertainty worst(Collection<AtlasUncertainty> all) {
        AtlasUncertainty worst = null;
        int worstRank = -1;
        if (all != null) {
            for (AtlasUncertainty u : all) {
                if (u == null) {
                    continue;
                }
                int rank = ORDER.indexOf(u.getLevel());
                if (rank < 0) {
                    rank = ORDER.size() - 1; // an unknown level is treated as the least certain
                }
                if (rank > worstRank) {
                    worstRank = rank;
                    worst = u;
                }
            }
        }
        return worst != null ? worst
            : AtlasUncertainty.builder().level(INSUFFICIENT).reasons(List.of(SMALL_SAMPLE)).sampleSize(0).build();
    }
}
