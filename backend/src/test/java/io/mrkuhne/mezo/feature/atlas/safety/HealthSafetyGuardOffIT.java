package io.mrkuhne.mezo.feature.atlas.safety;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.WaterLogRequest;
import io.mrkuhne.mezo.feature.atlas.agent.AtlasAgentTest;
import io.mrkuhne.mezo.feature.atlas.safety.service.HealthSafetyGuard;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionHandlers;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.meal.service.WaterLogService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.test.context.TestPropertySource;

/** The other state of the switch: no guard bean, no decorator, handlers exactly as they were. */
@AtlasAgentTest
@TestPropertySource(properties = "mezo.feature.atlas-safety-guard.enabled=false")
class HealthSafetyGuardOffIT extends AbstractIntegrationTest {

    @Autowired private ObjectProvider<HealthSafetyGuard> guard;
    @Autowired private ChatActionHandlers handlers;
    @Autowired private WaterLogService water;
    @Autowired private DatabasePopulator users;
    @Autowired private OwnerToday today;

    @Test
    void testSwitchOff_shouldLeaveHandlersUntouched_whenTheGuardIsDisabled() {
        UUID user = users.populateUser("off-" + UUID.randomUUID() + "@test.local");
        water.logWater(user, WaterLogRequest.builder().amountMl(4800).date(today.today()).clientRef(UUID.randomUUID()).build());

        assertThat(guard.getIfAvailable()).isNull();
        assertThat(handlers.require("water").prepare(user, Map.of("amountMl", 500))).doesNotContainKey("confirmationRequired");
        assertThat(handlers.require("test_dose").prepare(user, Map.of("text", "Növeld a dózist 10 mg-ra."))).containsKey("text");
    }
}
