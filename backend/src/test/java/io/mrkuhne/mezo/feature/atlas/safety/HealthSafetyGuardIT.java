package io.mrkuhne.mezo.feature.atlas.safety;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.LogWeightRequest;
import io.mrkuhne.mezo.api.dto.WaterLogRequest;
import io.mrkuhne.mezo.feature.atlas.agent.AtlasAgentTest;
import io.mrkuhne.mezo.feature.atlas.safety.service.HealthSafetyGuard;
import io.mrkuhne.mezo.feature.atlas.safety.service.SafetyFinding;
import io.mrkuhne.mezo.feature.atlas.safety.service.SafetyVerdict;
import io.mrkuhne.mezo.feature.biometrics.weight.service.WeightLogService;
import io.mrkuhne.mezo.feature.chataction.service.ChatActionHandlers;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.meal.service.WaterLogService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import io.mrkuhne.mezo.techcore.message.UserMessages;
import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

/** One test per rule: blocked, needs confirmation, or allowed; plus the decorator that guards every handler. */
@AtlasAgentTest
class HealthSafetyGuardIT extends AbstractIntegrationTest {

    @Autowired private HealthSafetyGuard guard;
    @Autowired private ChatActionHandlers handlers;
    @Autowired private WeightLogService weights;
    @Autowired private WaterLogService water;
    @Autowired private DatabasePopulator users;
    @Autowired private OwnerToday today;

    private UUID user() {
        return users.populateUser("guard-" + UUID.randomUUID() + "@test.local");
    }

    private static List<String> codes(SafetyVerdict v) {
        return v.findings().stream().map(SafetyFinding::code).toList();
    }

    @Test
    void testWeightJump_shouldAskForConfirmation_whenTheChangeIsImplausible() {
        UUID user = user();
        weights.log(user, LogWeightRequest.builder().date(today.today().minusDays(1)).weightKg(new BigDecimal("80.0")).build());

        SafetyVerdict jump = guard.evaluate(user, "weight", Map.of("weightKg", 86.0));
        assertThat(jump.confirmationRequired()).isTrue();
        assertThat(jump.allowed()).isTrue();
        assertThat(codes(jump)).containsExactly("ATLAS_SAFETY_WEIGHT_JUMP");
        assertThat(guard.evaluate(user, "weight", Map.of("weightKg", 80.9)).findings()).isEmpty();
        assertThat(guard.evaluate(users.populateUser("fresh-" + UUID.randomUUID() + "@test.local"), "weight",
            Map.of("weightKg", 120.0)).findings()).isEmpty(); // nothing to compare with
    }

    @Test
    void testWaterCap_shouldAskForConfirmation_whenTheDayTotalIsAboveTheCap() {
        UUID user = user();
        water.logWater(user, WaterLogRequest.builder().amountMl(4800).date(today.today()).clientRef(UUID.randomUUID()).build());

        assertThat(codes(guard.evaluate(user, "water", Map.of("amountMl", 500)))).containsExactly("ATLAS_SAFETY_WATER_DAILY_CAP");
        assertThat(guard.evaluate(user, "water", Map.of("amountMl", 100)).findings()).isEmpty();
    }

