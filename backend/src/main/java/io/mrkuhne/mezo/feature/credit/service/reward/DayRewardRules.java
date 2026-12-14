package io.mrkuhne.mezo.feature.credit.service.reward;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

/**
 * mezo-r36n9.480 (owner 2026-12-14): credit is earned for doing what the day planned, never for the act of logging.
 * Pure rules over one day's facts; {@link DayRewardReader} gathers the facts, {@link DayRewardJob} pays.
 */
public final class DayRewardRules {

    public static final int CHAIN = 1;
    public static final int CHECKINS = 2;
    public static final int FOOD = 2;
    public static final int TRAINING = 2;
    public static final int PERFECT_DAY = 2;
    public static final int PERFECT_WEEK = 10;
    public static final int CHECKIN_SLOTS = 4;

    private DayRewardRules() {
    }

    /** DONE, OPEN (planned, not done yet), NONE (not part of the day). */
    public enum Part { DONE, OPEN, NONE }

    /** One planned session of the day: {@code done} null when excused or not known yet. */
    public record Session(String kind, boolean excused, Boolean done) {
    }

    /** What happened on one day. {@code excused} = a kímélő day. */
    public record DayFacts(LocalDate date, boolean excused, Part morning, Part evening, int checkinsDone,
                           boolean foodLogged, Integer kcal, Integer targetKcal, Integer proteinG,
                           Integer targetProteinG, List<Session> sessions) {

        public DayFacts withCheckins(int n) {
            return new DayFacts(date, excused, morning, evening, n, foodLogged, kcal, targetKcal, proteinG,
                    targetProteinG, sessions);
        }

        public DayFacts withFood(boolean logged, Integer k, Integer tk, Integer p, Integer tp) {
            return new DayFacts(date, excused, morning, evening, checkinsDone, logged, k, tk, p, tp, sessions);
        }

        public DayFacts withChains(Part m, Part e) {
            return new DayFacts(date, excused, m, e, checkinsDone, foodLogged, kcal, targetKcal, proteinG,
                    targetProteinG, sessions);
        }

        public DayFacts withSessions(List<Session> s) {
            return new DayFacts(date, excused, morning, evening, checkinsDone, foodLogged, kcal, targetKcal, proteinG,
                    targetProteinG, s);
        }

        public DayFacts withExcused(boolean x) {
            return new DayFacts(date, x, morning, evening, checkinsDone, foodLogged, kcal, targetKcal, proteinG,
                    targetProteinG, sessions);
        }
    }

    /** One line of the day: its key (ledger key part), its price, its state, a short Hungarian detail. */
    public record Item(String key, int tenths, Part status, String detail) {
    }

    public record DayVerdict(LocalDate date, boolean neutral, List<Item> items, Part perfect) {

        public Item item(String key) {
            return items.stream().filter(i -> i.key().equals(key)).findFirst().orElseThrow();
        }

        /** What this day pays: its done items plus the perfect-day bonus. A neutral day pays nothing. */
        public int earnedTenths() {
            if (neutral) {
                return 0;
            }
            return items.stream().filter(i -> i.status() == Part.DONE).mapToInt(Item::tenths).sum()
                    + (perfect == Part.DONE ? PERFECT_DAY : 0);
        }

        /** A day that counts toward the week: not neutral and with something planned. */
        public boolean counts() {
            return !neutral && perfect != Part.NONE;
        }
    }

    public record WeekVerdict(int perfectDays, int countedDays, int neededDays, int bonusTenths) {
    }

    public static DayVerdict judge(DayFacts f) {
        List<Item> items = new ArrayList<>();
        items.add(new Item("chain-morning", CHAIN, f.morning(), chainDetail(f.morning())));
        items.add(new Item("chain-evening", CHAIN, f.evening(), chainDetail(f.evening())));
        int n = Math.min(f.checkinsDone(), CHECKIN_SLOTS);
        items.add(new Item("checkins", CHECKINS, n >= CHECKIN_SLOTS ? Part.DONE : Part.OPEN, n + " / 4 megvan"));
        items.add(food(f));
        items.add(training(f.sessions()));
        if (f.excused()) {
            return new DayVerdict(f.date(), true, items, Part.NONE);
        }
        List<Item> planned = items.stream().filter(i -> i.status() != Part.NONE).toList();
        Part perfect = planned.isEmpty() ? Part.NONE
                : planned.stream().allMatch(i -> i.status() == Part.DONE) ? Part.DONE : Part.OPEN;
        return new DayVerdict(f.date(), false, items, perfect);
    }

    /** Perfect days ≥ ⌈0.8 × counted days⌉, with at least 3 counted days (a kímélő day leaves the count). */
    public static WeekVerdict week(List<DayVerdict> days) {
        int counted = (int) days.stream().filter(DayVerdict::counts).count();
        int perfect = (int) days.stream().filter(d -> d.counts() && d.perfect() == Part.DONE).count();
        int needed = (int) Math.ceil(counted * 0.8);
        boolean paid = counted >= 3 && perfect >= needed;
        return new WeekVerdict(perfect, counted, needed, paid ? PERFECT_WEEK : 0);
    }

    private static String chainDetail(Part p) {
        return switch (p) {
            case DONE -> "kész";
            case OPEN -> "még nincs kész";
            case NONE -> "ma nincs";
        };
    }

    private static Item food(DayFacts f) {
        if (f.targetKcal() == null || f.targetKcal() <= 0) {
            return new Item("food", FOOD, Part.NONE, "nincs napi cél");
        }
        if (!f.foodLogged() || f.kcal() == null) {
            return new Item("food", FOOD, Part.OPEN, "kalória ±10 %, fehérje a célig");
        }
        boolean kcalOk = Math.abs(f.kcal() - f.targetKcal()) <= f.targetKcal() * 0.10;
        boolean proteinOk = f.targetProteinG() == null || (f.proteinG() != null && f.proteinG() >= f.targetProteinG());
        String detail = f.kcal() + " / " + f.targetKcal() + " kcal"
                + (f.targetProteinG() == null ? "" : " · fehérje " + (f.proteinG() == null ? 0 : f.proteinG())
                + " / " + f.targetProteinG() + " g");
        return new Item("food", FOOD, kcalOk && proteinOk ? Part.DONE : Part.OPEN, detail);
    }

    private static Item training(List<Session> sessions) {
        List<Session> planned = sessions == null ? List.of() : sessions.stream().filter(s -> !s.excused()).toList();
        if (planned.isEmpty()) {
            boolean skipped = sessions != null && !sessions.isEmpty();
            return new Item("training", TRAINING, Part.NONE, skipped ? "indokkal kihagyva" : "ma nincs tervezve");
        }
        long done = planned.stream().filter(s -> Boolean.TRUE.equals(s.done())).count();
        Part p = done == planned.size() ? Part.DONE : Part.OPEN;
        return new Item("training", TRAINING, p, done + " / " + planned.size() + " kész");
    }
}
