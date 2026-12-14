package io.mrkuhne.mezo.feature.habit;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.habit.entity.HabitDayEntity;
import io.mrkuhne.mezo.feature.habit.entity.HabitDefEntity;
import io.mrkuhne.mezo.feature.habit.repository.HabitDayRepository;
import io.mrkuhne.mezo.feature.habit.service.HabitCatalogService;
import io.mrkuhne.mezo.feature.habit.service.HabitEvaluator;
import io.mrkuhne.mezo.feature.habit.service.HabitService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

/** An unopened day becomes a real miss (spec 2026-12-11-boop-szokasok §4.10). */
class HabitJobMaterializeIT extends AbstractIntegrationTest {

    @Autowired private UserPopulator userPopulator;
    @Autowired private HabitService habitService;
    @Autowired private HabitCatalogService catalogService;
    @Autowired private HabitDayRepository days;

    @Test
    void unopenedYesterdayBecomesMissed() {
        LocalDate today = LocalDate.now();
        UUID u = userPopulator.createUser("habit-unopened@test.hu").getId();
        List<HabitDefEntity> defs = catalogService.ensureCatalog(u);
        HabitDayEntity used = new HabitDayEntity();
        used.setCreatedBy(u);
        used.setHabitKey(defs.getFirst().getHabitKey());
        used.setHabitDate(today.minusDays(2));
        used.setStatus(HabitDayEntity.STATUS_DONE);
        days.saveAndFlush(used);

        habitService.materializeDay(u, today.minusDays(1));
        habitService.closePast(u, today);

        List<HabitDayEntity> yesterday = days.findByCreatedByAndHabitDate(u, today.minusDays(1));
        assertThat(yesterday).hasSize(defs.size());
        // mezo-r36n9.459: a bed-next-day habit stays open until noon of the next day on purpose
        // (HabitService.closeStaleRows), so before noon its row is legitimately still pending
        assertThat(yesterday).filteredOn(r -> defs.stream().noneMatch(d -> d.getHabitKey().equals(r.getHabitKey())
                && HabitEvaluator.METRIC_BED_NEXT_DAY.equals(d.getMetric())))
            .noneMatch(r -> HabitDayEntity.STATUS_PENDING.equals(r.getStatus()));
        assertThat(yesterday).filteredOn(r -> defs.stream().anyMatch(d -> d.getHabitKey().equals(r.getHabitKey())
                && HabitDefEntity.MODE_MANUAL.equals(d.getMode())))
            .allMatch(r -> HabitDayEntity.STATUS_MISSED.equals(r.getStatus()));
    }

    @Test
    void neverUsedUserGetsNoRows() {
        LocalDate today = LocalDate.now();
        UUID u = userPopulator.createUser("habit-never@test.hu").getId();
        catalogService.ensureCatalog(u);

        habitService.materializeDay(u, today.minusDays(1));

        assertThat(days.findByCreatedByAndHabitDate(u, today.minusDays(1))).isEmpty();
    }
}
