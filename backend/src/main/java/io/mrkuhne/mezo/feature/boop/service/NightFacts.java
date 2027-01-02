package io.mrkuhne.mezo.feature.boop.service;

import io.mrkuhne.mezo.feature.train.service.SportKindNames;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.time.format.TextStyle;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.Objects;
import java.util.function.Function;
import java.util.stream.Collectors;

/**
 * Everything the written evaluation of a night may say (mezo-r36n9.595), computed here: the model gets {@link #text()}
 * and may bring no number of its own, {@link #ruleReview()} is the evaluation without a model. What he usually sleeps
 * comes from all his nights, but the stages and the pulse only from nights of the same device: two devices count them
 * differently, and a comparison across them would tell him about the device and not about his night.
 */
final class NightFacts {

    /** This many earlier nights make a usual value. */
    static final int USUAL_NIGHTS = 3;
    /** An awakening shorter than this is not worth a word. */
    private static final int AWAKE_MIN = 5;
    /** Within this share of the usual, a stage counts as the usual. */
    private static final double USUAL_BAND = 0.15;
    private static final int PULSE_BAND = 2;
    private static final Locale HU = Locale.forLanguageTag("hu");
    private static final DateTimeFormatter HH_MM = DateTimeFormatter.ofPattern("HH:mm");
    private static final String NO_DATA = "nincs adat";

    /** One night as it is stored; {@code device} names what measured it, {@code course} is empty without stages. */
    record Night(LocalDate date, String bedtime, String wakeup, int totalMin, Integer inBedMin, Integer deepMin,
                 Integer remMin, Integer lightMin, Integer awakeMin, Integer sleepingHr, String device,
                 List<BoopDay.Segment> course) {}

    private final Night night;
    private final List<Night> before;
    private final List<Night> sameDevice;
    private final int targetMin;
    private final LocalTime tonight;
    private final BoopDay today;
    private final BoopDay yesterday;
    private final NightEvening evening;
    private final LocalTime now;
    private final Course course;

    private NightFacts(Night night, List<Night> before, int targetMin, LocalTime tonight, BoopDay today,
                       BoopDay yesterday, NightEvening evening, LocalTime now) {
        this.night = night;
        this.before = before;
        this.sameDevice = before.stream().filter(n -> Objects.equals(n.device(), night.device())).toList();
        this.targetMin = targetMin;
        this.tonight = tonight;
        this.today = today;
        this.yesterday = yesterday;
        this.evening = evening;
        this.now = now;
        this.course = Course.of(night);
    }

    /**
     * {@code before}: his earlier nights, any order; {@code yesterday} null when that day could not be read;
     * {@code evening} null when the night has no bedtime; {@code now} the clock when this is written on the night's own
     * day, null on a later one.
     */
    static NightFacts of(Night night, List<Night> before, int targetMin, LocalTime tonight, BoopDay today,
                         BoopDay yesterday, NightEvening evening, LocalTime now) {
        return new NightFacts(night, List.copyOf(before), targetMin, tonight, today, yesterday, evening, now);
    }

    /** The answer must then carry the sentences on the hours before the night. */
    boolean hasEvening() {
        return evening != null;
    }

    // ------------------------------------------------------------------ the facts for the model

