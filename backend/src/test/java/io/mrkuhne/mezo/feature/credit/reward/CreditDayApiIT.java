package io.mrkuhne.mezo.feature.credit.reward;

import static io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.Part.DONE;
import static io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.Part.OPEN;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;

import io.mrkuhne.mezo.api.dto.CreditDay;
import io.mrkuhne.mezo.api.dto.CreditDayItem;
import io.mrkuhne.mezo.feature.credit.entity.CreditKind;
import io.mrkuhne.mezo.feature.credit.service.CreditLedgerService;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardReader;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.DayFacts;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.Session;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.techcore.credit.CreditDays;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.bean.override.mockito.MockitoBean;

/** mezo-r36n9.480: Keretem's day — today's items, yesterday's earning, the week toward its bonus. */
class CreditDayApiIT extends ApiIntegrationTest {

    @Autowired private CreditLedgerService ledger;
    @MockitoBean private DayRewardReader reader;

    @Test
    void todayYesterdayAndTheWeek() {
        RegisteredUser u = registerUser("Kredit Nap");
        LocalDate today = CreditDays.today();
        LocalDate yesterday = today.minusDays(1);
        when(reader.facts(eq(u.id()), any(LocalDate.class), any(LocalDate.class), any(LocalDate.class)))
                .thenAnswer(i -> {
                    java.util.List<DayFacts> out = new java.util.ArrayList<>();
                    for (LocalDate d = i.getArgument(1); !d.isAfter(i.getArgument(2)); d = d.plusDays(1)) {
                        boolean isToday = d.equals(today);
                        out.add(new DayFacts(d, false, DONE, isToday ? OPEN : DONE, isToday ? 2 : 4, !isToday, 2000,
                                2000, 150, 140, List.of(new Session("gym", false, true))));
                    }
                    return out;
                });
        ledger.post(u.id(), CreditKind.EARN, 2, null, "earn:checkins:" + yesterday);
        ledger.post(u.id(), CreditKind.EARN, 1, null, "earn:chain-morning:" + yesterday);
        ledger.post(u.id(), CreditKind.EARN, 1, null, "earn:sleep:" + yesterday); // an old per-log key: not counted

        CreditDay day = getForBody("/api/credit/day", u.headers(), HttpStatus.OK, CreditDay.class);

        assertThat(day.getDate()).isEqualTo(today);
        assertThat(day.getMaxTenths()).isEqualTo(10);
        assertThat(day.getYesterdayTenths()).isEqualTo(3);
        assertThat(day.getItems()).extracting(CreditDayItem::getKey)
                .containsExactly("chain-morning", "chain-evening", "checkins", "food", "training", "perfect-day");
        assertThat(day.getItems().get(2).getDetail()).isEqualTo("2 / 4 megvan");
        assertThat(day.getItems().get(3).getStatus()).isEqualTo(CreditDayItem.StatusEnum.OPEN);
        assertThat(day.getItems().get(3).getDetail()).contains("éjjel dől el");
        assertThat(day.getTodayTenths()).isEqualTo(3); // morning chain + training
        assertThat(day.getWeek()).hasSize(7);
        int pastDays = today.getDayOfWeek().getValue() - 1;
        assertThat(day.getWeekPerfectDays()).isEqualTo(pastDays);
        assertThat(day.getWeek().get(pastDays).getState().getValue()).isEqualTo("today");
        assertThat(day.getWeekNeededDays()).isEqualTo(6);
        assertThat(day.getWeekBonusTenths()).isEqualTo(10);
        assertThat(today.with(DayOfWeek.MONDAY)).isEqualTo(day.getWeek().get(0).getDate());
    }
}
