package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

/**
 * Atlas 1.2 (mezo-r36n9.485.2): the ONE "current fact" rule. A knowledge fact is current on {@code asOf} when it is not
 * deleted, not superseded, and its validity window contains the day: {@code valid_from} null ("since unknown") or on
 * or before it, {@code valid_to} null or on or after it. {@code include_in_prompt} is NOT part of the rule — it stays
 * the prompt's own filter; the rule decides current versus historical.
 *
 * <p>Every reader applies it only while {@code mezo.companion.atlas.current-rule} is on; off, {@link #keepCurrent}
 * returns its input unchanged and {@link #asOfIfOn()} is empty, so the old queries run byte-identical. {@code asOf}
 * is always the owner's today ({@link OwnerToday}), never the server date.
 */
@Component
@RequiredArgsConstructor
public class CurrentFactRule {

    /** The named SQL parameter {@link #sql(String)} binds. */
    public static final String AS_OF_PARAM = "currentAsOf";

    private final AtlasMemoryProperties atlas;
    private final OwnerToday ownerToday;

    /** The pure rule. */
    public static boolean isCurrent(KnowledgeFactEntity fact, LocalDate asOf) {
        return !fact.isDeleted()
                && fact.getSupersededBy() == null
                && (fact.getValidFrom() == null || !fact.getValidFrom().isAfter(asOf))
                && (fact.getValidTo() == null || !fact.getValidTo().isBefore(asOf));
    }

    /** The same rule as one SQL predicate over a {@code knowledge_fact} alias; binds {@code :currentAsOf}. */
    public static String sql(String alias) {
        return "(" + alias + ".is_deleted = false and " + alias + ".superseded_by is null"
                + " and (" + alias + ".valid_from is null or " + alias + ".valid_from <= :" + AS_OF_PARAM + ")"
                + " and (" + alias + ".valid_to is null or " + alias + ".valid_to >= :" + AS_OF_PARAM + "))";
    }

    public boolean on() {
        return atlas.currentRule();
    }

    /** The owner's today while the switch is on; empty when off (the caller keeps its old query). */
    public Optional<LocalDate> asOfIfOn() {
        return on() ? Optional.of(ownerToday.today()) : Optional.empty();
    }

    /** The current subset of {@code facts}, order kept; the input itself while the switch is off. */
    public List<KnowledgeFactEntity> keepCurrent(List<KnowledgeFactEntity> facts) {
        if (!on()) {
            return facts;
        }
        LocalDate asOf = ownerToday.today();
        return facts.stream().filter(f -> isCurrent(f, asOf)).toList();
    }

    /** One fact through the rule; always true while the switch is off. */
    public boolean passes(KnowledgeFactEntity fact) {
        return !on() || isCurrent(fact, ownerToday.today());
    }
}
