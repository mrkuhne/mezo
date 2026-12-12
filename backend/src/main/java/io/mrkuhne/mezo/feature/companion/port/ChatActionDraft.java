package io.mrkuhne.mezo.feature.companion.port;

import java.util.Map;

/**
 * One action Boop prepared in a turn (mezo-r36n9.407): nothing is written to any domain yet, the owner's tap on the
 * stored card does that.
 *
 * @param type       the card's type ({@code water}, {@code meal}, …)
 * @param payload    what the card shows and the tap will execute
 * @param correction true when it replaces an earlier, still untapped card of the same type
 */
public record ChatActionDraft(String type, Map<String, Object> payload, boolean correction) {
}
