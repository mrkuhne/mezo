package io.mrkuhne.mezo.feature.atlas.core.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;

class AtlasDataUseServiceIT extends AbstractIntegrationTest {

    @Autowired private AtlasDataUseService dataUse;
    @Autowired private UserPopulator users;

    @Test
    void testAll_shouldAllowEveryDomain_whenNothingWasChanged() {
        UUID owner = users.createUser().getId();

        assertThat(dataUse.all(owner)).containsOnlyKeys(AtlasDataUseService.DOMAINS).containsValues(true)
            .doesNotContainValue(false);
        assertThat(AtlasDataUseService.DOMAINS).hasSize(11);
        assertThat(dataUse.allowed(owner, "sleep")).isTrue();
    }

    @Test
    void testSet_shouldSwitchOnlyTheNamedDomains() {
        UUID owner = users.createUser().getId();

        dataUse.set(owner, Map.of("journal", false, "people", false));
        dataUse.set(owner, Map.of("people", true));

        assertThat(dataUse.allowed(owner, "journal")).isFalse();
        assertThat(dataUse.allowed(owner, "people")).isTrue();
        assertThat(dataUse.allowed(owner, "sleep")).isTrue();
        assertThat(dataUse.all(owner)).containsEntry("journal", false).containsEntry("sleep", true);
    }

    @Test
    void testSet_shouldRejectAnUnknownDomain_andChangeNothing() {
        UUID owner = users.createUser().getId();

        assertThatThrownBy(() -> dataUse.set(owner, Map.of("journal", false, "astrology", false)))
            .isInstanceOfSatisfying(SystemRuntimeErrorException.class, e -> assertThat(e.getStatus()).isEqualTo(HttpStatus.BAD_REQUEST));

        assertThat(dataUse.allowed(owner, "journal")).isTrue();
    }

    @Test
    void testAllowed_shouldFailClosed_forAnUnknownDomain() {
        assertThat(dataUse.allowed(users.createUser().getId(), "astrology")).isFalse();
    }

    @Test
    void testSet_shouldBeIsolatedPerOwner() {
        UUID a = users.createUser().getId();
        UUID b = users.createUser().getId();

        dataUse.set(a, Map.of("body", false));

        assertThat(dataUse.allowed(a, "body")).isFalse();
        assertThat(dataUse.allowed(b, "body")).isTrue();
    }
}
