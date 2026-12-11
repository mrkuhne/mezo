package io.mrkuhne.mezo.feature.habit;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.HabitChainStreak;
import io.mrkuhne.mezo.api.dto.HabitStreakDay;
import io.mrkuhne.mezo.api.dto.HabitStreaksResponse;
import io.mrkuhne.mezo.feature.habit.entity.HabitChainEntity;
import io.mrkuhne.mezo.feature.habit.entity.HabitDayEntity;
import io.mrkuhne.mezo.feature.habit.entity.HabitDefEntity;
import io.mrkuhne.mezo.feature.habit.repository.HabitChainRepository;
import io.mrkuhne.mezo.feature.habit.repository.HabitDayRepository;
import io.mrkuhne.mezo.feature.habit.repository.HabitDefRepository;
import io.mrkuhne.mezo.feature.habit.service.HabitStreakService;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Reason;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;

/** Forgiving per-chain streaks over real rows (spec 2026-12-11-boop-szokasok §4.2, §4.10). */
class HabitStreakApiIT extends ApiIntegrationTest {

    /** A fixed Thursday, so the ISO week has days behind and ahead of it. */
    private static final LocalDate TODAY = LocalDate.of(2026, 12, 10);

    @Autowired private UserPopulator userPopulator;
    @Autowired private HabitChainRepository chains;
    @Autowired private HabitDefRepository defs;
    @Autowired private HabitDayRepository days;
    @Autowired private RecoveryPeriodPopulator recovery;
    @Autowired private HabitStreakService service;

    @Test
    void streaks_forgiveOneMiss_skipKimeloDay_skipPausedChain() {
        UUID u = userPopulator.createUser("habit-streak@test.hu").getId();
        HabitChainEntity morning = chain(u, "MORNING", "MORNING", true);
        HabitChainEntity evening = chain(u, "EVENING", "EVENING", false);
        def(u, morning, "m_water", 1);
        def(u, morning, "m_light", 2);
        def(u, evening, "e_screen", 1);
        // day −9..−7 perfect, −6 one missed, −5..−4 perfect, −3 kímélő (missed but excused), −2..−1 perfect, today open
        for (int back = 9; back >= 1; back--) {
            LocalDate d = TODAY.minusDays(back);
            boolean lightDone = back != 6 && back != 3;
            row(u, "m_water", d, true);
            row(u, "m_light", d, lightDone);
            row(u, "e_screen", d, false);
        }
        row(u, "m_water", TODAY, false);
        row(u, "m_light", TODAY, false);
        recovery.ended(u, Reason.ILLNESS, TODAY.minusDays(3), TODAY.minusDays(2));

        HabitStreaksResponse r = service.streaks(u, TODAY);

        HabitChainStreak m = byKey(r, "MORNING");
        assertThat(m.getStreakDays()).isEqualTo(7);
        assertThat(m.getBestStreakDays()).isEqualTo(7);
        assertThat(m.getForgivenThisWeek()).isTrue();
        assertThat(m.getLastCountedDate()).isEqualTo(TODAY.minusDays(1));
        assertThat(m.getWeek()).hasSize(7);
        assertThat(m.getWeek().get(0).getDate()).isEqualTo(TODAY.minusDays(3)); // Monday
        assertThat(m.getWeek().get(0).getState()).isEqualTo(HabitStreakDay.StateEnum.SKIPPED);
        assertThat(m.getWeek().get(3).getState()).isEqualTo(HabitStreakDay.StateEnum.AHEAD); // today
        assertThat(m.getWeek().get(6).getState()).isEqualTo(HabitStreakDay.StateEnum.AHEAD);

        HabitChainStreak e = byKey(r, "EVENING");
        assertThat(e.getStreakDays()).isZero();
        assertThat(e.getWeek().get(1).getState()).isEqualTo(HabitStreakDay.StateEnum.SKIPPED);
    }

    @Test
    void endpoint_answersForTheOwner() {
        HabitStreaksResponse r = getForBody("/api/habit/streaks", ownerAuthHeaders(), HttpStatus.OK,
            HabitStreaksResponse.class);
        assertThat(r.getChains()).isNotNull();
    }

    private HabitChainEntity chain(UUID u, String key, String daypart, boolean active) {
        HabitChainEntity c = new HabitChainEntity();
        c.setCreatedBy(u);
        c.setChainKey(key);
        c.setTitle(key);
        c.setDaypart(daypart);
        c.setPosition(daypart.equals("MORNING") ? 1 : 2);
        c.setActive(active);
        return chains.saveAndFlush(c);
    }

    private void def(UUID u, HabitChainEntity c, String key, int pos) {
        HabitDefEntity d = new HabitDefEntity();
        d.setCreatedBy(u);
        d.setHabitKey(key);
        d.setChainId(c.getId());
        d.setPosition(pos);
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

    private static HabitChainStreak byKey(HabitStreaksResponse r, String key) {
        return r.getChains().stream().filter(c -> c.getChainKey().equals(key)).findFirst().orElseThrow();
    }
}
