package io.mrkuhne.mezo.feature.capacity.service;

import io.mrkuhne.mezo.feature.capacity.service.AdjustmentPayload.MoveSessionDay;
import java.time.LocalDate;
import java.util.HashMap;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.function.BiPredicate;

/**
 * Which newer block took over a done move's two days, and whether it trains there (mezo-kpe9s): optional keys beside
 * the move's own fields in {@code day_adjustment.payload}. {@link DayAdjustmentService} writes the block when it
 * really starts, because its stored start date does not say when it started running, and refreshes the training flag
 * on every sweep. Only days from today on are ever written, so a passed day is frozen. The keys are not part of
 * {@link AdjustmentPayload}, so they never reach the API.
 */
enum MoveDayOwners {
    FROM_DAY("fromDay"),
    TO_DAY("toDay");

    private final String blockKey;
    private final String trainsKey;

    MoveDayOwners(String prefix) {
        this.blockKey = prefix + "BlockId";
        this.trainsKey = prefix + "BlockTrains";
    }

    private LocalDate day(MoveSessionDay move) {
        return this == FROM_DAY ? move.fromDate() : move.toDate();
    }

    /**
     * The day belongs to the newer block that took it over. From today on, its plan is read as it is now
     * ({@code trainsOn}); a passed day keeps what was last saved.
     */
    boolean planOwns(Map<String, Object> payload, MoveSessionDay move, LocalDate today,
                     BiPredicate<UUID, LocalDate> trainsOn) {
        LocalDate day = day(move);
        return block(payload)
            .filter(id -> day.isBefore(today) ? Boolean.TRUE.equals(payload.get(trainsKey)) : trainsOn.test(id, day))
            .isPresent();
    }

    /** {@code payload} with the move's days from {@code today} on handed to {@code block} (empty: back to the move). */
    static Map<String, Object> handOver(Map<String, Object> payload, MoveSessionDay move, LocalDate today,
                                        Optional<UUID> block, BiPredicate<UUID, LocalDate> trainsOn) {
        Map<String, Object> out = new HashMap<>(payload);
        for (MoveDayOwners d : values()) {
            if (!d.day(move).isBefore(today)) {
                out.remove(d.blockKey);
                out.remove(d.trainsKey);
                block.ifPresent(id -> out.put(d.blockKey, id.toString()));
            }
        }
        return refresh(out, move, today, trainsOn);
    }

    /** {@code payload} with the training flag of every handed-over day from {@code today} on brought up to date. */
    static Map<String, Object> refresh(Map<String, Object> payload, MoveSessionDay move, LocalDate today,
                                       BiPredicate<UUID, LocalDate> trainsOn) {
        Map<String, Object> out = new HashMap<>(payload);
        for (MoveDayOwners d : values()) {
            LocalDate day = d.day(move);
            if (!day.isBefore(today)) {
                d.block(out).ifPresent(id -> out.put(d.trainsKey, trainsOn.test(id, day)));
            }
        }
        return out;
    }

    /** A value that is not an id counts as absent: a read never fails on it. */
    private Optional<UUID> block(Map<String, Object> payload) {
        if (payload == null || !(payload.get(blockKey) instanceof String id)) {
            return Optional.empty();
        }
        try {
            return Optional.of(UUID.fromString(id));
        } catch (IllegalArgumentException e) {
            return Optional.empty();
        }
    }
}
