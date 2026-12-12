package io.mrkuhne.mezo.feature.atlas.core.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.feature.atlas.core.entity.AtlasEventEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.Instant;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;

class AtlasEventServiceIT extends AbstractIntegrationTest {

    private static final Instant T0 = Instant.parse("2026-12-10T08:00:00Z");

    @Autowired private AtlasEventService events;
    @Autowired private UserPopulator users;

    private Optional<UUID> record(UUID owner, String type, int minutes, String key) {
        return events.record(owner, type, "workout", UUID.randomUUID(), T0.plusSeconds(minutes * 60L), Map.of("n", minutes), key);
    }

    @Test
    void testRecord_shouldBeIdempotentOnTheKey() {
        UUID owner = users.createUser().getId();

        Optional<UUID> first = record(owner, AtlasEventService.WORKOUT_FINISHED, 0, "k1");
        Optional<UUID> second = record(owner, AtlasEventService.WORKOUT_FINISHED, 5, "k1");

        assertThat(first).isPresent();
        assertThat(second).isEmpty();
        assertThat(events.since(owner, null, 10)).hasSize(1);
    }

    @Test
    void testRecord_shouldAllowTheSameKeyForAnotherOwner() {
        UUID a = users.createUser().getId();
        UUID b = users.createUser().getId();

        assertThat(record(a, AtlasEventService.CHECKIN_SAVED, 0, "same")).isPresent();
        assertThat(record(b, AtlasEventService.CHECKIN_SAVED, 0, "same")).isPresent();
    }

    @Test
    void testRecord_shouldStoreNullablePartsAsNull() {
        UUID owner = users.createUser().getId();

        events.record(owner, AtlasEventService.REVIEW_READY, null, null, T0, null, "review-1");

        AtlasEventEntity stored = events.since(owner, null, 10).getFirst();
        assertThat(stored.getObjectKind()).isNull();
        assertThat(stored.getObjectId()).isNull();
        assertThat(stored.getPayload()).isNull();
        assertThat(stored.getSeenAt()).isNull();
    }

    @Test
    void testRecord_shouldRejectABlankTypeOrKey() {
        UUID owner = users.createUser().getId();

        assertThatThrownBy(() -> events.record(owner, " ", null, null, T0, null, "k")).isInstanceOf(SystemRuntimeErrorException.class);
        assertThatThrownBy(() -> events.record(owner, "t", null, null, T0, null, null)).isInstanceOf(SystemRuntimeErrorException.class);
    }

    @Test
    void testSince_shouldReturnOldestFirstAfterTheCursor_cappedByTheLimit() {
        UUID owner = users.createUser().getId();
        record(owner, AtlasEventService.WORKOUT_FINISHED, 30, "c");
        record(owner, AtlasEventService.WORKOUT_FINISHED, 10, "a");
        record(owner, AtlasEventService.CHECKIN_SAVED, 20, "b");

        assertThat(events.since(owner, null, 10)).extracting(AtlasEventEntity::getDedupeKey).containsExactly("a", "b", "c");
        assertThat(events.since(owner, T0.plusSeconds(10 * 60L), 10)).extracting(AtlasEventEntity::getDedupeKey).containsExactly("b", "c");
        assertThat(events.since(owner, null, 2)).extracting(AtlasEventEntity::getDedupeKey).containsExactly("a", "b");
        assertThat(events.since(owner, null, 0)).hasSize(1);
        assertThat(events.since(owner, null, 10_000)).hasSize(3);
    }

    @Test
    void testRecent_shouldFilterByTypeAndHalfOpenRange() {
        UUID owner = users.createUser().getId();
        record(owner, AtlasEventService.WORKOUT_FINISHED, 0, "a");
        record(owner, AtlasEventService.CHECKIN_SAVED, 10, "b");
        record(owner, AtlasEventService.WORKOUT_FINISHED, 20, "c");

        Instant from = T0;
        Instant to = T0.plusSeconds(20 * 60L);
        assertThat(events.recent(owner, Set.of(), from, to)).extracting(AtlasEventEntity::getDedupeKey).containsExactly("a", "b");
        assertThat(events.recent(owner, Set.of(AtlasEventService.WORKOUT_FINISHED), from, to.plusSeconds(1)))
            .extracting(AtlasEventEntity::getDedupeKey).containsExactly("a", "c");
        assertThat(events.recent(users.createUser().getId(), null, from, to)).isEmpty();
    }

    @Test
    void testMarkSeen_shouldStampOnce_andRefuseAForeignOrMissingEvent() {
        UUID owner = users.createUser().getId();
        UUID stranger = users.createUser().getId();
        UUID id = record(owner, AtlasEventService.WORKOUT_FINISHED, 0, "a").orElseThrow();

        events.markSeen(owner, id);
        Instant firstSeen = events.since(owner, null, 1).getFirst().getSeenAt();
        events.markSeen(owner, id);

        assertThat(firstSeen).isNotNull();
        assertThat(events.since(owner, null, 1).getFirst().getSeenAt()).isEqualTo(firstSeen);
        assertThatThrownBy(() -> events.markSeen(stranger, id)).isInstanceOfSatisfying(SystemRuntimeErrorException.class,
            e -> assertThat(e.getStatus()).isEqualTo(HttpStatus.NOT_FOUND));
        assertThatThrownBy(() -> events.markSeen(owner, UUID.randomUUID())).isInstanceOf(SystemRuntimeErrorException.class);
    }
}
