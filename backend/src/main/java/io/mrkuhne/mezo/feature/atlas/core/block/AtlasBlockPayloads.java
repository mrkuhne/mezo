package io.mrkuhne.mezo.feature.atlas.core.block;

import java.util.Map;

/** Declares which payload class belongs to which block type; the validator reads every such bean. */
public interface AtlasBlockPayloads {

    /** Block type to payload class, for example {@code "metric"} to the generated {@code AtlasMetricPayload}. */
    Map<String, Class<?>> payloadTypes();
}
