package io.mrkuhne.mezo.feature.companion.memory.dto;

import java.util.List;
import java.util.Map;

/**
 * Atlas 4.1 (mezo-r36n9.485.12): how one recall fills its share of the prompt. {@code null} on a request = the
 * policy's own token budget and nothing else (every caller but the budgeted chat turn).
 *
 * @param maxItems how many memories at most
 * @param fullItems how many of them whole; the rest are cut to {@code shortChars}. A pinned memory is always whole and
 *                  the two sides of a conflict always have the same form
 * @param shortChars characters of a shortened memory's text
 * @param maxChars characters of the whole block; the policy's token budget still applies when it is smaller
 * @param alreadySaid lines other prompt blocks carry: a memory that says nothing beyond one of them is left out
 * @param saidOfPeople what the prompt says about a person, by name: it stands only for a memory that names them, or
 *                     „szereti a csípőset” about somebody else would take the place of what he said about himself
 */
public record RecallPlan(int maxItems, int fullItems, int shortChars, int maxChars, List<String> alreadySaid,
        Map<String, List<String>> saidOfPeople) {

    public RecallPlan {
        alreadySaid = List.copyOf(alreadySaid);
        saidOfPeople = Map.copyOf(saidOfPeople);
    }

    public RecallPlan(int maxItems, int fullItems, int shortChars, int maxChars, List<String> alreadySaid) {
        this(maxItems, fullItems, shortChars, maxChars, alreadySaid, Map.of());
    }

    /** The same plan with {@code chars} of its room taken by something else in the block. */
    public RecallPlan without(int chars) {
        return new RecallPlan(maxItems, fullItems, shortChars, Math.max(0, maxChars - chars), alreadySaid,
                saidOfPeople);
    }
}
