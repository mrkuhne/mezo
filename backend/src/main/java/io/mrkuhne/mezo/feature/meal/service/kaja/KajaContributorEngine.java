package io.mrkuhne.mezo.feature.meal.service.kaja;

import io.mrkuhne.mezo.feature.meal.service.kaja.KajaDayInput.Line;
import io.mrkuhne.mezo.feature.meal.service.kaja.KajaDayInput.Meal;
import io.mrkuhne.mezo.feature.meal.service.kaja.KajaDayInput.Window;
import io.mrkuhne.mezo.feature.meal.service.kaja.KajaResult.Contributor;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.function.ToDoubleFunction;
import org.springframework.stereotype.Component;

/**
 * The Kaja day score (mezo-r36n9.288.8, spec §5.2 / §5.7, plan Task 2) — pure: every number of the page's score and
 * contributors comes from here. Each contributor yields a fraction 0..1; positives score {@code fraction × weight}
 * renormalised over the positives that have data, negatives subtract {@code fraction × cap}. A contributor whose input
 * is missing, or whose facts cover less than half of the day's kcal, is hidden — never scored as zero.
 */
@Component
public class KajaContributorEngine {

    private static final Locale HU = Locale.forLanguageTag("hu");
    private static final double MIN_COVERAGE = 0.5;
    private static final double MAIN_MEAL_KCAL = 300;
    private static final double LATE_MEAL_KCAL = 400;
    private static final int LOGGED_DAYS_FOR_REGULARITY = 7;
    private static final double VEG_FRUIT_PORTION_G = 80;
    private static final int VEG_FRUIT_PORTIONS = 5;
    private static final double WHOLEGRAIN_G = 60;
    private static final double PROCESSED_MEAT_G = 50;
    private static final double FRIED_ITEMS = 2;

    private final KajaProperties props;

    public KajaContributorEngine(KajaProperties props) {
        this.props = props;
    }

    public KajaResult score(KajaDayInput in) {
        double eaten = in.lines().stream().mapToDouble(Line::kcal).sum();
        Map<UUID, String> bands = new LinkedHashMap<>();
        for (Meal m : in.meals()) {
            bands.put(m.id(), glucoseBand(m));
        }
        Double kcalTarget = in.targets().get("kcal");
        if (kcalTarget != null && eaten < props.lockShare() * kcalTarget) {
            int toUnlock = (int) Math.ceil(props.lockShare() * kcalTarget - eaten);
            return new KajaResult(true, toUnlock, null, null, List.of(), bands);
        }

        List<Raw> raws = new ArrayList<>();
        Day d = new Day(in, eaten, bands);
        add(raws, "fiber", +1, d.fiber());
        add(raws, "plants", +1, d.plants());
        add(raws, "legumes", +1, d.legumes());
        add(raws, "unprocessed", +1, d.unprocessed());
        add(raws, "protein", +1, d.protein());
        add(raws, "protein-spread", +1, d.proteinSpread());
        add(raws, "post-workout", +1, d.postWorkout());
        add(raws, "macro-balance", +1, d.macroBalance());
        add(raws, "water", +1, d.water());
        add(raws, "regularity", +1, d.regularity());
        add(raws, "veg-fruit", +1, d.vegFruit());
        add(raws, "wholegrain", +1, d.wholegrain());
        add(raws, "omega3", +1, d.omega3());
        add(raws, "micros", +1, d.micros());
        add(raws, "sugar", -1, d.sugar());
        add(raws, "salt", -1, d.salt());
        add(raws, "satfat", -1, d.satfat());
        add(raws, "upf", -1, d.upf());
        add(raws, "glucose-spike", -1, d.glucoseSpike());
        add(raws, "late-eating", -1, d.lateEating());
        add(raws, "alcohol", -1, d.alcohol());
        add(raws, "sensitivity", -1, d.sensitivity());
        add(raws, "processed-meat", -1, d.processedMeat());
        add(raws, "fried", -1, d.fried());

        double weightSum = raws.stream().filter(r -> r.sign > 0).mapToDouble(r -> r.weight).sum();
        double scale = weightSum > 0 ? 100.0 / weightSum : 0;
        double plus = 0, minus = 0, plusRaw = 0;
        List<Contributor> out = new ArrayList<>();
        for (Raw r : raws) {
            double max = r.sign > 0 ? r.weight * scale : r.weight;
            double points = r.fraction.value * max;
            if (r.sign > 0) {
                plus += points;
                plusRaw += r.fraction.value * r.weight;
            } else {
                minus += points;
            }
            out.add(new Contributor(r.key, r.sign, points, max, r.fraction.text, r.fraction.mealIds));
        }
        out.sort(Comparator.comparingDouble(Contributor::points).reversed());
        int score = (int) Math.max(0, Math.min(100, Math.round(plus - minus)));
        Double quality = weightSum > 0 ? plusRaw / weightSum : null;
        return new KajaResult(false, 0, score, quality, out, bands);
    }

