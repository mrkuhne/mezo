package io.mrkuhne.mezo.feature.credit.service.reward;

import io.mrkuhne.mezo.feature.auth.service.UserFanOut;
import io.mrkuhne.mezo.feature.credit.entity.CreditKind;
import io.mrkuhne.mezo.feature.credit.service.CreditLedgerService;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.DayVerdict;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.Item;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.Part;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.WeekVerdict;
import io.mrkuhne.mezo.techcore.credit.CreditDays;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * mezo-r36n9.480 — the night judge (04:20 Budapest): pays yesterday and the day before (a late check-in can still
 * complete it), and on Mondays last week's bonus. Every item has its own idempotent ledger key
 * ({@code earn:<item>:<day>}, {@code earn:perfect-week:<monday>}), so a re-run pays nothing twice; nothing is taken back.
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class DayRewardJob {

    private final UserFanOut fanOut;
    private final DayRewardReader reader;
    private final CreditLedgerService ledger;

    @Scheduled(cron = "${mezo.credit.reward-cron:0 20 4 * * *}", zone = "Europe/Budapest")
    public void run() {
        LocalDate today = CreditDays.today();
        fanOut.forEachActiveUser("credit-day-reward", user -> reward(user.getId(), today));
    }

    public void reward(UUID userId, LocalDate today) {
        for (int back = 2; back >= 1; back--) {
            pay(userId, verdict(userId, today.minusDays(back), today));
        }
        if (today.getDayOfWeek() == DayOfWeek.MONDAY) {
            LocalDate monday = today.minusWeeks(1);
            String key = "earn:perfect-week:" + monday;
            if (!ledger.posted(userId, key)) {
                List<DayVerdict> days = new ArrayList<>();
                for (int i = 0; i < 7; i++) {
                    days.add(verdict(userId, monday.plusDays(i), today));
                }
                WeekVerdict w = DayRewardRules.week(days);
                if (w.bonusTenths() > 0) {
                    ledger.post(userId, CreditKind.EARN, w.bonusTenths(), null, key);
                }
            }
        }
    }

    public DayVerdict verdict(UUID userId, LocalDate day, LocalDate today) {
        return DayRewardRules.judge(reader.facts(userId, day, today));
    }

    private void pay(UUID userId, DayVerdict v) {
        if (v.neutral()) {
            return;
        }
        for (Item item : v.items()) {
            if (item.status() == Part.DONE) {
                ledger.post(userId, CreditKind.EARN, item.tenths(), null, "earn:" + item.key() + ":" + v.date());
            }
        }
        if (v.perfect() == Part.DONE) {
            ledger.post(userId, CreditKind.EARN, DayRewardRules.PERFECT_DAY, null, "earn:perfect-day:" + v.date());
        }
    }
}
