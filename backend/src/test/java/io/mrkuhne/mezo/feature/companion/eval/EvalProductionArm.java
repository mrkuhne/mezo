package io.mrkuhne.mezo.feature.companion.eval;

import java.io.IOException;
import java.io.Reader;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.yaml.snakeyaml.Yaml;

/**
 * The switches production runs with, as test properties (mezo-r36n9.534). The earlier arms measured one model on
 * every function with the Atlas memory switches off; the production arm {@code PC} binds what the server binds, so a
 * function is measured the way a user gets it.
 *
 * <p>Two sources. The literal {@code MEZO_ATLAS_*}, {@code MEZO_MEMORY_*}, {@code MEZO_COMPANION_*} and
 * {@code MEZO_FEATURE_*} entries of
 * {@code k8s/backend/deployment.yaml} are registered under their env names, which {@code application.yml}'s
 * placeholders resolve. A switch {@code application.yml} has no placeholder for reaches the server through Spring's
 * env-name binding, which a test property does not get: {@link #BOUND_BY_NAME} gives each of those its real key (the
 * first paid proof ran chat without action cards because of this). The test profile ({@code src/test/resources/application.properties}) hard-sets some keys a
 * placeholder cannot reach; {@link #UNDO_THE_TEST_PROFILE} gives those production's value, and
 * {@code EvalProductionArmTest} fails when the test profile grows a key this class does not account for.
 *
 * <p>Never copied: secrets, crons, credit and budget gating, mail, and the re-embedding job.
 */
public final class EvalProductionArm {

    /** Maven runs the tests from {@code backend/}. */
    public static final Path DEPLOYMENT = Path.of("..", "k8s", "backend", "deployment.yaml");

    private static final List<String> PREFIXES = List.of("MEZO_ATLAS_", "MEZO_MEMORY_", "MEZO_COMPANION_",
        "MEZO_FEATURE_");
    private static final List<String> NEVER = List.of("CRON", "CREDIT", "MAIL", "REEMBEDDING", "KEY", "SECRET",
        "PASSWORD", "TOKEN");

    /** Production's value for keys the test profile overrides directly (application.yml defaults, 2026-12-26). */
    private static final Map<String, String> UNDO_THE_TEST_PROFILE = Map.of(
        "mezo.companion.conversation.enabled", "true",
        "mezo.companion.conversation.fast-path.enabled", "true",
        "mezo.feature.contextual-feed.enabled", "true",
        // off in production; a case set that measures these turns them on for itself
        "mezo.feature.team-chat.enabled", "false",
        "mezo.proactive.advice-card.enabled", "false",
        "mezo.character.council-debate.cross-talk", "false",
        "mezo.character.szakertok.min-covered-days", "4",
        // the ITs give the retrievers 5 s so a slow runner cannot time them out; the production arm keeps the real budget
        "mezo.companion.memory-platform.execution.retriever-timeout-ms", "200",
        "mezo.companion.memory-platform.execution.background-retriever-timeout-ms",
        "${MEZO_MEMORY_BACKGROUND_RETRIEVER_TIMEOUT_MS:2000}");

    /** Deployment entries without a {@code ${NAME}} placeholder in {@code application.yml}, and the key each binds. */
    static final Map<String, String> BOUND_BY_NAME = Map.of(
        "MEZO_COMPANION_LLM_PROVIDER", "mezo.companion.llm.provider",
        "MEZO_COMPANION_ACTIONS_ENABLED", "mezo.companion.actions.enabled",
        "MEZO_FEATURE_COMPANION_ENABLED", "mezo.feature.companion.enabled",
        "MEZO_FEATURE_PROACTIVE_ENABLED", "mezo.feature.proactive.enabled",
        "MEZO_FEATURE_LLM_LOG_ENABLED", "mezo.feature.llm-log.enabled");

    private EvalProductionArm() {
    }

    @SuppressWarnings("unchecked")
    public static Map<String, String> properties(Path deploymentYaml) {
        Map<String, Object> root;
        try (Reader reader = Files.newBufferedReader(deploymentYaml)) {
            root = new Yaml().load(reader);
        } catch (IOException e) {
            throw new IllegalStateException("Cannot read " + deploymentYaml.toAbsolutePath(), e);
        }
        Map<String, Object> podSpec = (Map<String, Object>) dig(root, "spec", "template", "spec");
        Map<String, String> properties = new LinkedHashMap<>();
        for (Map<String, Object> container : (List<Map<String, Object>>) podSpec.get("containers")) {
            for (Map<String, Object> env : (List<Map<String, Object>>) container.getOrDefault("env", List.of())) {
                String name = String.valueOf(env.get("name"));
                Object value = env.get("value");
                // a spending fuse is never copied; MEZO_ATLAS_CONTEXT_BUDGET is the prompt's context budget, not money
                boolean fuse = name.contains("BUDGET") && !name.startsWith("MEZO_ATLAS_");
                if (value != null && !fuse && PREFIXES.stream().anyMatch(name::startsWith)
                    && NEVER.stream().noneMatch(name::contains)) {
                    properties.put(name, value.toString());
                }
            }
        }
        if (!properties.containsKey("MEZO_COMPANION_LLM_PROVIDER")) {
            throw new IllegalStateException("No MEZO_COMPANION_LLM_PROVIDER in " + deploymentYaml + ": wrong file?");
        }
        BOUND_BY_NAME.forEach((name, key) -> {
            if (properties.containsKey(name)) {
                properties.put(key, properties.get(name));
            }
        });
        properties.putAll(UNDO_THE_TEST_PROFILE);
        return properties;
    }

    @SuppressWarnings("unchecked")
    private static Object dig(Map<String, Object> map, String... path) {
        Object current = map;
        for (String key : path) {
            current = ((Map<String, Object>) current).get(key);
        }
        return current;
    }
}