    private void add(List<Raw> raws, String key, int sign, Fraction f) {
        Integer w = (sign > 0 ? props.positive() : props.negative()).get(key);
        if (f == null || w == null || w <= 0) {
            return;
        }
        raws.add(new Raw(key, sign, w, f));
    }

    /** The plate's glucose band — the app's {@code GlucoseResponse} rule; the index itself never leaves the server. */
    static String glucoseBand(Meal m) {
        double carbs = m.c();
        double load = carbs * (0.6 + 0.4 * Math.min(1, m.sugarG() / Math.max(1, carbs)));
        double brake = m.fiberG() * 2 + m.p() * 0.25 + m.f() * 0.2;
        double index = load - brake;
        return index < 12 ? "low" : index < 24 ? "mid" : "high";
    }

    private record Raw(String key, int sign, double weight, Fraction fraction) {
    }

    private record Fraction(double value, String text, List<UUID> mealIds) {
        Fraction {
            value = Math.max(0, Math.min(1, value));
        }
    }

    /** Per-day derived values. */
    private final class Day {
        private final KajaDayInput in;
        private final double eaten;
        private final Map<UUID, String> bands;

        Day(KajaDayInput in, double eaten, Map<UUID, String> bands) {
            this.in = in;
            this.eaten = eaten;
            this.bands = bands;
        }

        /** Σ of a fact over the lines that know it, scaled up to the whole day; null below half coverage. */
        private Double dayFact(Function<Line, Double> fact) {
            if (eaten <= 0) {
                return null;
            }
            double covered = 0, sum = 0;
            for (Line l : in.lines()) {
                Double v = fact.apply(l);
                if (v != null) {
                    covered += l.kcal();
                    sum += v;
                }
            }
            double coverage = covered / eaten;
            return coverage < MIN_COVERAGE ? null : sum / coverage;
        }

        private List<UUID> mealsBy(ToDoubleFunction<Line> amount) {
            Map<UUID, Double> perMeal = new LinkedHashMap<>();
            for (Line l : in.lines()) {
                double v = amount.applyAsDouble(l);
                if (v > 0) {
                    perMeal.merge(l.mealId(), v, Double::sum);
                }
            }
            return perMeal.entrySet().stream().sorted(Map.Entry.<UUID, Double>comparingByValue().reversed())
                .map(Map.Entry::getKey).toList();
        }

        private Double target(String key) {
            Double t = in.targets().get(key);
            return t == null || t <= 0 ? null : t;
        }

        private double coverageOf(Function<Line, Object> fact) {
            if (eaten <= 0) {
                return 0;
            }
            return in.lines().stream().filter(l -> fact.apply(l) != null).mapToDouble(Line::kcal).sum() / eaten;
        }

        Fraction fiber() {
            Double g = dayFact(Line::fiberG);
            Double t = target("fiber");
            if (g == null || t == null) {
                return null;
            }
            return new Fraction(g / t, fmt("%d g a %d g-os célból", Math.round(g), Math.round(t)),
                mealsBy(l -> nz(l.fiberG())));
        }

        // ── step 2 (mezo-r36n9.288.8 Task 10): tags and micros from the food composition table ──

        private boolean tagsKnown() {
            return coverageOf(Line::tags) >= MIN_COVERAGE;
        }

        private boolean tagged(Line l, String... tags) {
            if (l.tags() == null) {
                return false;
            }
            for (String t : tags) {
                if (l.tags().contains(t)) {
                    return true;
                }
            }
            return false;
        }

