package io.mrkuhne.mezo.feature.boop.service;

import static io.mrkuhne.mezo.feature.boop.service.NightFacts.accusative;
import static io.mrkuhne.mezo.feature.boop.service.NightFacts.by;
import static io.mrkuhne.mezo.feature.boop.service.NightFacts.length;

import java.time.Duration;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Optional;
import java.util.stream.Collectors;

/**
 * What happened before he went to bed and may matter for the night (mezo-r36n9.595). Pure: {@link NightEveningReader}
 * collects, this decides what is said and what stands out.
 *
 * <p>What stands out follows how good the evidence is: a late hard session (under 4 hours before bed), alcohol, a lot of
 * caffeine and a bedtime far off his own usual are well supported; a big meal just before bed only weakly. An evening
 * pulse without a workout has no published limit: ours is his own usual evening + 20 beats for a quarter of an hour.
 * A daytime sleep takes off the tiredness the night needs: it stands out when it was long or ended in the last 8 hours.
 * Nothing here is a verdict: a sentence says what happened, {@link #says()} what usually goes with it.
 */
final class NightEvening {

    /** The pulse is read this long before bed. */
    static final int PULSE_WINDOW_MIN = 180;
    static final int PULSE_OVER_USUAL = 20;
    static final int PULSE_RUN_MIN = 15;
    /** The length of one uploaded pulse bucket. */
    private static final int BUCKET_MIN = 5;
    /** The pulse needs time to settle after a workout; those minutes are the workout's. */
    private static final int AFTER_WORKOUT_MIN = 30;
    private static final int PULSE_BAND = 5;
    private static final int LATER_THAN_USUAL_MIN = 60;
    private static final int USUAL_BED_BAND_MIN = 20;
    private static final int HARD_SESSION_MIN = 240;
    private static final int MODERATE_SESSION_MIN = 120;
    private static final int MEAL_CLOSE_MIN = 120;
    private static final int BIG_MEAL_CLOSE_MIN = 180;
    private static final int BIG_MEAL_KCAL = 600;
    /** Before this many minutes a meal is not the evening's: the evening one is then missing, not early. */
    private static final int EVENING_MEAL_MIN = 480;
    private static final int DRINK_WINDOW_MIN = 120;
    private static final int DRINK_WORTH_ML = 300;
    private static final int MUCH_CAFFEINE = 3;
    private static final int HIGH_STRESS = 7;
    private static final int HARD_DAY_PERCENT = 75;
    /** From this much sleep during the day on, the evening feels it whenever it was. */
    private static final int LONG_NAP_MIN = 90;
    private static final int NAP_MIN = 30;
    private static final int NAP_CLOSE_MIN = 480;
    /** At most this many causes are put into words; the rest stand in the list. */
    private static final int SAID = 2;
    private static final DateTimeFormatter HH_MM = DateTimeFormatter.ofPattern("HH:mm");

    /** A finished workout, sport or walk. */
    record Activity(String name, LocalDateTime start, LocalDateTime end, Double rpe, Integer avgHr, boolean gym,
                    boolean walk) {}

    record Eaten(String title, LocalDateTime at, int kcal, double fatG, double sugarG, boolean drink) {}

    record Water(LocalDateTime at, int ml) {}

    /** A daytime sleep; {@code title} is what it is called. */
    record Nap(String title, LocalDateTime start, LocalDateTime end, int asleepMin) {}

    /** One 5-minute pulse bucket. */
    record Pulse(LocalDateTime at, double bpm) {}

    /**
     * {@code null} = not known; a count of 0 = he said there was none. {@code untimedSession}: he logged a session that
     * day without a clock time, so it is in no list here, yet it may be behind the evening's pulse.
     */
    record Inputs(LocalDateTime bed, LocalTime usualBed, List<Nap> naps, List<Activity> activities, Integer loadPercent,
                  List<Eaten> eaten, List<Water> water, Integer caffeine, Integer alcohol, Integer stress,
                  LocalTime stressAt, List<Pulse> pulse, Integer usualPulse, boolean untimedSession) {}

