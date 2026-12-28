package io.mrkuhne.mezo.feature.companion.eval;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;
import java.util.Properties;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.junit.jupiter.api.Test;
import org.springframework.test.context.DynamicPropertyRegistry;

class EvalProductionArmTest {

    private static final Path DEPLOYMENT = EvalProductionArm.DEPLOYMENT;

    /**
     * Test-profile keys the production arm deliberately leaves as the test profile sets them: test plumbing, jobs
     * that must not fire on their own, domains the harness does not run, and timing knobs with no effect on a
     * generator called directly.
     */
    private static final Set<String> LEFT_AS_THE_TEST_PROFILE_HAS_IT = Set.of(
        "mezo.test.use-testcontainers",
        "mezo.techcore.scheduling.enabled",
        "mezo.penz.news.enabled",
        "mezo.mail.enabled",
        "mezo.mail.secret-key",
        "mezo.character.team-chat.reply-debounce-ms",
        "mezo.feature.meal-coach.eager",
        "mezo.proactive.feed.lazy-retry-minutes",
        "mezo.season.mesocycle-gate.enabled");

    @Test
    void properties_shouldCarryEveryAtlasSwitch_whenReadFromTheDeployment() throws Exception {
        Map<String, String> properties = EvalProductionArm.properties(DEPLOYMENT);
        Matcher env = Pattern.compile("- name: (MEZO_ATLAS_[A-Z0-9_]+)\\s+value: \"([^\"]*)\"")
            .matcher(Files.readString(DEPLOYMENT));

        int seen = 0;
        while (env.find()) {
            assertThat(properties).as(env.group(1)).containsEntry(env.group(1), env.group(2));
            seen++;
        }
        assertThat(seen).isGreaterThanOrEqualTo(15);
        assertThat(properties).containsEntry("MEZO_FEATURE_COMPANION_ENABLED", "true")
            .containsEntry("MEZO_FEATURE_PROACTIVE_ENABLED", "true")
            .containsEntry("MEZO_FEATURE_LLM_LOG_ENABLED", "true");
    }

    /**
     * A test property under an env name only works through a {@code ${NAME}} placeholder; production binds the rest by
     * name. Every copied entry must therefore have a placeholder or a real key in {@code BOUND_BY_NAME}.
     */
    @Test
    @SuppressWarnings("unchecked")
    void properties_shouldReachTheirKey_whenApplicationYmlHasNoPlaceholder() throws Exception {
        String yml = Files.readString(Path.of("src", "main", "resources", "application.yml"));
        Map<String, Object> tree = new org.yaml.snakeyaml.Yaml().load(yml);
        Map<String, String> properties = EvalProductionArm.properties(DEPLOYMENT);

        List<String> unbound = properties.keySet().stream().filter(name -> name.startsWith("MEZO_"))
            .filter(name -> !yml.contains("${" + name) && !EvalProductionArm.BOUND_BY_NAME.containsKey(name))
            .sorted().toList();
        assertThat(unbound).as("copied deployment entries no placeholder resolves and no key is named for").isEmpty();

        EvalProductionArm.BOUND_BY_NAME.forEach((name, key) -> {
            Object node = tree;
            for (String part : key.split("\\.")) {
                assertThat(node).as(key + " is a key of application.yml").isInstanceOf(Map.class);
                node = ((Map<String, Object>) node).get(part);
            }
            assertThat(node).as(key + " is a key of application.yml").isNotNull();
            assertThat(properties).as(name).containsEntry(key, properties.get(name));
        });
        assertThat(properties).containsEntry("mezo.companion.actions.enabled", "true");
    }

    @Test
    void properties_shouldNeverCarrySecretsCronsOrGating() throws Exception {
        Map<String, String> properties = EvalProductionArm.properties(DEPLOYMENT);

        assertThat(properties.keySet()).noneMatch(key -> key.contains("CRON") || key.contains("CREDIT")
            || (key.contains("BUDGET") && !key.equals("MEZO_ATLAS_CONTEXT_BUDGET"))
            || key.contains("MAIL") || key.contains("REEMBEDDING")
            || key.contains("KEY") || key.contains("SECRET") || key.contains("PASSWORD"));
        assertThat(properties.keySet().stream().filter(key -> key.startsWith("MEZO_")))
            .allMatch(key -> key.startsWith("MEZO_ATLAS_") || key.startsWith("MEZO_MEMORY_")
                || key.startsWith("MEZO_COMPANION_") || key.startsWith("MEZO_FEATURE_"));
    }

    /** mezo-r36n9.485.49: the shipped budget itself; every other test supplies its own number. */
    @Test
    void properties_shouldKeepTheBackgroundBudgetApplicationYmlShips() throws Exception {
        String key = "background-retriever-timeout-ms";
        String shipped = Files.readAllLines(Path.of("src", "main", "resources", "application.yml")).stream()
            .map(String::trim).filter(line -> line.startsWith(key + ":")).findFirst().orElseThrow();

        assertThat(shipped).isEqualTo(key + ": ${MEZO_MEMORY_BACKGROUND_RETRIEVER_TIMEOUT_MS:2000}");
        assertThat(shipped).endsWith(EvalProductionArm.properties(EvalProductionArm.DEPLOYMENT)
            .get("mezo.companion.memory-platform.execution." + key));
    }

    @Test
    void properties_shouldUndoTheTestProfile_whenProductionDiffers() throws Exception {
        Properties testProfile = new Properties();
        try (InputStream in = getClass().getResourceAsStream("/application.properties")) {
            testProfile.load(in);
        }
        Map<String, String> properties = EvalProductionArm.properties(DEPLOYMENT);

        List<String> unexplained = testProfile.stringPropertyNames().stream()
            .filter(key -> key.startsWith("mezo.") && !key.contains(".cron."))
            .filter(key -> !properties.containsKey(key) && !LEFT_AS_THE_TEST_PROFILE_HAS_IT.contains(key))
            .sorted().toList();

        assertThat(unexplained).as("test-profile keys the production arm neither sets nor knowingly leaves").isEmpty();
        assertThat(properties)
            .containsEntry("mezo.companion.conversation.enabled", "true")
            .containsEntry("mezo.companion.conversation.fast-path.enabled", "true")
            .containsEntry("mezo.feature.contextual-feed.enabled", "true")
            .containsEntry("mezo.feature.team-chat.enabled", "false")
            .containsEntry("mezo.proactive.advice-card.enabled", "false")
            .containsEntry("mezo.character.council-debate.cross-talk", "false")
            .containsEntry("mezo.character.szakertok.min-covered-days", "4");
    }

    @Test
    void productionArm_shouldRegisterNoModelKey() {
        Map<String, Object> registered = new java.util.TreeMap<>();
        DynamicPropertyRegistry registry = (name, supplier) -> registered.put(name, supplier.get());

        EvalArm arm = EvalArm.of("PC");
        arm.register(registry);

        assertThat(arm.production()).isTrue();
        assertThat(EvalArm.of("CS55").production()).isFalse();
        assertThat(registered.keySet()).noneMatch(key -> key.contains("chat-model") || key.contains("smart-model")
            || key.contains("feature-models") || key.contains("reasoning-effort"));
        assertThat(registered).containsEntry("mezo.companion.llm.provider", "claude")
            .containsEntry("MEZO_ATLAS_CONTEXT_BUDGET", "true");
    }
}
