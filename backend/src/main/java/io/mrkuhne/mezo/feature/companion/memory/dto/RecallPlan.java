package io.mrkuhne.mezo.feature.companion.memory.dto;

import java.util.List;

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
 */
public record RecallPlan(int maxItems, int fullItems, int shortChars, int maxChars, List<String> alreadySaid) {

    public RecallPlan {
        alreadySaid = List.copyOf(alreadySaid);
    }
}
