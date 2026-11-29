package io.mrkuhne.mezo.feature.capacity.service;

import java.time.LocalDate;
import java.util.HashMap;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

/**
 * Which newer block took over a done move's two days (mezo-kpe9s): two optional keys beside the move's own fields in
 * {@code day_adjustment.payload}. {@link DayAdjustmentService#settleForPlanChange} writes them when a block really
 * starts, because a block's stored start date does not say when it started running. They are not part of
 * {@link AdjustmentPayload}, so they never reach the API.
 */
final class MoveDayOwners {

    static final String FROM_DAY_BLOCK = "fromDayBlockId";
    static final String TO_DAY_BLOCK = "toDayBlockId";

    private MoveDayOwners() {
    }

    /** The newer block that owns the move's old day; empty while the move does. */
    static Optional<UUID> ofFromDay(Map<String, Object> payload) {
        return read(payload, FROM_DAY_BLOCK);
    }

    /** The newer block that owns the move's new day; empty while the move does. */
    static Optional<UUID> ofToDay(Map<String, Object> payload) {
        return read(payload, TO_DAY_BLOCK);
    }

    /**
     * {@code payload} with every day of {@code move} from {@code today} on handed to {@code block} (empty: back to the
     * move). A day that has passed keeps its owner.
     */
    static Map<String, Object> handOver(Map<String, Object> payload, AdjustmentPayload.MoveSessionDay move,
                                        LocalDate today, Optional<UUID> block) {
        Map<String, Object> out = new HashMap<>(payload);
        write(out, FROM_DAY_BLOCK, move.fromDate(), today, block);
        write(out, TO_DAY_BLOCK, move.toDate(), today, block);
        return out;
    }

    private static void write(Map<String, Object> out, String key, LocalDate day, LocalDate today,
                              Optional<UUID> block) {
        if (day.isBefore(today)) {
            return;
        }
        block.ifPresentOrElse(id -> out.put(key, id.toString()), () -> out.remove(key));
    }

    /** A value that is not an id counts as absent: a read never fails on it. */
    private static Optional<UUID> read(Map<String, Object> payload, String key) {
        if (payload == null || !(payload.get(key) instanceof String id)) {
            return Optional.empty();
        }
        try {
            return Optional.of(UUID.fromString(id));
        } catch (IllegalArgumentException e) {
            return Optional.empty();
        }
    }
}
