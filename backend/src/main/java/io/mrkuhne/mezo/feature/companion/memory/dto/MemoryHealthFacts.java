package io.mrkuhne.mezo.feature.companion.memory.dto;

import java.time.Instant;

/**
 * Atlas 5.1: everything one health check measured, before any rule judges it. Counts, ages and timings over the whole
 * installation; no user id and no text.
 *
 * @param canaryOk              the canary embedding (and its index query) answered in this check
 * @param previousCanaryOk      it did in the check before ({@code true} when there was none)
 * @param embedFailures         failed real embedding calls in 24 hours
 * @param embedRecovered        a real embedding call succeeded after the last failed one
 * @param embedLastFailureAt    the newest failed real embedding call in 24 hours, {@code null} when there is none
 * @param vectorsMissing        active memories older than 2 hours without a ready vector of the served generation
 * @param writesLost            chat turns and daily summaries older than 26 hours without a memory row
 * @param jobsDead              durable jobs given up in 7 days, or unfinished for more than 3 hours
 * @param synthesisOn           the nightly synthesis is switched on
 * @param synthesisLastDone     its newest trace, {@code null} when it never ran
 * @param servedVersion         the vector generation the recall serves
 * @param measuredVersion       the one the thresholds were measured on
 * @param recalls               recalls in 7 days
 * @param recallsPartial        of them, those that lost a retriever
 * @param fallbacks             chat recalls in 7 days answered from facts only
 * @param coldEmbedSamples      question embeddings in 7 days that came after a pause over 5 minutes
 * @param coldEmbedP50Ms        their median time
 * @param attributed            answers of 30 days whose used memories were checked
 * @param attributionFailed     answers of 30 days where that check failed
 * @param shown                 memories shown to the attributed answers
 * @param used                  of them, those an answer used
 * @param labelsOn              sensitivity labels are being written
 * @param unlabelled            active memories older than 2 hours without a label
 * @param longestMessages       messages of the longest conversation
 * @param longestChars          characters of the largest conversation
 * @param lastQuestionAt        the newest chat question, {@code null} when there is none
 */
public record MemoryHealthFacts(
        boolean canaryOk, boolean previousCanaryOk,
        long embedFailures, boolean embedRecovered, Instant embedLastFailureAt,
        long vectorsMissing, long writesLost, long jobsDead,
        boolean synthesisOn, Instant synthesisLastDone,
        String servedVersion, String measuredVersion,
        long recalls, long recallsPartial, long fallbacks,
        long coldEmbedSamples, Double coldEmbedP50Ms,
        long attributed, long attributionFailed, long shown, long used,
        boolean labelsOn, long unlabelled,
        long longestMessages, long longestChars,
        Instant lastQuestionAt) {
}
