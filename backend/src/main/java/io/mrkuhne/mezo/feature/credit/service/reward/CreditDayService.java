package io.mrkuhne.mezo.feature.credit.service.reward;

import io.mrkuhne.mezo.api.dto.CreditDay;
import io.mrkuhne.mezo.api.dto.CreditDayItem;
import io.mrkuhne.mezo.api.dto.CreditWeekDay;
import io.mrkuhne.mezo.feature.credit.entity.CreditKind;
import io.mrkuhne.mezo.feature.credit.entity.CreditLedgerEntity;
import io.mrkuhne.mezo.feature.credit.repository.CreditLedgerRepository;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.DayVerdict;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.Item;
import io.mrkuhne.mezo.feature.credit.service.reward.DayRewardRules.Part;
import io.mrkuhne.mezo.techcore.credit.CreditDays;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * mezo-r36n9.480 — Keretem's day: today's items as they stand (a live preview; the night judge pays), what was paid
 * for yesterday, and this week's perfect days toward the weekly bonus.
 */
@Service
@RequiredArgsConstructor
public class CreditDayService {

    private final DayRewardReader reader;
    private final CreditLedgerRepository rows;

    @Transactional(readOnly = true)
    public CreditDay day(UUID userId, LocalDate today) {
        LocalDate monday = today.with(DayOfWeek.MONDAY);
        List<DayVerdict> soFar = reader.facts(userId, monday, today, today).stream().map(DayRewardRules::judge).toList();
        DayVerdict v = soFar.get(soFar.size() - 1);
        List<CreditDayItem> items = new ArrayList<>();
        for (Item i : v.items()) {
            String detail = "food".equals(i.key()) && i.status() == Part.OPEN
                    ? "kalória ±10 %, fehérje a célig · éjjel dől el" : i.detail();
            items.add(item(i.key(), i.tenths(), v.neutral() ? Part.NONE : i.status(), detail));
        }
        items.add(item("perfect-day", DayRewardRules.PERFECT_DAY, v.perfect(),
                "ha minden megvan, ami mára tervezve volt"));

        List<CreditWeekDay> week = new ArrayList<>();
        int perfect = 0;
        int counted = 0;
        int neutral = 0;
        for (int i = 0; i < 7; i++) {
            LocalDate d = monday.plusDays(i);
            CreditWeekDay.StateEnum state;
            if (d.isAfter(today)) {
                state = CreditWeekDay.StateEnum.AHEAD;
            } else if (d.equals(today)) {
                state = CreditWeekDay.StateEnum.TODAY;
            } else {
                DayVerdict past = soFar.get(i);
                if (!past.counts()) {
                    state = CreditWeekDay.StateEnum.NEUTRAL;
                    neutral++;
                } else if (past.perfect() == Part.DONE) {
                    state = CreditWeekDay.StateEnum.PERFECT;
                    perfect++;
                    counted++;
                } else {
                    state = CreditWeekDay.StateEnum.SHORT;
                    counted++;
                }
            }
            week.add(new CreditWeekDay().date(d).state(state));
        }
        // today counts as a real day unless it is a kímélő day
        int stillAhead = 7 - today.getDayOfWeek().getValue() + (v.neutral() ? 0 : 1);
        int needed = Math.max(3, (int) Math.ceil((counted + stillAhead) * 0.8));

        return new CreditDay()
                .date(today)
                .todayTenths(v.earnedTenths())
                .maxTenths(DayRewardRules.CHAIN * 2 + DayRewardRules.CHECKINS + DayRewardRules.FOOD
                        + DayRewardRules.TRAINING + DayRewardRules.PERFECT_DAY)
                .yesterdayTenths(paidFor(userId, today.minusDays(1)))
                .neutral(v.neutral())
                .items(items)
                .week(week)
                .weekPerfectDays(perfect)
                .weekNeededDays(needed)
                .weekBonusTenths(DayRewardRules.PERFECT_WEEK)
                .weekNeutralDays(neutral);
    }

    /** What the night judge paid for {@code day} (its item keys end with the day; the week bonus is not a day's). */
    private int paidFor(UUID userId, LocalDate day) {
        String suffix = ":" + day;
        return rows.since(userId, CreditKind.EARN, day.atStartOfDay(CreditDays.ZONE).toInstant(), "earn:").stream()
                .filter(r -> r.getSourceKey().endsWith(suffix) && DAY_KEYS.stream()
                        .anyMatch(k -> r.getSourceKey().equals("earn:" + k + suffix)))
                .mapToInt(CreditLedgerEntity::getAmountTenths).sum();
    }

    /** The night judge's per-day keys (the old per-log `earn:*` keys and the week bonus are not a day's earning). */
    private static final List<String> DAY_KEYS =
            List.of("chain-morning", "chain-evening", "checkins", "food", "training", "perfect-day");

    private static CreditDayItem item(String key, int tenths, Part status, String detail) {
        return new CreditDayItem().key(key).tenths(tenths)
                .status(CreditDayItem.StatusEnum.fromValue(status.name().toLowerCase(java.util.Locale.ROOT)))
                .detail(detail);
    }
}