        private double gramsTagged(String... tags) {
            return in.lines().stream().filter(l -> tagged(l, tags) && l.grams() != null).mapToDouble(Line::grams).sum();
        }

        /** Five portions of 80 g (WHO) fill it. */
        Fraction vegFruit() {
            if (!tagsKnown()) {
                return null;
            }
            double portions = gramsTagged("veg", "fruit") / VEG_FRUIT_PORTION_G;
            return new Fraction(portions / VEG_FRUIT_PORTIONS, fmt("%.1f adag a %d-ből", portions, VEG_FRUIT_PORTIONS),
                mealsBy(l -> tagged(l, "veg", "fruit") ? l.kcal() : 0));
        }

        /** One cooked portion (60 g) of whole grain fills it. */
        Fraction wholegrain() {
            if (!tagsKnown()) {
                return null;
            }
            double g = gramsTagged("wholegrain");
            return new Fraction(g / WHOLEGRAIN_G, g <= 0 ? "ma még nem volt" : fmt("%d g teljes kiőrlésű", (int) Math.round(g)),
                mealsBy(l -> tagged(l, "wholegrain") ? l.kcal() : 0));
        }

        /** An omega-3 food (oily fish, walnut, flax, chia, canola) in the last three days fills it. */
        Fraction omega3() {
            Integer days = in.omega3Days();
            if (days == null) {
                return null;
            }
            return new Fraction(days > 0 ? 1 : 0, days > 0 ? "volt az utóbbi 3 napban" : "az utóbbi 3 napban nem volt",
                mealsBy(l -> tagged(l, "omega3") ? l.kcal() : 0));
        }

        /** Vitamins and minerals: the share of the KNOWN micro goals that are met (≥ 90 %); unknown ones never count. */
        Fraction micros() {
            int known = 0, met = 0;
            for (String key : FoodComposition.MICRO_KEYS) {
                Double t = target(key);
                Double v = dayFact(l -> l.micros() == null ? null : l.micros().get(key));
                if (t == null || v == null) {
                    continue;
                }
                known++;
                if (v >= t * 0.9) {
                    met++;
                }
            }
            if (known == 0) {
                return null;
            }
            return new Fraction((double) met / known, fmt("%d cél teljesült az ismert %d-ből", met, known), List.of());
        }

        /** 50 g of processed meat (WHO) takes the whole cap. */
        Fraction processedMeat() {
            if (!tagsKnown()) {
                return null;
            }
            double g = gramsTagged("processed_meat");
            List<UUID> meals = mealsBy(l -> tagged(l, "processed_meat") ? l.kcal() : 0);
            return new Fraction(g / PROCESSED_MEAT_G, meals.isEmpty() ? "nem volt" : fmt("%d g feldolgozott hús", (int) Math.round(g)),
                meals);
        }

        /** Two deep-fried items take the whole cap. */
        Fraction fried() {
            if (!tagsKnown()) {
                return null;
            }
            long n = in.lines().stream().filter(l -> tagged(l, "fried")).count();
            return new Fraction(n / FRIED_ITEMS, n == 0 ? "nem volt" : fmt("%d olajban sült étel", n),
                mealsBy(l -> tagged(l, "fried") ? l.kcal() : 0));
        }

        Fraction plants() {
            if (coverageOf(Line::category) < MIN_COVERAGE) {
                return null;
            }
            Set<String> seen = new HashSet<>();
            for (Line l : in.lines()) {
                if (l.category() != null && props.plantCategories().contains(l.category())) {
                    seen.add(l.category());
                }
            }
            return new Fraction((double) seen.size() / props.plantTarget(),
                fmt("%d növénycsoport a %d-ből", seen.size(), props.plantTarget()),
                mealsBy(l -> isPlant(l) ? l.kcal() : 0));
        }

        Fraction legumes() {
            if (coverageOf(Line::category) < MIN_COVERAGE) {
                return null;
            }
            List<UUID> meals = mealsBy(l -> isLegume(l) ? l.kcal() : 0);
            return new Fraction(meals.isEmpty() ? 0 : 1, meals.isEmpty() ? "ma még nem volt" : "volt ma", meals);
        }

