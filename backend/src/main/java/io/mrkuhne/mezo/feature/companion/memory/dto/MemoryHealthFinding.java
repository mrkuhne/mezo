package io.mrkuhne.mezo.feature.companion.memory.dto;

/**
 * Atlas 5.1: one signal of one check. {@code value} is the measured number ({@code null} when there was nothing to
 * measure), {@code limit} the number it is held against. Numbers only, never text.
 */
public record MemoryHealthFinding(MemoryHealthSignal signal, boolean fired, Double value, Double limit) {

    public static MemoryHealthFinding of(MemoryHealthSignal signal, boolean fired, Number value, Number limit) {
        return new MemoryHealthFinding(signal, fired,
                value == null ? null : value.doubleValue(), limit == null ? null : limit.doubleValue());
    }
}
