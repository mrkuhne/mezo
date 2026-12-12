package io.mrkuhne.mezo.feature.atlas.living.service;

import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasUncertainty;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;

/**
 * The living state of one day as the domain knows it (mezo-r36n9.420 W2): every field of the contract plus the
 * {@link Facts} the dashboard decision reads, so both sides rest on one computation. Every state is a plain string
 * whose known values are listed in {@code atlas-living.yml}.
 */
public record LivingState(
    LocalDate date, String timeOfDay, String dayPhase, String recoveryState, String loadState, String energyState,
    String activityPhase, String attentionLevel, String primaryContext, String visualMood, String motionIntensity,
    Progress progress, NextEvent nextEvent, double confidence, AtlasUncertainty uncertainty,
    List<AtlasEvidenceRef> evidence, Instant updatedAt, Instant validUntil, Facts facts) {

    public static final String UNKNOWN = "unknown";

    /** Planned items done today; {@code share} is 0 when nothing is planned. */
    public record Progress(int done, int planned, double share) {
    }

    /** {@code kind} is {@code workout} or {@code checkin}; {@code minutesUntil} 0 when due now or already started. */
    public record NextEvent(String kind, String title, Instant startsAt, int minutesUntil) {
    }

    /**
     * What the dashboard rules need beyond the states. {@code dayType} is {@code training}, {@code rest} or
     * {@code recovery}. {@code minutesUntilWorkout} is null unless a not-done planned window starts within the lead
     * time (0 when it already started). {@code checkinSlot} is the due slot or null.
     */
    public record Facts(boolean today, String lang, String dayType, boolean recoveryMode, boolean problem,
                        boolean workoutSoon, Integer minutesUntilWorkout, boolean workoutRunning, boolean checkinDue,
                        LocalTime checkinSlot, List<String> missingSignals, Instant nextPhaseBoundary,
                        Instant nextMidnight) {
    }
}
