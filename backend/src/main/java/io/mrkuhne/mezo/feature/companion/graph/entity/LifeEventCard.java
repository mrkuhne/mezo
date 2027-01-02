package io.mrkuhne.mezo.feature.companion.graph.entity;

import java.util.Map;

/**
 * mezo-r36n9.606: the sentence A heted asks about a LIFE_EVENT candidate. It lives in
 * {@code knowledge_node.meta} beside the short node title, which every other reader (weekly review,
 * dossier, graph) uses as a label.
 */
public final class LifeEventCard {

    /** The {@code meta} key the sentence is stored under. */
    public static final String META_KEY = "cardSentence";

    private LifeEventCard() {
    }

    /** The stored sentence, or null (older candidates and every other kind have none). */
    public static String sentence(Map<String, Object> meta) {
        return meta != null && meta.get(META_KEY) instanceof String s && !s.isBlank() ? s : null;
    }
}