    String text() {
        StringBuilder b = new StringBuilder();
        b.append("[Éjszaka] ").append(night.date().getDayOfWeek().getDisplayName(TextStyle.FULL, HU)).append(" reggelre");
        if (night.bedtime() != null) {
            b.append("; lefekvés ").append(night.bedtime());
        }
        if (night.wakeup() != null) {
            b.append("; ébredés ").append(night.wakeup());
        }
        b.append("; alvás ").append(length(night.totalMin()));
        if (night.inBedMin() != null) {
            b.append("; ágyban ").append(length(night.inBedMin()));
        }
        if (targetMin > 0) {
            int off = night.totalMin() - targetMin;
            b.append("; alvásigénye ").append(length(targetMin)).append(off == 0 ? "; pont ennyit aludt"
                : (off < 0 ? "; ennyivel kevesebb: " : "; ennyivel több: ") + length(Math.abs(off)));
        }
        b.append('\n');

        Integer usualTotal = usual(before, Night::totalMin);
        b.append("[Szokásos hossz] ").append(usualTotal == null ? "még nincs elég korábbi éjszaka"
            : "az előző " + before.size() + " éjszakán átlagosan " + length(usualTotal)).append('\n');
        List<Night> week = before.stream().filter(n -> !n.date().isBefore(night.date().minusDays(6)))
            .sorted(Comparator.comparing(Night::date)).toList();
        if (!week.isEmpty()) {
            b.append("[Az elmúlt napok éjszakái] ").append(week.stream()
                .map(n -> n.date().getDayOfWeek().getDisplayName(TextStyle.FULL, HU) + " " + length(n.totalMin())
                    + (n.bedtime() == null ? "" : " (lefekvés " + n.bedtime() + ")"))
                .collect(Collectors.joining(", "))).append('\n');
        }

        b.append("[Szakaszok] ");
        if (!hasStages()) {
            b.append("szakaszok: ").append(NO_DATA);
        } else {
            b.append(String.join("; ", stage("mély alvás", night.deepMin()), stage("álmodós (REM) szakasz", night.remMin()),
                stage("könnyű alvás", night.lightMin())));
            b.append("; ébren ").append(night.awakeMin() == null ? NO_DATA : length(night.awakeMin()));
            b.append(". Felnőttnél általában: mély 13-23 százalék, REM 20-25 százalék. A készülék ezt becsli, nem méri.");
        }
        b.append('\n');
        if (course != null) {
            b.append("[Az éjszaka menete] ").append(course.text()).append('\n');
        }

        b.append("[Pulzus] éjszakai pulzus: ").append(night.sleepingHr() == null ? NO_DATA
            : "átlagosan " + night.sleepingHr() + " ütés percenként").append('\n');
        b.append("[Ugyanezzel a készülékkel] ").append(sameDeviceText()).append('\n');

        String past = yesterdayText();
        if (!past.isEmpty()) {
            b.append("[Tegnap] ").append(past).append('\n');
        }
        if (evening != null) {
            b.append("[Lefekvés előtt] ").append(evening.text()).append('\n');
        }
        String ahead = todayText();
        if (!ahead.isEmpty()) {
            b.append("[Ma] ").append(ahead).append('\n');
        }
        b.append("[Ma este] ").append(tonight == null ? "nincs lefekvési cél" : "a lefekvési célja " + HH_MM.format(tonight));
        return b.toString();
    }

    private String stage(String name, Integer min) {
        if (min == null) {
            return name + " " + NO_DATA;
        }
        int asleep = asleep();
        return name + " " + length(min) + (asleep <= 0 ? "" : ", az alvás " + Math.round(min * 100.0 / asleep) + " százaléka");
    }

    private String sameDeviceText() {
        if (!hasStages() && night.sleepingHr() == null) {
            return NO_DATA;
        }
        Integer deep = usual(sameDevice, Night::deepMin);
        Integer rem = usual(sameDevice, Night::remMin);
        Integer light = usual(sameDevice, Night::lightMin);
        Integer awake = usual(sameDevice, Night::awakeMin);
        Integer hr = usual(sameDevice, Night::sleepingHr);
        List<String> parts = new ArrayList<>();
        if (deep != null) {
            parts.add("szokásos mély " + length(deep));
        }
        if (rem != null) {
            parts.add("szokásos álmodós " + length(rem));
        }
        if (light != null) {
            parts.add("szokásos könnyű " + length(light));
        }
        if (awake != null) {
            parts.add("szokásos ébren töltött idő " + length(awake));
        }
        if (hr != null) {
            parts.add("szokásos éjszakai pulzus " + hr);
            if (night.sleepingHr() != null && night.sleepingHr() - hr != 0) {
                parts.add("ez az éjszaka ennyivel " + (night.sleepingHr() > hr ? "magasabb: " : "alacsonyabb: ")
                    + Math.abs(night.sleepingHr() - hr));
            }
        }
        return parts.isEmpty() ? "a szakaszaihoz és a pulzusához még nincs mihez mérni, mert kevés az előző éjszaka"
            : String.join("; ", parts);
    }