    /** {@code kind} names the icon; {@code time} is null for something of the whole day; {@code notable} = may have played a part. */
    record Item(String kind, String time, String title, String text, boolean notable) {}

    private final Inputs in;
    /** Strongest evidence first. */
    private final List<Ranked> found = new ArrayList<>();

    private record Ranked(LocalDateTime at, Item item, String goesWith) {}

    private NightEvening(Inputs in) {
        this.in = in;
        naps();
        alcohol();
        training();
        caffeine();
        bedtime();
        pulse();
        meal();
        stress();
        load();
        drink();
        water();
    }

    static NightEvening of(Inputs in) {
        return new NightEvening(in);
    }

    // ------------------------------------------------------------------ what the card and the model read

    /** In the order of the evening: what belongs to the whole day first, the bedtime last. */
    List<Item> items() {
        return found.stream()
            .sorted(Comparator.comparing(Ranked::at, Comparator.nullsFirst(Comparator.naturalOrder())))
            .map(Ranked::item).toList();
    }

    boolean anythingNotable() {
        return found.stream().anyMatch(r -> r.item().notable());
    }

    /** The few sentences without a model. */
    String says() {
        List<String> why = found.stream().filter(r -> r.item().notable()).map(Ranked::goesWith).distinct().limit(SAID).toList();
        if (!why.isEmpty()) {
            return String.join(" ", why);
        }
        if (found.stream().allMatch(r -> r.item().kind().equals("bedtime"))) {
            return "Keveset tudok a lefekvés előtti óráidról, ezért nem tudom megmondani, mi hatott az alvásodra.";
        }
        return "Nem látok semmi feltűnőt a lefekvés előtti óráidban, ami megzavarhatta az alvásodat.";
    }

    /** What he did not write down, in one sentence; null when nothing is missing. */
    String notSeen() {
        List<String> missing = new ArrayList<>();
        if (in.eaten().stream().noneMatch(e -> !e.drink())) {
            missing.add("étkezést");
        } else if (lastMeal().isEmpty()) {
            missing.add("esti étkezést");
        }
        if (in.water().isEmpty() && in.eaten().stream().noneMatch(Eaten::drink)) {
            missing.add("folyadékot");
        }
        if (in.caffeine() == null) {
            missing.add("koffeint");
        }
        if (in.alcohol() == null) {
            missing.add("alkoholt");
        }
        if (missing.isEmpty()) {
            return null;
        }
        String list = missing.size() == 1 ? missing.getFirst()
            : String.join(", ", missing.subList(0, missing.size() - 1)) + " és " + missing.getLast();
        return "Aznapra nem írtál be " + list + ", ezért erről nem tudok mondani semmit.";
    }

    /** The same facts for the written evaluation. */
    String text() {
        String seen = items().stream()
            .map(i -> i.title() + (i.time() == null ? "" : " " + i.time()) + ": " + i.text()
                + (i.notable() ? " (közrejátszhatott)" : ""))
            .collect(Collectors.joining(" "));
        return notSeen() == null ? seen : seen + " " + notSeen();
    }

    // ------------------------------------------------------------------ the single things

    private void bedtime() {
        LocalTime usual = in.usualBed();
        if (usual == null) {
            add(in.bed(), new Item("bedtime", hhmm(in.bed()), "Lefekvés", "Még nem tudom, mikor szoktál lefeküdni.", false), null);
            return;
        }
        int off = afterNoon(in.bed().toLocalTime()) - afterNoon(usual);
        String text = Math.abs(off) < USUAL_BED_BAND_MIN ? "Nagyjából a szokásos idődben."
            : capital(by(length(Math.abs(off)))) + (off > 0 ? " később" : " korábban") + ", mint a szokásos " + HH_MM.format(usual) + ".";
        add(in.bed(), new Item("bedtime", hhmm(in.bed()), "Lefekvés", text, off > LATER_THAN_USUAL_MIN),
            "Ha a szokásosnál jóval később fekszel le, jellemzően rövidebb lesz az éjszaka, mert reggel ugyanúgy felébredsz.");
    }

