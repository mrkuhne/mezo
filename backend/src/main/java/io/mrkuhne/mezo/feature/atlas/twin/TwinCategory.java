package io.mrkuhne.mezo.feature.atlas.twin;

import java.util.List;

/** The eight categories a twin node belongs to — exactly one each (W3 §1). Wire values, in the order the summary lists them. */
public final class TwinCategory {

    public static final String STATED_FACT = "stated_fact";
    public static final String MEASURED = "measured";
    public static final String PREFERENCE = "preference";
    public static final String COMPUTED = "computed";
    public static final String HYPOTHESIS = "hypothesis";
    public static final String STATISTICAL_OBSERVATION = "statistical_observation";
    public static final String CONFIRMED_INSIGHT = "confirmed_insight";
    public static final String RETIRED = "retired";

    public static final List<String> ALL = List.of(STATED_FACT, MEASURED, PREFERENCE, COMPUTED, HYPOTHESIS,
        STATISTICAL_OBSERVATION, CONFIRMED_INSIGHT, RETIRED);

    private TwinCategory() {
    }
}