    private String yesterdayText() {
        if (yesterday == null) {
            return "";
        }
        List<String> parts = new ArrayList<>();
        if (yesterday.session() != null && yesterday.session().done()) {
            BoopDay.Session s = yesterday.session();
            parts.add("edzés: " + s.title() + (s.time() == null ? "" : " " + HH_MM.format(s.time()))
                + (s.doneMinutes() == null ? "" : ", " + s.doneMinutes() + " perc"));
        }
        parts.addAll(yesterday.movements().today());
        if (!parts.isEmpty() && evening != null) {
            parts.add("az itteni időpont a kezdés"); // the evening's block tells the end of the same session
        }
        if (evening == null && yesterday.meals() != null) {
            yesterday.meals().stream().filter(m -> m.logged() && m.time() != null)
                .max(Comparator.comparing(BoopDay.Meal::time))
                .ifPresent(m -> parts.add("utolsó étkezés " + HH_MM.format(m.time()) + "-kor"));
        }
        return String.join("; ", parts);
    }

    private String todayText() {
        if (today == null) {
            return "";
        }
        List<String> parts = new ArrayList<>();
        if (now != null) {
            parts.add("most " + HH_MM.format(now) + " van");
        }
        BoopDay.Morning m = today.regen().morning();
        if (m != null && m.rested() != null) {
            parts.add("reggel ennyire érezte kipihentnek magát: " + m.rested() + " a 10-ből");
        }
        if (m != null && m.energy() != null) {
            parts.add("reggeli energiája: " + m.energy() + " a 10-ből");
        }
        if (today.session() != null) {
            parts.add(planned("edzés", today.session().title(), today.session().time(), today.session().done()));
        }
        today.sport().forEach(s -> parts.add(planned("sport", SportKindNames.of(s.sport()), s.time(), s.done())));
        if (today.recovery() != null) {
            parts.add("kímélő mód: " + today.recovery().reason());
        }
        return String.join("; ", parts);
    }

    /** A plan whose time has passed is not ahead of him, whether he did it or not. */
    private String planned(String what, String name, LocalTime time, boolean done) {
        String state = done ? " (már megvolt)" : now == null || time == null ? ""
            : time.isAfter(now) ? " (még hátravan)" : " (az időpontja már elmúlt, nem tudni, megvolt-e)";
        return what + ": " + name + (time == null ? "" : " " + HH_MM.format(time)) + state;
    }

    // ------------------------------------------------------------------ the evaluation without a model

    NightReview ruleReview() {
        List<String> out = new ArrayList<>();
        out.add(lengthParagraph());
        out.add(hasStages() ? stageParagraph()
            : "Az alvásszakaszokat erről az éjszakáról nem látom, ezért csak a hosszáról tudok beszélni.");
        if (night.sleepingHr() != null) {
            out.add(pulseParagraph());
        }
        return new NightReview(headline(), out, tonight == null ? null
            : HH_MM.format(tonight) + " a lefekvési célod, ma ezt az egyet próbáld tartani.",
            evening == null ? null : evening.says(), false);
    }

    private String headline() {
        if (targetMin <= 0) {
            return "Ennyit látok az éjszakádból";
        }
        double share = night.totalMin() / (double) targetMin;
        if (share < 0.75) {
            return night.totalMin() < 300 ? "Nagyon rövid éjszaka volt" : "Rövid éjszaka volt";
        }
        return share < 0.95 ? "Egy kicsit rövid éjszaka volt" : "Megvolt az alvásod";
    }

