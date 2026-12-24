package io.mrkuhne.mezo.feature.companion.memory.config;

import java.util.Map;
import org.springframework.boot.context.properties.bind.Binder;
import org.springframework.boot.context.properties.source.MapConfigurationPropertySource;

/** The Atlas switches for a hand-built test object: every one off but the named, limits at their defaults. */
public final class AtlasSwitches {

    private AtlasSwitches() {
    }

    public static AtlasMemoryProperties only(String... on) {
        Map<String, String> values = new java.util.HashMap<>(Map.of("mezo.companion.atlas.current-rule", "false"));
        for (String name : on) {
            values.put("mezo.companion.atlas." + name, "true");
        }
        return new Binder(new MapConfigurationPropertySource(values))
                .bind("mezo.companion.atlas", AtlasMemoryProperties.class).get();
    }
}
