package io.mrkuhne.mezo.feature.biometrics.checkin;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.CheckInItemId;
import io.mrkuhne.mezo.api.dto.CheckInItemKind;
import io.mrkuhne.mezo.api.dto.CheckInPlanItem;
import io.mrkuhne.mezo.api.dto.CheckInPlanOption;
import io.mrkuhne.mezo.api.dto.CheckInPlanResponse;
import io.mrkuhne.mezo.feature.biometrics.checkin.service.CheckInPlanService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.transaction.annotation.Transactional;

/** The question plan against the real {@code mezo.checkin.plan} config (mezo-ck2, spec §2.2–2.3). */
@Transactional
class CheckInPlanServiceIT extends AbstractIntegrationTest {

    private static final LocalDate DAY = LocalDate.parse("2026-06-15");
    private static final List<CheckInItemId> ALWAYS = List.of(CheckInItemId.ENERGY, CheckInItemId.MOOD,
        CheckInItemId.STRESS, CheckInItemId.BODY, CheckInItemId.MENTAL, CheckInItemId.MOTIVATION,
        CheckInItemId.HUNGER, CheckInItemId.CRAVING);

    @Autowired private CheckInPlanService planService;
    @Autowired private CheckInPopulator checkInPopulator;
    @Autowired private DatabasePopulator databasePopulator;

    @Test
    void testPlan_shouldMatchSpecSlotPlans_whenEachSlotRequested() {
        UUID user = databasePopulator.populateUser("plan@test.local");

        // mezo-r36n9.340 spec §5.1: the eight always-items, then each moment's extras.
        assertThat(ids(planService.plan(user, DAY, "06:30"))).containsExactlyElementsOf(withAlways(
            CheckInItemId.RESTED, CheckInItemId.SORENESS, CheckInItemId.PAIN)).hasSize(11);
        assertThat(ids(planService.plan(user, DAY, "10:00"))).containsExactlyElementsOf(withAlways(
            CheckInItemId.DIGESTION)).hasSize(9);
        assertThat(ids(planService.plan(user, DAY, "14:00"))).containsExactlyElementsOf(withAlways(
            CheckInItemId.DIGESTION, CheckInItemId.PAIN)).hasSize(10);
        assertThat(ids(planService.plan(user, DAY, "20:00"))).containsExactlyElementsOf(withAlways(
            CheckInItemId.DIGESTION, CheckInItemId.CONNECTION, CheckInItemId.DAY)).hasSize(11);
    }

    @Test
    void testPlan_shouldOfferNoAdaptiveItem_whenAnySlot() {
        UUID user = databasePopulator.populateUser("plan@test.local");
        for (String slot : List.of("06:30", "10:00", "14:00", "20:00")) {
            assertThat(planService.plan(user, DAY, slot).getAdaptive()).as(slot).isNull();
        }
    }

    @Test
    void testPlan_shouldOfferNoAdaptiveItem_whenSlotSavedWithOne() {
        UUID user = databasePopulator.populateUser("plan@test.local");
        checkInPopulator.createCheckIn(user, DAY, "06:30", e -> {
            e.setAdaptiveItem("connection");
            e.setAdaptiveReason("NEED");
        });
        assertThat(planService.plan(user, DAY, "06:30").getAdaptive()).isNull();
    }

    @Test
    void testPlan_shouldCarryFatigueCopy_whenBodyRendered() {
        UUID user = databasePopulator.populateUser("plan@test.local");
        CheckInPlanItem body = planService.plan(user, DAY, "10:00").getItems().stream()
            .filter(i -> i.getId() == CheckInItemId.BODY).findFirst().orElseThrow();
        assertThat(body.getLabel()).isEqualTo("Fizikai fáradtság");
        assertThat(body.getQuestion()).isEqualTo("Mennyire fáradt a tested?");
        assertThat(body.getLow()).isEqualTo("Nagyon fáradt");
        assertThat(body.getHigh()).isEqualTo("Egyáltalán nem");
    }

    @Test
    void testPlan_shouldCarryPrototypeCopy_whenItemsRendered() {
        UUID user = databasePopulator.populateUser("plan@test.local");
        List<CheckInPlanItem> items = planService.plan(user, DAY, "06:30").getItems();

        CheckInPlanItem energy = items.getFirst();
        assertThat(energy.getLabel()).isEqualTo("Energia");
        assertThat(energy.getQuestion()).isEqualTo("Mennyi energia van benned most?");
        assertThat(energy.getLow()).isEqualTo("Üres");
        assertThat(energy.getHigh()).isEqualTo("Tele");
        assertThat(energy.getKind()).isEqualTo(CheckInItemKind.SCALE);

        CheckInPlanItem pain = items.stream().filter(i -> i.getId() == CheckInItemId.PAIN).findFirst().orElseThrow();
        assertThat(pain.getKind()).isEqualTo(CheckInItemKind.PAIN);
        assertThat(pain.getQuestion()).isEqualTo("Fáj valami?");
        assertThat(pain.getOptions()).extracting(CheckInPlanOption::getLabel)
            .contains("Fej", "Csukló, kéz", "Felső hát", "Boka, lábfej", "Egyéb").hasSize(12);

        CheckInPlanItem craving = planService.plan(user, DAY, "14:00").getItems().stream()
            .filter(i -> i.getId() == CheckInItemId.CRAVING).findFirst().orElseThrow();
        assertThat(craving.getKind()).isEqualTo(CheckInItemKind.CRAVING);
        assertThat(craving.getOptions()).extracting(CheckInPlanOption::getId)
            .containsExactly("EDES", "SOS", "ZSIROS", "BARMIT");
    }

    @Test
    void testPlan_shouldThrow_whenSlotUnknown() {
        UUID user = databasePopulator.populateUser("plan@test.local");
        assertThatThrownBy(() -> planService.plan(user, DAY, "09:00"))
            .isInstanceOf(SystemRuntimeErrorException.class);
    }

    private static List<CheckInItemId> ids(CheckInPlanResponse plan) {
        return plan.getItems().stream().map(CheckInPlanItem::getId).toList();
    }

    private static List<CheckInItemId> withAlways(CheckInItemId... rest) {
        return java.util.stream.Stream.concat(ALWAYS.stream(), java.util.Arrays.stream(rest)).toList();
    }
}