    private String lengthParagraph() {
        StringBuilder b = new StringBuilder(accusative(length(night.totalMin()))).append(" aludtál");
        if (targetMin > 0) {
            int off = night.totalMin() - targetMin;
            b.append(Math.abs(off) < 10 ? ", ez az alvásigényednek felel meg." : ", ez " + by(length(Math.abs(off))) + " "
                + (off < 0 ? "kevesebb" : "több") + " az alvásigényednél.");
        } else {
            b.append('.');
        }
        Integer usual = usual(before, Night::totalMin);
        if (usual != null) {
            int off = night.totalMin() - usual;
            b.append(Math.abs(off) < 15 ? " Mostanában is nagyjából ennyit alszol."
                : " Mostanában átlagosan " + accusative(length(usual)) + " alszol, ennél most "
                    + (off < 0 ? "kevesebb" : "több") + " jutott.");
        }
        return b.toString();
    }

    private String stageParagraph() {
        StringBuilder b = new StringBuilder();
        Integer deep = night.deepMin();
        Integer usual = usual(sameDevice, Night::deepMin);
        if (deep != null) {
            b.append("Ebből ").append(length(deep)).append(" volt mély alvás");
            b.append(usual == null ? "." : switch (compare(deep, usual)) {
                case -1 -> ", kevesebb a szokásosnál. Ilyenkor a tested kevesebbet pihent, mint általában.";
                case 1 -> ", több a szokásosnál. Ez az a szakasz, amikor a tested a legtöbbet pihen.";
                default -> ", ami a szokásos.";
            });
        }
        if (night.remMin() != null) {
            b.append(b.isEmpty() ? "" : " ").append("Az álmodós szakaszokban ").append(accusative(length(night.remMin())))
                .append(" töltöttél.");
        }
        if (b.isEmpty()) { // light sleep alone
            b.append("A mély alvásodat és az álmodós szakaszt erről az éjszakáról nem látom.");
        }
        if (course != null && course.awakenings() > 0) {
            b.append(" Éjjel ").append(length(course.awakeMin())).append(" ébrenlét szakította meg az alvásodat.");
        }
        return b.toString();
    }

    private String pulseParagraph() {
        int hr = night.sleepingHr();
        Integer usual = usual(sameDevice, Night::sleepingHr);
        String first = "Éjjel a pulzusod átlagosan " + hr + " volt";
        if (usual == null) {
            return first + ". Néhány éjszaka múlva meg tudom mondani, hogy ez nálad sok vagy kevés.";
        }
        int off = hr - usual;
        if (Math.abs(off) <= PULSE_BAND) {
            return first + ", ami nálad a szokásos.";
        }
        return off > 0
            ? first + ", " + off + " ütéssel magasabb a szokásosnál. Ezt okozhatja késői étkezés, esti edzés, alkohol vagy"
                + " kezdődő betegség is."
            : first + ", " + -off + " ütéssel alacsonyabb a szokásosnál. Ez általában a pihentség jele.";
    }

    // ------------------------------------------------------------------ helpers

    private boolean hasStages() {
        return night.deepMin() != null || night.remMin() != null || night.lightMin() != null;
    }

    private int asleep() {
        int sum = zero(night.deepMin()) + zero(night.remMin()) + zero(night.lightMin());
        return sum > 0 ? sum : night.totalMin();
    }

    private static int compare(int value, int usual) {
        if (Math.abs(value - usual) <= Math.max(5, usual * USUAL_BAND)) {
            return 0;
        }
        return value < usual ? -1 : 1;
    }

    /** The average over the nights that have the value; null under {@link #USUAL_NIGHTS} of them. */
    private static Integer usual(List<Night> nights, Function<Night, Integer> value) {
        List<Integer> known = nights.stream().map(value).filter(Objects::nonNull).toList();
        return known.size() < USUAL_NIGHTS ? null
            : (int) Math.round(known.stream().mapToInt(Integer::intValue).average().orElseThrow());
    }

    private static int zero(Integer v) {
        return v == null ? 0 : v;
    }

