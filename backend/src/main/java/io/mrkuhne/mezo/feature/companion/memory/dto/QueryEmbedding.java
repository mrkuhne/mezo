package io.mrkuhne.mezo.feature.companion.memory.dto;

import java.util.concurrent.Future;

/**
 * Atlas 4.4 (fast-recall): the embedding of one question, already under way while the turn reads everything else.
 *
 * @param text          exactly what is being embedded; it answers a retrieval only when that searches the same text
 * @param deadlineNanos the {@link System#nanoTime()} after which nobody waits for it any more
 */
public record QueryEmbedding(String text, Future<float[]> vector, long deadlineNanos) {
}
