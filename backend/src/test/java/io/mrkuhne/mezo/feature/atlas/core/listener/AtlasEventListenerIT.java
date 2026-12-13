package io.mrkuhne.mezo.feature.atlas.core.listener;

import static java.util.concurrent.TimeUnit.SECONDS;
import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;

import io.mrkuhne.mezo.feature.atlas.core.entity.AtlasEventEntity;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.biometrics.checkin.service.CheckInSavedEvent;
import io.mrkuhne.mezo.feature.train.service.WorkoutFinishedEvent;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/** The after-commit events of the workout and check-in features become atlas events, and a failure never reaches the caller. */
class AtlasEventListenerIT extends AbstractIntegrationTest {

    @Autowired private ApplicationEventPublisher publisher;
    @Autowired private PlatformTransactionManager transactionManager;
    @Autowired private AtlasEventService events;
    @Autowired private UserPopulator users;

    private void publishInTransaction(Object event) {
        new TransactionTemplate(transactionManager).executeWithoutResult(status -> publisher.publishEvent(event));
    }

    private List<AtlasEventEntity> eventsOf(UUID owner) {
        return events.since(owner, Instant.EPOCH, 100);
    }

    @Test
    void testOnWorkoutFinished_shouldWriteOneEvent_evenWhenPublishedTwice() {
        UUID owner = users.createUser().getId();
        UUID workout = UUID.randomUUID();

        publishInTransaction(new WorkoutFinishedEvent(owner, workout));
        publishInTransaction(new WorkoutFinishedEvent(owner, workout));

        await().atMost(5, SECONDS).untilAsserted(() -> assertThat(eventsOf(owner)).hasSize(1));
        AtlasEventEntity event = eventsOf(owner).getFirst();
        assertThat(event.getType()).isEqualTo(AtlasEventService.WORKOUT_FINISHED);
        assertThat(event.getObjectKind()).isEqualTo("workout");
        assertThat(event.getObjectId()).isEqualTo(workout);
    }

    @Test
    void testOnCheckInSaved_shouldWriteOneEventPerDay() {
        UUID owner = users.createUser().getId();
        LocalDate day = LocalDate.of(2026, 12, 11);

        publishInTransaction(new CheckInSavedEvent(owner, day));
        publishInTransaction(new CheckInSavedEvent(owner, day));
        publishInTransaction(new CheckInSavedEvent(owner, day.plusDays(1)));

        await().atMost(5, SECONDS).untilAsserted(() -> assertThat(eventsOf(owner)).hasSize(2));
        assertThat(eventsOf(owner)).allSatisfy(e -> assertThat(e.getType()).isEqualTo(AtlasEventService.CHECKIN_SAVED));
        assertThat(eventsOf(owner)).extracting(e -> e.getPayload().get("date")).containsExactlyInAnyOrder("2026-12-11", "2026-12-12");
    }

    @Test
    void testListener_shouldNeverFailTheCallersTransaction_whenTheEventCannotBeWritten() {
        UUID unknownOwner = UUID.randomUUID(); // no such account: the insert violates the owner foreign key
        UUID owner = users.createUser().getId();

        publishInTransaction(new WorkoutFinishedEvent(unknownOwner, UUID.randomUUID())); // must not throw
        publishInTransaction(new WorkoutFinishedEvent(owner, UUID.randomUUID()));

        await().atMost(5, SECONDS).untilAsserted(() -> assertThat(eventsOf(owner)).hasSize(1));
        assertThat(eventsOf(unknownOwner)).isEmpty();
    }
}
