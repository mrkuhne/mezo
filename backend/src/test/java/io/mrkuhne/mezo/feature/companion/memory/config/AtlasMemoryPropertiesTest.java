package io.mrkuhne.mezo.feature.companion.memory.config;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.IOException;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.boot.context.properties.bind.Binder;
import org.springframework.boot.context.properties.bind.PropertySourcesPlaceholdersResolver;
import org.springframework.boot.context.properties.source.ConfigurationPropertySources;
import org.springframework.boot.env.YamlPropertySourceLoader;
import org.springframework.core.env.MapPropertySource;
import org.springframework.core.env.MutablePropertySources;
import org.springframework.core.env.PropertySource;
import org.springframework.core.io.ClassPathResource;

/** Atlas memória switch catalogue (mezo-r36n9.485.1): every switch ships off, each env var turns exactly one on. */
class AtlasMemoryPropertiesTest {

    @Test
    void testBind_shouldDefaultEverySwitchOff() throws IOException {
        AtlasMemoryProperties properties = bind(Map.of());

        assertThat(properties).isEqualTo(new AtlasMemoryProperties(false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, false, 0.88, 0.93, 0.80, 0.65, false, AtlasMemoryProperties.UserModelBudget.DEFAULTS, AtlasMemoryProperties.SynthesisBudget.DEFAULTS,
                AtlasMemoryProperties.HistoryBudget.DEFAULTS, AtlasMemoryProperties.ContextLimits.DEFAULTS));
    }

    @Test
    void testBind_shouldReadEnvOverride() throws IOException {
        AtlasMemoryProperties properties = bind(Map.of("MEZO_ATLAS_FORGET_V2", "true"));

        assertThat(properties.forgetV2()).isTrue();
        assertThat(properties.currentRule()).isFalse();
        assertThat(properties.trustFence()).isFalse();
    }

    @Test
    void testBind_shouldReadDurableJobsEnv() throws IOException {
        AtlasMemoryProperties properties = bind(Map.of("MEZO_ATLAS_DURABLE_JOBS", "true"));

        assertThat(properties.durableJobs()).isTrue();
        assertThat(properties.decisionEngine()).isFalse();
    }

    @Test
    void testBind_shouldReadAutoLearnAndRememberEnvAndNeedTheirPrerequisites() throws IOException {
        AtlasMemoryProperties alone = bind(Map.of("MEZO_ATLAS_AUTO_LEARN", "true", "MEZO_ATLAS_REMEMBER", "true"));
        AtlasMemoryProperties full = bind(Map.of("MEZO_ATLAS_AUTO_LEARN", "true", "MEZO_ATLAS_REMEMBER", "true",
                "MEZO_ATLAS_STRUCTURED", "true", "MEZO_ATLAS_DECISION_ENGINE", "true", "MEZO_ATLAS_FORGET_V2", "true"));
        AtlasMemoryProperties noGuard = bind(Map.of("MEZO_ATLAS_AUTO_LEARN", "true",
                "MEZO_ATLAS_STRUCTURED", "true", "MEZO_ATLAS_DECISION_ENGINE", "true"));

        assertThat(alone.autoLearn()).isTrue();
        assertThat(alone.explicitRemember()).isTrue();
        assertThat(alone.autoLearnActive()).as("auto-learn without the decision engine is off").isFalse();
        assertThat(alone.explicitRememberActive()).as("remember without structured extraction is off").isFalse();
        assertThat(noGuard.autoLearnActive()).as("auto-learn without the paraphrase relearn guard is off").isFalse();
        assertThat(full.autoLearnActive()).isTrue();
        assertThat(full.explicitRememberActive()).isTrue();
    }

    private static AtlasMemoryProperties bind(Map<String, Object> env) throws IOException {
        MutablePropertySources sources = new MutablePropertySources();
        sources.addFirst(new MapPropertySource("env", env));
        List<PropertySource<?>> yaml = new YamlPropertySourceLoader()
                .load("application", new ClassPathResource("application.yml"));
        yaml.forEach(sources::addLast);
        Binder binder = new Binder(ConfigurationPropertySources.from(sources),
                new PropertySourcesPlaceholdersResolver(sources));
        return binder.bind("mezo.companion.atlas", AtlasMemoryProperties.class).get();
    }
}