        Fraction unprocessed() {
            Double share = novaShare(n -> n <= 2);
            return share == null ? null : new Fraction(share, fmt("az energia %d%%-a feldolgozatlan", pct(share)),
                mealsBy(l -> l.nova() != null && l.nova() <= 2 ? l.kcal() : 0));
        }

        Fraction protein() {
            Double t = target("protein");
            if (t == null || eaten <= 0) {
                return null;
            }
            double g = in.lines().stream().mapToDouble(Line::p).sum();
            return new Fraction(g / t, fmt("%d g a %d g-os célból", Math.round(g), Math.round(t)), mealsBy(Line::p));
        }

        Fraction proteinSpread() {
            List<Meal> main = in.meals().stream().filter(m -> m.kcal() >= MAIN_MEAL_KCAL).toList();
            if (main.isEmpty()) {
                return null;
            }
            List<UUID> hit = main.stream().filter(m -> m.p() >= props.proteinFloorG())
                .sorted(Comparator.comparingDouble(Meal::p).reversed()).map(Meal::id).toList();
            return new Fraction((double) hit.size() / main.size(),
                fmt("%d / %d főétkezésben legalább %d g", hit.size(), main.size(), props.proteinFloorG()), hit);
        }

        Fraction postWorkout() {
            if (in.workoutEnds() == null || in.workoutEnds().isEmpty()) {
                return null;
            }
            List<UUID> hit = new ArrayList<>();
            for (Meal m : in.meals()) {
                for (LocalTime end : in.workoutEnds()) {
                    int dmin = minutes(m.at()) - minutes(end);
                    if (dmin >= 0 && dmin <= 120 && !hit.contains(m.id())) {
                        hit.add(m.id());
                    }
                }
            }
            return new Fraction(hit.isEmpty() ? 0 : 1,
                hit.isEmpty() ? "edzés után 2 órán belül nem volt evés" : "edzés után 2 órán belül ettél", hit);
        }

        Fraction macroBalance() {
            Double tp = target("protein"), tc = target("carbs"), tf = target("fat");
            if (tp == null || tc == null || tf == null || eaten <= 0) {
                return null;
            }
            double p = 0, c = 0, f = 0;
            for (Line l : in.lines()) {
                p += l.p() * 4;
                c += l.c() * 4;
                f += l.f() * 9;
            }
            double sum = p + c + f, tsum = tp * 4 + tc * 4 + tf * 9;
            if (sum <= 0) {
                return null;
            }
            double tv = 0.5 * (Math.abs(p / sum - tp * 4 / tsum) + Math.abs(c / sum - tc * 4 / tsum)
                + Math.abs(f / sum - tf * 9 / tsum));
            double v = Math.max(0, 1 - tv * 2);
            return new Fraction(v, fmt("%d%%-ban a cél szerinti arány", pct(v)), List.of());
        }

        Fraction water() {
            Double t = target("water");
            if (in.waterMl() == null || t == null) {
                return null;
            }
            return new Fraction(in.waterMl() / t, fmt("%.1f l a %.1f l-es célból", in.waterMl() / 1000.0, t / 1000.0),
                List.of());
        }

        Fraction regularity() {
            List<Window> windows = in.planWindows() == null ? List.of() : in.planWindows();
            if (in.loggedDays() < LOGGED_DAYS_FOR_REGULARITY || windows.isEmpty() || in.meals().isEmpty()) {
                return null;
            }
            int inside = 0;
            for (Meal m : in.meals()) {
                if (windows.stream().anyMatch(w -> within(m.at(), w))) {
                    inside++;
                }
            }
            int missed = 0;
            for (Window w : windows) {
                boolean passed = in.now() == null || w.to().isBefore(in.now());
                if (passed && in.meals().stream().noneMatch(m -> within(m.at(), w))) {
                    missed++;
                }
            }
            double v = (double) inside / in.meals().size() - (double) missed / windows.size();
            return new Fraction(v, fmt("%d / %d étkezés a szokott időben", inside, in.meals().size()), List.of());
        }