    private void naps() {
        for (Nap n : in.naps()) {
            if (n.end().isAfter(in.bed())) {
                continue;
            }
            int before = beforeBed(n.end());
            add(n.start(), new Item("nap", hhmm(n.start()), n.title(),
                capital(accusative(length(n.asleepMin()))) + " aludtál, és " + hhmm(n.end()) + "-kor ébredtél, "
                    + by(length(before)) + " lefekvés előtt.",
                n.asleepMin() >= LONG_NAP_MIN || n.asleepMin() >= NAP_MIN && before < NAP_CLOSE_MIN),
                "Ha lefekvés előtt már aludtál, kevésbé vagy álmos, ezért nehezebb lehet elaludni, és rövidebb lehet az éjszaka.");
        }
    }

    /** The last workout before bed, or an earlier one that was still too close for how hard it was. */
    private void training() {
        List<Activity> done = in.activities().stream().filter(a -> !a.walk() && !a.end().isAfter(in.bed()))
            .sorted(Comparator.comparing(Activity::end).reversed()).toList();
        if (done.isEmpty()) {
            return;
        }
        Activity a = done.stream().filter(this::tooLate).findFirst().orElse(done.getFirst());
        int before = beforeBed(a.end());
        String hard = switch (effort(a)) {
            case HARD -> "Kemény volt, és ";
            case MODERATE -> "Közepesen megterhelő volt, és ";
            default -> "";
        };
        String text = capital(hard + by(length(before)) + " lefekvés előtt ért véget.");
        add(a.end(), new Item("training", hhmm(a.end()), capital(a.name()), text, tooLate(a)),
            "Megerőltető mozgás után a testednek órák kellenek, mire megnyugszik, ezért a késői edzés rövidebb és nyugtalanabb"
                + " alvással járhat együtt.");
    }

    private boolean tooLate(Activity a) {
        int before = beforeBed(a.end());
        return switch (effort(a)) {
            case HARD -> before < HARD_SESSION_MIN;
            case MODERATE -> before < MODERATE_SESSION_MIN;
            case LIGHT -> false;
        };
    }

    private enum Effort { HARD, MODERATE, LIGHT }

    /** His own effort value first; without one the pulse of the session; a gym session without either is moderate. */
    private static Effort effort(Activity a) {
        if (a.rpe() != null) {
            return a.rpe() >= 7 ? Effort.HARD : a.rpe() >= 5 ? Effort.MODERATE : Effort.LIGHT;
        }
        if (a.avgHr() != null) {
            return a.avgHr() >= 140 ? Effort.HARD : a.avgHr() >= 115 || a.gym() ? Effort.MODERATE : Effort.LIGHT;
        }
        return a.gym() ? Effort.MODERATE : Effort.LIGHT;
    }

    private void load() {
        Integer p = in.loadPercent();
        if (p == null) {
            return;
        }
        String text = p <= 25 ? "Könnyű napod volt." : p <= 50 ? "Közepes napod volt."
            : p <= HARD_DAY_PERCENT ? "Keményebb napod volt." : "Nagyon kemény napod volt.";
        add(null, new Item("load", null, "Napi terhelés", text, p > HARD_DAY_PERCENT),
            "Nagyon kemény nap után több alvásra van szüksége a testednek.");
    }

    /** Only one of the evening: breakfast told as the last meal would say that he ate nothing after it. */
    private Optional<Eaten> lastMeal() {
        return in.eaten().stream()
            .filter(e -> !e.drink() && !e.at().isAfter(in.bed()) && beforeBed(e.at()) <= EVENING_MEAL_MIN)
            .max(Comparator.comparing(Eaten::at));
    }