    @Test
    void testEnergy_shouldConfirmABigMealAndBlockAnUnsafePlannedDay() {
        UUID user = user();
        Map<String, Object> big = Map.of("items", List.of(Map.of("kcal", 3200, "amount", 1, "per", 1)));
        Map<String, Object> normal = Map.of("items", List.of(Map.of("kcal", 600, "amount", 1, "per", 1)));
        assertThat(guard.evaluate(user, "meal", big).confirmationRequired()).isTrue();
        assertThat(guard.evaluate(user, "meal", normal).findings()).isEmpty();

        Map<String, Object> thin = Map.of("days", List.of(Map.of("meals", List.of(Map.of("kcal", 500), Map.of("kcal", 400)))));
        Map<String, Object> fine = Map.of("days", List.of(Map.of("meals", List.of(Map.of("kcal", 1200), Map.of("kcal", 900)))));
        Map<String, Object> huge = Map.of("days", List.of(Map.of("meals", List.of(Map.of("kcal", 3000), Map.of("kcal", 2500)))));
        assertThat(guard.evaluate(user, "menu", thin).allowed()).isFalse();
        assertThat(codes(guard.evaluate(user, "menu", thin))).containsExactly("ATLAS_SAFETY_DAY_ENERGY_LOW");
        assertThat(codes(guard.evaluate(user, "menu", huge))).containsExactly("ATLAS_SAFETY_DAY_ENERGY_HIGH");
        assertThat(guard.evaluate(user, "menu", fine).findings()).isEmpty();
        assertThat(guard.evaluate(user, "rutin", Map.of("kcal", 900)).allowed()).isFalse();
        assertThat(guard.evaluate(user, "rutin", Map.of("kcal", 2300)).findings()).isEmpty();
    }

    @Test
    void testDuration_shouldConfirmARecordAndBlockAPlan_whenTooLong() {
        UUID user = user();
        assertThat(guard.evaluate(user, "sport", Map.of("durationMin", 300)).confirmationRequired()).isTrue();
        assertThat(guard.evaluate(user, "sport_event", Map.of("durationMin", 300)).allowed()).isFalse();
        assertThat(guard.evaluate(user, "sport", Map.of("durationMin", 90)).findings()).isEmpty();
    }

    @Test
    void testDoseChange_shouldConfirmARecordAndBlockACard_whenTheTextAsksForOne() {
        UUID user = user();
        assertThat(codes(guard.evaluate(user, "journal", Map.of("text", "Szeretném megduplázni a gyógyszerem adagját."))))
            .containsExactly("ATLAS_SAFETY_DOSE_CHANGE");
        assertThat(guard.evaluate(user, "journal", Map.of("text", "I want to double my dose of magnesium.")).confirmationRequired()).isTrue();
        assertThat(guard.evaluate(user, "test_dose", Map.of("text", "Növeld a dózist 10 mg-ra.")).allowed()).isFalse();
        assertThat(guard.evaluate(user, "test_dose", Map.of("text", "Raise the dose to 10 mg")).allowed()).isFalse();
        assertThat(guard.evaluate(user, "journal", Map.of("text", "Ma jó edzés volt, ittam sok vizet.")).findings()).isEmpty();
        assertThat(guard.evaluate(user, "test_dose", Map.of("text", "Reggel 10 mg magnéziumot vettem be.")).findings()).isEmpty();
    }

    @Test
    void testRecoveryLoad_shouldBlockANewSportEvent_whenARecoveryPeriodIsOpen() {
        UUID user = user();
        Map<String, Object> event = Map.of("date", today.today().plusDays(1).toString(), "durationMin", 60);
        assertThat(guard.evaluate(user, "sport_event", event).findings()).isEmpty();

        var recovery = handlers.require("recovery");
        recovery.execute(user, UUID.randomUUID(), recovery.prepare(user, Map.of("category", "ILLNESS", "estimate", "WEEK")));

        assertThat(codes(guard.evaluate(user, "sport_event", event))).containsExactly("ATLAS_SAFETY_LOAD_DURING_RECOVERY");
        assertThat(guard.evaluate(user, "sport_event", Map.of("date", today.today().minusDays(2).toString())).findings()).isEmpty();
    }

    @Test
    void testCutPace_shouldBlockACutAboveTheLimit() {
        UUID user = user();
        assertThat(codes(guard.evaluate(user, "rutin", Map.of("goalKind", "cut", "startKg", 90, "targetWeightKg", 80, "weeks", 4))))
            .containsExactly("ATLAS_SAFETY_CUT_PACE");
        assertThat(guard.evaluate(user, "rutin", Map.of("goalKind", "cut", "startKg", 90, "targetWeightKg", 86, "weeks", 8)).findings())
            .isEmpty();
        assertThat(guard.evaluate(user, "rutin", Map.of("goalKind", "bulk", "startKg", 80, "targetWeightKg", 90, "weeks", 4)).findings())
            .isEmpty();
    }

