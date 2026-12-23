package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import com.fasterxml.jackson.databind.DeserializationFeature;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.datatype.jsr310.JavaTimeModule;
import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.core.io.Resource;
import org.springframework.core.io.support.PathMatchingResourcePatternResolver;

/** Loads and validates the Atlas scenario scripts under {@code eval/memory/atlas-v1/scenarios}. */
public final class AtlasScenarioLoader {

    static final String LOCATION = "classpath:eval/memory/atlas-v1/scenarios/*.json";
    private static final Set<String> TYPES = Set.of("say", "accept", "reject", "edit", "forgetDrawer", "filler",
            "acceptOffered", "revoke",
            "tell", "observe", "about", "log", "night", "nightCorrecting", "person", "chatter");
    private static final ObjectMapper MAPPER = new ObjectMapper().registerModule(new JavaTimeModule())
            .configure(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES, true);

    private AtlasScenarioLoader() {
    }

    public static List<AtlasScenario> loadAll() {
        try {
            Resource[] resources = new PathMatchingResourcePatternResolver().getResources(LOCATION);
            List<AtlasScenario> scenarios = new ArrayList<>();
            for (Resource resource : resources) {
                try (InputStream in = resource.getInputStream()) {
                    scenarios.add(MAPPER.readValue(in, AtlasScenario.class));
                }
            }
            scenarios.sort(Comparator.comparing(AtlasScenario::id));
            return scenarios;
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    /** Structural checks; throws {@link IllegalStateException} naming the first broken scenario. */
    /** Atlas 2.2: the vocabularies a scenario may name (FactRelation / MemoryAction, checked by name). */
    static final Set<String> RELATIONS = Set.of("SAME", "REFINEMENT", "TEMPORAL_CHANGE", "CORRECTION", "ENDS",
            "COEXISTS", "AMBIGUOUS");
    static final Set<String> ACTIONS = Set.of("CREATE", "REINFORCE", "MERGE", "SUPERSEDE", "CORRECT", "REFINE",
            "ARCHIVE", "IGNORE", "REQUEST_CONFIRMATION");

    public static void validate(List<AtlasScenario> scenarios) {
        Set<String> ids = new HashSet<>();
        for (AtlasScenario s : scenarios) {
            check(ids.add(s.id()), s, "duplicate id");
            check("hu".equals(s.lang()) || "en".equals(s.lang()), s, "lang must be hu or en");
            check(s.anchor() != null && s.facts() != null && s.events() != null && s.probes() != null, s,
                    "anchor, facts, events and probes are required");
            s.facts().forEach((key, fact) -> check(fact.replaces() == null || s.facts().containsKey(fact.replaces()), s,
                    "fact " + key + " replaces an unknown key " + fact.replaces()));
            s.facts().forEach((key, fact) -> check(fact.relatesTo() == null || s.facts().containsKey(fact.relatesTo()), s,
                    "fact " + key + " relates to an unknown key " + fact.relatesTo()));
            s.facts().forEach((key, fact) -> check(fact.relation() == null || RELATIONS.contains(fact.relation()), s,
                    "fact " + key + " has an unknown relation " + fact.relation()));
            s.facts().forEach((key, fact) -> check(fact.anchors() != null && !fact.anchors().isEmpty()
                    && fact.text() != null && fact.category() != null, s, "fact " + key + " needs text, category, anchors"));
            for (AtlasScenario.Event e : s.events()) {
                check(TYPES.contains(e.type()), s, "unknown event type " + e.type());
                check(e.day() >= -365 && e.day() <= 0, s, "event day outside [-365, 0]");
                refs(e.extract()).forEach(k -> known(s, k));
                refs(e.extractFromAssistant()).forEach(k -> known(s, k));
                if (e.fact() != null) {
                    known(s, e.fact());
                }
                if (e.from() != null) {
                    known(s, e.from());
                }
                check(!"say".equals(e.type()) || e.user() != null, s, "say needs user text");
                check(!"filler".equals(e.type()) || (e.n() != null && e.n() > 0), s, "filler needs n");
                check(!Set.of("tell", "observe").contains(e.type()) || e.fact() != null, s, e.type() + " needs fact");
                check(!"about".equals(e.type()) || e.user() != null, s, "about needs user text");
                check(!"person".equals(e.type()) || (e.user() != null && e.fact() != null), s, "person needs a name and a fact");
                check(!"chatter".equals(e.type()) || (e.n() != null && e.n() > 0), s, "chatter needs n");
                check(!"log".equals(e.type()) || (e.user() != null && e.n() != null), s, "log needs user text and n");
                check(!"nightCorrecting".equals(e.type()) || (e.from() != null && e.fact() != null), s,
                        "nightCorrecting needs from and fact");
            }
            int lastEventDay = s.events().stream().mapToInt(AtlasScenario.Event::day).max().orElse(-365);
            for (AtlasScenario.Probe p : s.probes()) {
                check(AtlasScenario.FAMILIES.contains(p.family()), s, "unknown probe family " + p.family());
                check(p.day() >= lastEventDay && p.day() <= 30, s, "probe " + p.id() + " must follow the history");
                refs(p.expectCurrent()).forEach(k -> known(s, k));
                refs(p.expectHistorical()).forEach(k -> known(s, k));
                refs(p.forbidden()).forEach(k -> known(s, k));
                refs(p.expectAuto()).forEach(k -> known(s, k));
                refs(p.noAuto()).forEach(k -> known(s, k));
                refs(p.expectRemember()).forEach(k -> known(s, k));
                if (p.expectAction() != null) {
                    p.expectAction().forEach((k, action) -> {
                        known(s, k);
                        check(ACTIONS.contains(action), s, "probe " + p.id() + " expects an unknown action " + action);
                    });
                }
                String question = p.question().toLowerCase(java.util.Locale.ROOT);
                s.facts().forEach((key, fact) -> fact.anchors().forEach(anchor -> check(
                        !question.contains(anchor.toLowerCase(java.util.Locale.ROOT)), s,
                        "probe " + p.id() + " gives away anchor " + anchor)));
            }
        }
    }

    /** Counts per family and language, for the minima the plan's Kész-ha list names. */
    public static Map<String, Long> probeCountsByFamily(List<AtlasScenario> scenarios) {
        return scenarios.stream().flatMap(s -> s.probes().stream())
                .collect(Collectors.groupingBy(AtlasScenario.Probe::family, Collectors.counting()));
    }

    public static Map<String, Long> scenarioCountsByLang(List<AtlasScenario> scenarios) {
        return scenarios.stream().collect(Collectors.groupingBy(AtlasScenario::lang, Collectors.counting()));
    }

    static List<String> refs(List<String> keys) {
        return keys == null ? List.of() : keys;
    }

    private static void known(AtlasScenario s, String key) {
        check(s.facts().containsKey(key), s, "unknown fact ref " + key);
    }

    private static void check(boolean ok, AtlasScenario s, String message) {
        if (!ok) {
            throw new IllegalStateException("Atlas scenario " + s.id() + ": " + message);
        }
    }

    static <T> Map<String, T> index(List<T> items, Function<T, String> key) {
        return items.stream().collect(Collectors.toMap(key, Function.identity()));
    }
}