    private void meal() {
        lastMeal().ifPresent(e -> {
            int before = beforeBed(e.at());
            boolean close = before < MEAL_CLOSE_MIN || before < BIG_MEAL_CLOSE_MIN && e.kcal() >= BIG_MEAL_KCAL;
            String type = fatty(e) ? " Zsíros étel volt." : e.sugarG() >= 40 ? " Sok cukor volt benne." : "";
            String text = capital(e.title()) + (e.kcal() > 0 ? ", " + e.kcal() + " kcal, " : ", ") + by(length(before))
                + " lefekvés előtt." + type;
            add(e.at(), new Item("meal", hhmm(e.at()), "Utolsó beírt étkezés", text, close),
                "Közvetlenül a lefekvés előtti nagyobb étkezés után könnyebben felébredhetsz éjjel.");
        });
    }

    private static boolean fatty(Eaten e) {
        return e.fatG() >= 25 && e.kcal() > 0 && e.fatG() * 9 / e.kcal() >= 0.4;
    }

    private void drink() {
        in.eaten().stream().filter(e -> e.drink() && !e.at().isAfter(in.bed()) && beforeBed(e.at()) <= HARD_SESSION_MIN)
            .max(Comparator.comparing(Eaten::at))
            .ifPresent(e -> add(e.at(), new Item("drink", hhmm(e.at()), "Esti ital",
                capital(e.title()) + ", " + by(length(beforeBed(e.at()))) + " lefekvés előtt.", false), null));
    }

    private void water() {
        List<Water> late = in.water().stream()
            .filter(w -> !w.at().isAfter(in.bed()) && beforeBed(w.at()) <= DRINK_WINDOW_MIN).toList();
        int ml = late.stream().mapToInt(Water::ml).sum();
        if (ml < DRINK_WORTH_ML) {
            return;
        }
        LocalDateTime last = late.stream().map(Water::at).max(Comparator.naturalOrder()).orElseThrow();
        add(last, new Item("water", hhmm(last), "Folyadék",
            litres(ml) + " litert írtál be a lefekvés előtti két órában. Ha akkor is ittad meg, éjjel ki kellhetett menned.",
            false), null);
    }

    private void caffeine() {
        Integer n = in.caffeine();
        if (n == null) {
            return;
        }
        add(null, new Item("caffeine", null, "Koffein", n == 0 ? "Aznap nem volt." : n + " adagot írtál be aznap.",
            n >= MUCH_CAFFEINE), "A koffein sokáig a testedben marad, ezért a sok vagy késői kávé rövidebb alvással járhat együtt.");
    }

    private void alcohol() {
        Integer n = in.alcohol();
        if (n == null) {
            return;
        }
        add(null, new Item("alcohol", null, "Alkohol", n == 0 ? "Aznap nem volt." : n + " italt írtál be aznap.", n > 0),
            "Alkohol után kevesebb szokott lenni az álmodós szakasz, és az éjszaka elején magasabb a pulzus.");
    }

    private void stress() {
        if (in.stress() == null || in.stressAt() == null) {
            return;
        }
        LocalDateTime at = in.bed().toLocalDate().atTime(in.stressAt());
        at = at.isAfter(in.bed()) ? at.minusDays(1) : at;
        add(at, new Item("stress", hhmm(at), "Feszültség", "Este ennyire érezted magad feszültnek: " + in.stress() + " a 10-ből.",
            in.stress() >= HIGH_STRESS), "Feszült este után nehezebb lehet elaludni.");
    }

