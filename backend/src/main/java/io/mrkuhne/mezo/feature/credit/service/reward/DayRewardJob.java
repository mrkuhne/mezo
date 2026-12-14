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
import java.util.List;
import java.util.UUID;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * mezo-r36n9.480 — the night judge (04:20 Budapest): pays yesterday and the day before (a late check-in can still
 * complete it), and on Monday and again on Tuesday last week's bonus (Sunday's late entries land by then). Every item
 * has its own idempotent ledger key ({@code earn:<item>:<day>}, {@code earn:perfect-week:<monday>}), so a re-run pays
 * nothing twice; nothing is taken back. Days before {@code mezo.credit.reward-from} are not paid (they earned under the
 * old per-log rule).
 */
@Slf4j
@Component
public class DayRewardJob {

    private final UserFanOut fanOut;
    private final DayRewardReader reader;
    private final CreditLedgerService ledger;
    private final LocalDate rewardFrom;

    public DayRewardJob(UserFanOut fanOut, DayRewardReader reader, CreditLedgerService ledger,
                        @Value("${mezo.credit.reward-from:2000-01-01}") LocalDate rewardFrom) {
        this.fanOut = fanOut;
        this.reader = reader;
        this.ledger = ledger;
        this.rewardFrom = rewardFrom;
    }

    @Scheduled(cron = "${mezo.credit.reward-cron:0 20 4 * * *}", zone = "Europe/Budapest")
    public void run() {
        LocalDate today = CreditDays.today();
        fanOut.forEachActiveUser("credit-day-reward", user -> reward(user.getId(), today));
    }

    public void reward(UUID userId, LocalDate today) {
        for (DayRewardRules.DayFacts f : reader.facts(userId, today.minusDays(2), today.minusDays(1), today)) {
            if (!f.date().isBefore(rewardFrom)) {
                pay(userId, DayRewardRules.judge(f));
            }
        }
        DayOfWeek dow = today.getDayOfWeek();
        if (dow == DayOfWeek.MONDAY || dow == DayOfWeek.TUESDAY) {
            LocalDate monday = today.with(DayOfWeek.MONDAY).minusWeeks(1);
            String key = "earn:perfect-week:" + monday;
            if (!ledger.posted(userId, key)) {
                List<DayVerdict> days = reader.facts(userId, monday, monday.plusDays(6), today).stream()
                        .map(DayRewardRules::judge).toList();
                WeekVerdict w = DayRewardRules.week(days);
                if (w.bonusTenths() > 0) {
                    ledger.post(userId, CreditKind.EARN, w.bonusTenths(), null, key);
                }
            }
        }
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