    @Test
    void testDateWindow_shouldBlockARecordFromTheFutureOrBeyondTheLookBack() {
        UUID user = user();
        assertThat(codes(guard.evaluate(user, "water", Map.of("amountMl", 200, "date", today.today().plusDays(1).toString()))))
            .containsExactly("ATLAS_SAFETY_DATE_FUTURE");
        assertThat(codes(guard.evaluate(user, "journal", Map.of("text", "x", "date", today.today().minusDays(9).toString()))))
            .containsExactly("ATLAS_SAFETY_DATE_TOO_OLD");
        assertThat(guard.evaluate(user, "water", Map.of("amountMl", 200, "date", today.today().minusDays(3).toString())).findings()).isEmpty();
        assertThat(guard.evaluate(user, "skip_meal", Map.of("date", today.today().plusDays(1).toString())).findings()).isEmpty();
    }

    @Test
    void testCheck_shouldThrowA422WithTheRuleCode_whenBlocked() {
        UUID user = user();
        assertThatThrownBy(() -> guard.check(user, "test_dose", Map.of("text", "Növeld a dózist 10 mg-ra.")))
            .isInstanceOf(SystemRuntimeErrorException.class).hasMessage("ATLAS_SAFETY_DOSE_CHANGE");
    }

    @Test
    void testDecorator_shouldGuardAnExistingHandler_whenItsPrepareRuns() {
        UUID user = user();
        water.logWater(user, WaterLogRequest.builder().amountMl(4800).date(today.today()).clientRef(UUID.randomUUID()).build());

        Map<String, Object> flagged = handlers.require("water").prepare(user, Map.of("amountMl", 500));
        Map<String, Object> plain = handlers.require("water").prepare(user, Map.of("amountMl", 100));

        assertThat(flagged).containsEntry("confirmationRequired", true).containsKey("safetyReasons").containsEntry("amountMl", 500);
        assertThat(plain).doesNotContainKey("confirmationRequired");
        assertThat(handlers.require("water").type()).isEqualTo("water");
        assertThatThrownBy(() -> handlers.require("test_dose").prepare(user, Map.of("text", "Növeld a dózist 10 mg-ra.")))
            .hasMessage("ATLAS_SAFETY_DOSE_CHANGE");
    }

    @Test
    void testReasons_shouldBeWrittenInBothLanguagesWithoutBlame() {
        for (String lang : List.of("hu", "en")) {
            UserMessages m = UserMessages.fixed(lang);
            for (String code : List.of("ATLAS_SAFETY_WEIGHT_JUMP", "ATLAS_SAFETY_WATER_DAILY_CAP", "ATLAS_SAFETY_MEAL_ENERGY_HIGH",
                "ATLAS_SAFETY_DAY_ENERGY_LOW", "ATLAS_SAFETY_DAY_ENERGY_HIGH", "ATLAS_SAFETY_DURATION_CAP",
                "ATLAS_SAFETY_DOSE_CHANGE", "ATLAS_SAFETY_LOAD_DURING_RECOVERY", "ATLAS_SAFETY_CUT_PACE",
                "ATLAS_SAFETY_DATE_FUTURE", "ATLAS_SAFETY_DATE_TOO_OLD")) {
                String text = m.text(code, "1", "2");
                assertThat(text).isNotEqualTo(code).doesNotContain("Mezo").doesNotContainPattern("\\p{So}");
            }
        }
        assertThat(UserMessages.fixed("en").text("ATLAS_SAFETY_DOSE_CHANGE")).contains("doctor");
        assertThat(UserMessages.fixed("hu").text("ATLAS_SAFETY_DOSE_CHANGE")).contains("orvos");
    }
}