    /** A stretch far above his own usual evening with no workout behind it, else how the evening went. */
    private void pulse() {
        if (in.usualPulse() == null) {
            return;
        }
        List<Pulse> quiet = in.pulse().stream().filter(p -> !p.at().isAfter(in.bed()) && beforeBed(p.at()) <= PULSE_WINDOW_MIN
            && in.activities().stream().noneMatch(a -> !p.at().isBefore(a.start().minusMinutes(BUCKET_MIN))
                && !p.at().isAfter(a.end().plusMinutes(AFTER_WORKOUT_MIN)))).sorted(Comparator.comparing(Pulse::at)).toList();
        List<Pulse> run = longestHighRun(quiet);
        if (!run.isEmpty()) {
            int minutes = runMinutes(run);
            long bpm = Math.round(run.stream().mapToDouble(Pulse::bpm).average().orElseThrow());
            add(run.getFirst().at(), new Item("pulse", hhmm(run.getFirst().at()), "Magas pulzus", during(minutes)
                    + " át " + bpm + " körül járt, esténként nálad " + in.usualPulse() + " a szokásos. "
                    + (in.untimedSession() ? "Aznap írtál be mozgást, lehet, hogy az látszik itt." : "Edzést nem látok hozzá."),
                    !in.untimedSession()),
                "Ha a pulzusod még lefekvés előtt is magas, a tested nehezebben áll át a pihenésre.");
            return;
        }
        if (quiet.size() < 6) { // under half an hour of readings says nothing about an evening
            return;
        }
        long typical = Math.round(median(quiet.stream().map(Pulse::bpm).toList()));
        long off = typical - in.usualPulse();
        String text = Math.abs(off) <= PULSE_BAND ? "A lefekvés előtti órákban a szokásos volt, " + typical + " körül."
            : "A lefekvés előtti órákban " + typical + " körül járt, " + Math.abs(off) + " ütéssel "
                + (off > 0 ? "a szokásos fölött." : "a szokásos alatt.");
        add(in.bed().minusMinutes(1), new Item("pulse", null, "Esti pulzus", text, false), null);
    }

    private List<Pulse> longestHighRun(List<Pulse> quiet) {
        List<Pulse> best = List.of();
        List<Pulse> run = new ArrayList<>();
        for (Pulse p : quiet) {
            boolean high = p.bpm() >= in.usualPulse() + PULSE_OVER_USUAL;
            if (!high || !run.isEmpty() && Duration.between(run.getLast().at(), p.at()).toMinutes() > 2 * BUCKET_MIN) {
                run = new ArrayList<>();
            }
            if (high) {
                run.add(p);
                if (runMinutes(run) >= PULSE_RUN_MIN && run.size() >= 3 && run.size() > best.size()) {
                    best = List.copyOf(run);
                }
            }
        }
        return best;
    }

    private static int runMinutes(List<Pulse> run) {
        return (int) Duration.between(run.getFirst().at(), run.getLast().at()).toMinutes() + BUCKET_MIN;
    }

    // ------------------------------------------------------------------ helpers

    private void add(LocalDateTime at, Item item, String goesWith) {
        found.add(new Ranked(at, item, goesWith));
    }

    private int beforeBed(LocalDateTime at) {
        return (int) Duration.between(at, in.bed()).toMinutes();
    }

    /** "20 percen", "1 órán", "1 óra 20 percen". */
    private static String during(int minutes) {
        String s = length(minutes);
        return s.endsWith("óra") ? s.substring(0, s.length() - 1) + "án" : s + "en";
    }

    static double median(List<Double> values) {
        List<Double> v = values.stream().sorted().toList();
        int n = v.size();
        return n % 2 == 1 ? v.get(n / 2) : (v.get(n / 2 - 1) + v.get(n / 2)) / 2;
    }

    /** Minutes since noon, so 23:30 and 00:30 are an hour apart. */
    static int afterNoon(LocalTime t) {
        return (t.toSecondOfDay() / 60 + 12 * 60) % (24 * 60);
    }

    private static String hhmm(LocalDateTime t) {
        return HH_MM.format(t);
    }

    private static String litres(int ml) {
        return String.format(java.util.Locale.ROOT, "%.1f", ml / 1000.0).replace('.', ',').replace(",0", "");
    }

    private static String capital(String s) {
        return s.isEmpty() ? s : s.substring(0, 1).toUpperCase(java.util.Locale.ROOT) + s.substring(1);
    }
}
