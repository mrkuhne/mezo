package io.mrkuhne.mezo.feature.atlas.core.listener;

import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.biometrics.checkin.service.CheckInSavedEvent;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.train.service.WorkoutFinishedEvent;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.Map;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

/**
 * Writes the semantic events the other capabilities read from the existing after-commit events. Runs after the
 * caller's commit on its own thread and never throws: a failed write is a log line, not a failed workout.
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_CORE_SWITCH, havingValue = "true")
public class AtlasEventListener {

    private final AtlasEventService events;
    private final OwnerToday ownerToday;

    @Async
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void onWorkoutFinished(WorkoutFinishedEvent event) {
        try {
            events.record(event.createdBy(), AtlasEventService.WORKOUT_FINISHED, "workout", event.workoutSessionId(),
                ownerToday.now(), Map.of(), "workout_finished:" + event.workoutSessionId());
        } catch (RuntimeException e) {
            log.warn("Atlas event not written: type={} error={}", AtlasEventService.WORKOUT_FINISHED, e.getClass().getSimpleName());
        }
    }

    /** One event per saved day: saving the same day's check-in again does not add a second one. */
    @Async
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void onCheckInSaved(CheckInSavedEvent event) {
        try {
            events.record(event.userId(), AtlasEventService.CHECKIN_SAVED, "check_in", null,
                ownerToday.now(), Map.of("date", event.date().toString()), "checkin_saved:" + event.date());
        } catch (RuntimeException e) {
            log.warn("Atlas event not written: type={} error={}", AtlasEventService.CHECKIN_SAVED, e.getClass().getSimpleName());
        }
    }
}