        Fraction sugar() {
            Double g = dayFact(Line::sugarG);
            if (g == null) {
                return null;
            }
            double share = g * 4 / eaten;
            return new Fraction((share - 0.10) / 0.10, fmt("%d g, az energia %d%%-a", Math.round(g), pct(share)),
                mealsBy(l -> nz(l.sugarG())));
        }

        Fraction salt() {
            Double g = dayFact(Line::saltG);
            Double limit = target("salt");
            if (g == null || limit == null) {
                return null;
            }
            return new Fraction((g - limit) / limit, fmt("%.1f g, a határ %.0f g", g, limit), mealsBy(l -> nz(l.saltG())));
        }

        Fraction satfat() {
            Double g = dayFact(Line::satfatG);
            if (g == null) {
                return null;
            }
            double share = g * 9 / eaten;
            return new Fraction((share - 0.10) / 0.05, fmt("%d g, az energia %d%%-a", Math.round(g), pct(share)),
                mealsBy(l -> nz(l.satfatG())));
        }

        Fraction upf() {
            Double share = novaShare(n -> n == 4);
            return share == null ? null : new Fraction(share / 0.5,
                fmt("az energia %d%%-a ultra-feldolgozott", pct(share)),
                mealsBy(l -> l.nova() != null && l.nova() == 4 ? l.kcal() : 0));
        }

        Fraction glucoseSpike() {
            if (in.meals().isEmpty()) {
                return null;
            }
            List<UUID> high = in.meals().stream().filter(m -> "high".equals(bands.get(m.id())))
                .sorted(Comparator.comparingDouble(Meal::c).reversed()).map(Meal::id).toList();
            return new Fraction(high.size() / 2.0,
                high.isEmpty() ? "nem volt nagy kiugrás" : fmt("%d étkezés dobhatja meg", high.size()), high);
        }

        Fraction lateEating() {
            if (in.medianBedtime() == null) {
                return null;
            }
            int bed = minutes(in.medianBedtime());
            List<UUID> hit = in.meals().stream().filter(m -> m.kcal() >= LATE_MEAL_KCAL).filter(m -> {
                int before = Math.floorMod(bed - minutes(m.at()), 1440);
                return before > 0 && before <= 180;
            }).map(Meal::id).toList();
            return new Fraction(hit.isEmpty() ? 0 : 1,
                hit.isEmpty() ? "lefekvés előtt 3 órán belül nem volt nagy étkezés"
                    : "nagy étkezés lefekvés előtt 3 órán belül", hit);
        }

        Fraction alcohol() {
            if (in.alcoholMarked() == null) {
                return null;
            }
            return new Fraction(in.alcoholMarked() ? 1 : 0, in.alcoholMarked() ? "volt ma alkohol" : "nem volt alkohol",
                List.of());
        }

        Fraction sensitivity() {
            if (in.sensitivityHits() == null) {
                return null;
            }
            int hits = in.sensitivityHits();
            return new Fraction(hits / 2.0, hits == 0 ? "nem volt érzékeny étel" : fmt("%d étkezésben", hits), List.of());
        }

        private Double novaShare(java.util.function.IntPredicate group) {
            if (coverageOf(Line::nova) < MIN_COVERAGE) {
                return null;
            }
            double covered = 0, match = 0;
            for (Line l : in.lines()) {
                if (l.nova() != null) {
                    covered += l.kcal();
                    if (group.test(l.nova())) {
                        match += l.kcal();
                    }
                }
            }
            return covered <= 0 ? null : match / covered;
        }

        private boolean isPlant(Line l) {
            return l.category() != null && props.plantCategories().contains(l.category());
        }

        private boolean isLegume(Line l) {
            return "legumes".equals(l.category()) || "nuts_seeds".equals(l.category());
        }
    }

    private static boolean within(LocalTime t, Window w) {
        return !t.isBefore(w.from()) && !t.isAfter(w.to());
    }

    private static int minutes(LocalTime t) {
        return t.getHour() * 60 + t.getMinute();
    }

    private static double nz(Double v) {
        return v == null ? 0 : v;
    }

    private static int pct(double share) {
        return (int) Math.round(share * 100);
    }

    private static String fmt(String pattern, Object... args) {
        return String.format(HU, pattern, args);
    }
}
