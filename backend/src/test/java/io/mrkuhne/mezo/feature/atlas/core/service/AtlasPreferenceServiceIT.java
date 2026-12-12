package io.mrkuhne.mezo.feature.atlas.core.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.feature.atlas.core.repository.AtlasPreferenceRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;

class AtlasPreferenceServiceIT extends AbstractIntegrationTest {

    @Autowired private AtlasPreferenceService preferences;
    @Autowired private AtlasPreferenceRepository repository;
    @Autowired private UserPopulator users;

    @Test
    void testGet_shouldReturnTheFallback_whenNothingIsStored() {
        UUID owner = users.createUser().getId();

        assertThat(preferences.get(owner, "dashboard_personalised", Boolean.class, true)).isTrue();
        assertThat(preferences.get(owner, "limit", Integer.class, 7)).isEqualTo(7);
    }

    @Test
    void testPut_shouldRoundTripScalarsAndObjects() {
        UUID owner = users.createUser().getId();

        preferences.put(owner, "flag", false);
        preferences.put(owner, "count", 42);
        preferences.put(owner, "name", "reggel");
        preferences.put(owner, "map", Map.of("a", true));
        preferences.put(owner, "list", List.of("x", "y"));

        assertThat(preferences.get(owner, "flag", Boolean.class, true)).isFalse();
        assertThat(preferences.get(owner, "count", Integer.class, 0)).isEqualTo(42);
        assertThat(preferences.get(owner, "name", String.class, "")).isEqualTo("reggel");
        assertThat(preferences.get(owner, "map", Map.class, Map.of())).containsEntry("a", true);
        assertThat(preferences.get(owner, "list", List.class, List.of())).containsExactly("x", "y");
    }

    @Test
    void testPut_shouldReplaceTheValueInTheSameRow_whenCalledTwice() {
        UUID owner = users.createUser().getId();

        preferences.put(owner, "flag", true);
        preferences.put(owner, "flag", false);

        assertThat(preferences.get(owner, "flag", Boolean.class, true)).isFalse();
        assertThat(repository.findAll().stream().filter(p -> owner.equals(p.getCreatedBy()))).hasSize(1);
    }

    @Test
    void testGet_shouldBeIsolatedPerOwner() {
        UUID a = users.createUser().getId();
        UUID b = users.createUser().getId();

        preferences.put(a, "flag", false);

        assertThat(preferences.get(b, "flag", Boolean.class, true)).isTrue();
    }

    @Test
    void testGet_shouldReturnTheFallback_whenTheStoredValueCannotBeReadAsTheType() {
        UUID owner = users.createUser().getId();
        preferences.put(owner, "count", "not a number");

        assertThat(preferences.get(owner, "count", Integer.class, 5)).isEqualTo(5);
    }

    @Test
    void testPut_shouldRejectABlankOrOverlongKeyAndANullValue() {
        UUID owner = users.createUser().getId();

        assertThatThrownBy(() -> preferences.put(owner, " ", true)).isInstanceOf(SystemRuntimeErrorException.class)
            .extracting(e -> ((SystemRuntimeErrorException) e).getStatus()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThatThrownBy(() -> preferences.put(owner, "k".repeat(61), true)).isInstanceOf(SystemRuntimeErrorException.class);
        assertThatThrownBy(() -> preferences.put(owner, "k", null)).isInstanceOf(SystemRuntimeErrorException.class);
    }
}