    static String length(int minutes) {
        return RuleVerdicts.duration(minutes);
    }

    /** „6 óra 11 perc" → „6 óra 11 percet", „8 óra" → „8 órát". */
    static String accusative(String length) {
        return length.endsWith("óra") ? length.substring(0, length.length() - 1) + "át" : length + "et";
    }

    /** „2 óra 10 perc" → „2 óra 10 perccel", „1 óra" → „1 órával". */
    static String by(String length) {
        return length.endsWith("óra") ? length.substring(0, length.length() - 1) + "ával" : length + "cel";
    }

    /** „15 perc" → „15 percre", „1 óra" → „1 órára". */
    static String onto(String length) {
        return length.endsWith("óra") ? length.substring(0, length.length() - 1) + "ára" : length + "re";
    }

    /** How the night went, read off the stage course; clock times run from the bedtime. */
    private record Course(int onsetMin, LocalTime firstDeep, int longestDeep, int awakenings, int awakeMin,
                          LocalTime longestAwakeAt, int longestAwake, int deepFirstHalf, int deepSecondHalf) {

        static Course of(Night n) {
            if (n.course() == null || n.course().isEmpty() || n.bedtime() == null) {
                return null;
            }
            LocalTime bed = LocalTime.parse(n.bedtime());
            List<BoopDay.Segment> c = n.course();
            int first = 0;
            while (first < c.size() && c.get(first).stage() == 0) {
                first++;
            }
            int last = c.size() - 1;
            while (last > first && c.get(last).stage() == 0) {
                last--;
            }
            if (first >= c.size()) {
                return null;
            }
            int total = c.stream().mapToInt(BoopDay.Segment::minutes).sum();
            int at = 0;
            int onset = 0;
            LocalTime firstDeep = null;
            LocalTime awakeAt = null;
            int longestDeep = 0;
            int awakenings = 0;
            int awake = 0;
            int longestAwake = 0;
            int half1 = 0;
            int half2 = 0;
            for (int i = 0; i < c.size(); i++) {
                BoopDay.Segment s = c.get(i);
                if (i < first) {
                    onset += s.minutes();
                } else if (s.stage() == 3) {
                    firstDeep = firstDeep == null ? bed.plusMinutes(at) : firstDeep;
                    longestDeep = Math.max(longestDeep, s.minutes());
                    int inFirst = Math.max(0, Math.min(at + s.minutes(), total / 2) - at);
                    half1 += inFirst;
                    half2 += s.minutes() - inFirst;
                } else if (s.stage() == 0 && i < last && s.minutes() >= AWAKE_MIN) {
                    awakenings++;
                    awake += s.minutes();
                    if (s.minutes() > longestAwake) {
                        longestAwake = s.minutes();
                        awakeAt = bed.plusMinutes(at);
                    }
                }
                at += s.minutes();
            }
            return new Course(onset, firstDeep, longestDeep, awakenings, awake, awakeAt, longestAwake, half1, half2);
        }

        String text() {
            List<String> parts = new ArrayList<>();
            parts.add(onsetMin == 0 ? "szinte azonnal elaludt" : "elalvás " + length(onsetMin) + " alatt");
            if (firstDeep == null) {
                parts.add("mély szakasz nem volt");
            } else {
                parts.add("első mély szakasz " + HH_MM.format(firstDeep) + "-kor");
                parts.add("leghosszabb mély szakasz " + length(longestDeep));
                parts.add("a mély alvásból az éjszaka első felére " + length(deepFirstHalf) + ", a másodikra "
                    + length(deepSecondHalf) + " jutott");
            }
            parts.add(awakenings == 0 ? "nem ébredt fel hosszabb időre"
                : "felébredt " + awakenings + " alkalommal, összesen " + onto(length(awakeMin)) + ", a leghosszabb "
                    + HH_MM.format(longestAwakeAt) + "-kor " + length(longestAwake));
            return String.join("; ", parts);
        }
    }
}
