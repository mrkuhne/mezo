package io.mrkuhne.mezo.feature.credit.reward;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInRepository;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardReader;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.DayFacts;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.Part;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.feature.habit.entity.HabitChainEntity;
import io.mrkuhne.mezo.feature.habit.entity.HabitDayEntity;
import io.mrkuhne.mezo.feature.habit.entity.HabitDefEntity;
import io.mrkuhne.mezo.feature.habit.repository.HabitChainRepository;
import io.mrkuhne.mezo.feature.habit.repository.HabitDayRepository;
import io.mrkuhne.mezo.feature.habit.repository.HabitDefRepository;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/** mezo-r36n9.480: the facts of a day read from check-ins, Szokások and the season judgement. */
class DayRewardReaderIT extends AbstractIntegrationTest {

    @Autowired private DayRewardReader reader;
    @Autowired private CheckInRepository checkIns;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private PlatformTransactionManager txManager;
    @Autowired private HabitChainRepository chains;
    @Autowired private HabitDefRepository defs;
    @Autowired private HabitDayRepository days;

    private void slot(UUID u, LocalDate d, String slot) {
        new TransactionTemplate(txManager).executeWithoutResult(s -> checkIns.insertSlotIfAbsent(u, d, slot, "done"));
    }

    @Test
    void theFourSlotsCountAndNothingPlannedIsNotPartOfTheDay() {
        UUID u = databasePopulator.populateUser("reward-facts@test.local");
        LocalDate today = LocalDate.now();
        LocalDate d = today.minusDays(1);
        for (String slot : new String[] {"06:30", "10:00", "14:00"}) {
            slot(u, d, slot);
        }
        assertThat(reader.facts(u, d, today).checkinsDone()).isEqualTo(3);
        slot(u, d, "20:00");
        DayFacts f = reader.facts(u, d, today);
        assertThat(f.checkinsDone()).isEqualTo(4);
        assertThat(f.morning()).isEqualTo(Part.NONE);
        assertThat(f.evening()).isEqualTo(Part.NONE);
        assertThat(f.sessions()).isEmpty();
        assertThat(f.foodLogged()).isFalse();
    }

    /** Review C1: a missed chain day is open, not „not part of the day” — on a Sunday and on today too. */
    @Test
    void aMissedChainIsOpenAndAPausedChainIsNotPartOfTheDay() {
        UUID u = databasePopulator.populateUser("reward-chains@test.local");
        LocalDate monday = LocalDate.of(2026, 12, 7);
        LocalDate sunday = monday.minusDays(1);
        LocalDate saturday = monday.minusDays(2);
        HabitChainEntity morning = chain(u, "MORNING", true);
        HabitChainEntity evening = chain(u, "EVENING", false);
        def(u, morning, "m_water");
        def(u, evening, "e_screen");
        row(u, "m_water", saturday, true);
        row(u, "m_water", sunday, false);
        row(u, "m_water", monday, false);
        row(u, "e_screen", saturday, true);

        assertThat(reader.facts(u, saturday, monday).morning()).isEqualTo(Part.DONE);
        assertThat(reader.facts(u, sunday, monday).morning()).isEqualTo(Part.OPEN);
        assertThat(reader.facts(u, monday, monday).morning()).isEqualTo(Part.OPEN);
        assertThat(reader.facts(u, sunday, monday).evening()).isEqualTo(Part.NONE);
    }

    private HabitChainEntity chain(UUID u, String daypart, boolean active) {
        HabitChainEntity c = new HabitChainEntity();
        c.setCreatedBy(u);
        c.setChainKey(daypart);
        c.setTitle(daypart);
        c.setDaypart(daypart);
        c.setPosition(daypart.equals("MORNING") ? 1 : 2);
        c.setActive(active);
        return chains.saveAndFlush(c);
    }

    private void def(UUID u, HabitChainEntity c, String key) {
        HabitDefEntity d = new HabitDefEntity();
        d.setCreatedBy(u);
        d.setHabitKey(key);
        d.setChainId(c.getId());
        d.setPosition(1);
        d.setTitle(key);
        d.setMode(HabitDefEntity.MODE_MANUAL);
        d.setMetric(HabitDefEntity.METRIC_MANUAL);
        d.setSkillKey("discipline");
        d.setXp(10);
        defs.saveAndFlush(d);
    }

    private void row(UUID u, String key, LocalDate d, boolean done) {
        HabitDayEntity e = new HabitDayEntity();
        e.setCreatedBy(u);
        e.setHabitKey(key);
        e.setHabitDate(d);
        e.setStatus(done ? HabitDayEntity.STATUS_DONE : HabitDayEntity.STATUS_MISSED);
        days.saveAndFlush(e);
    }
}
