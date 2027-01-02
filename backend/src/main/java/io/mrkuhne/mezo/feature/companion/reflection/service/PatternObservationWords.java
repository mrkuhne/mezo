package io.mrkuhne.mezo.feature.companion.reflection.service;

import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import java.util.Locale;
import java.util.Optional;
import java.util.function.DoubleFunction;

/**
 * mezo-r36n9.599: one followed series in the words the owner reads on the pattern's own page. The
 * catalogue's {@code labelHu} is written for the monitor („gym-volumen”, „akut:krónikus terhelés”);
 * here every key says what a day with MORE of it and a day with LESS of it is called, and how one
 * day's value is written. Pure, so the whole vocabulary is testable without a database.
 *
 * @param label the series itself, lower case („alváshossz”)
 * @param high  a day above the usual („hosszabb alvás”)
 * @param low   a day below the usual („rövidebb alvás”)
 * @param icon  the wire's open icon vocabulary
 * @param value one day's value; null for a yes/no series, whose day is simply {@code high} or {@code low}
 */
record PatternObservationWords(String label, String high, String low, String icon,
                               boolean clock, DoubleFunction<String> value) {

    private static final Locale HU = Locale.forLanguageTag("hu-HU");
    private static final String NBSP = "\u00a0";
    /** A day's text is read only where he left enough of it to be sure. */
    private static final String NO_TEXT = "nincs tőled elég szöveg";

    static PatternObservationWords of(String key) {
        if (key.startsWith(DerivedSeriesService.PEOPLE_PREFIX)) {
            String name = "„" + key.substring(DerivedSeriesService.PEOPLE_PREFIX.length()).strip() + "”";
            return yesNo(name + " említése", name + " említése", name + " említése nélküli nap", "text");
        }
        if (key.startsWith(DerivedSeriesService.TOPIC_PREFIX)) {
            String topic = "„" + key.substring(DerivedSeriesService.TOPIC_PREFIX.length()).strip() + "”";
            return yesNo(topic + " téma", topic + " téma", topic + " téma nélküli nap", "text");
        }
        Optional<MetricKey> metric = DerivedSeriesService.metricKey(key);
        return metric.map(PatternObservationWords::of)
                .orElseGet(() -> number("érték", "magasabb érték", "alacsonyabb érték", "other", ""));
    }

    private static PatternObservationWords of(MetricKey key) {
        return switch (key) {
            case SLEEP_QUALITY -> outOf10("alvásminőség", "jobb alvás", "gyengébb alvás", "sleep");
            case SLEEP_DURATION_H -> new PatternObservationWords("alvás", "hosszabb alvás", "rövidebb alvás", "sleep",
                    false, PatternObservationWords::duration);
            case BEDTIME_HOUR -> clock("lefekvés", "későbbi lefekvés", "korábbi lefekvés", "sleep");
            case WAKEUP_HOUR -> clock("ébredés", "későbbi ébredés", "korábbi ébredés", "sleep");
            case SLEEP_AWAKENINGS -> number("éjszakai ébredések száma", "több éjszakai ébredés", "kevesebb éjszakai ébredés",
                    "sleep", "");
            case BEDTIME_VARIABILITY -> number("lefekvés ingadozása", "ingadozóbb lefekvés", "egyenletesebb lefekvés", "sleep", " óra");
            case TRAINING_RPE -> outOf10("edzés erőssége", "keményebb edzés", "könnyebb edzés", "training");
            case SPORT_LOAD_MIN -> number("sport", "több sport", "kevesebb sport", "training", " perc");
            case GYM_VOLUME_KG -> number("kondiban megmozgatott súly", "nagyobb kondiedzés", "kisebb kondiedzés", "training", " kg");
            case GYM_WORKLOAD -> number("edzés terhelésérzete (1–3)", "megterhelőbb edzés", "könnyebbnek érzett edzés", "training", "");
            case GYM_JOINT_PAIN -> number("ízületi fájdalom edzésen (1–3)", "erősebb ízületi fájdalom",
                    "enyhébb ízületi fájdalom", "training", "");
            case RUN_HR_RECOVERY_S -> number("pulzus megnyugvása futás után", "lassabban megnyugvó pulzus",
                    "gyorsabban megnyugvó pulzus", "training", " mp");
            case ACWR -> number("mostani terhelés a megszokotthoz képest", "magasabb terhelési arány",
                    "alacsonyabb terhelési arány", "training", "×");
            case TRAINING_MONOTONY -> number("edzések egyformasága", "egyformább edzésnapok", "változatosabb edzésnapok", "training", "");
            case SHOULDER_STRAIN -> number("váll terhelése", "nagyobb vállterhelés", "kisebb vállterhelés", "training", "");
            case COMBINED_LOAD_MIN -> number("összes edzés", "több edzés", "kevesebb edzés", "training", " perc");
            case ACTIVE_KCAL -> number("mozgással elégetett energia", "több elégetett energia", "kevesebb elégetett energia",
                    "training", " kcal");
            case EXERCISE_MIN -> number("mozgás", "több mozgás", "kevesebb mozgás", "training", " perc");
            case LATE_MEAL_HOUR -> clock("utolsó étkezés", "későbbi utolsó étkezés", "korábbi utolsó étkezés", "food");
            case DAILY_KCAL -> number("napi kalória", "több kalória", "kevesebb kalória", "food", " kcal");
            case DAILY_PROTEIN_G -> number("napi fehérje", "több fehérje", "kevesebb fehérje", "food", " g");
            case DAILY_CARBS_G -> number("napi szénhidrát", "több szénhidrát", "kevesebb szénhidrát", "food", " g");
            case DAILY_FAT_G -> number("napi zsír", "több zsír", "kevesebb zsír", "food", " g");
            case DAILY_SUGAR_G -> number("napi cukor", "több cukor", "kevesebb cukor", "food", " g");
            case DAILY_SALT_G -> number("napi só", "több só", "kevesebb só", "food", " g");
            case DAILY_FIBER_G -> number("napi rost", "több rost", "kevesebb rost", "food", " g");
            case MEAL_SCORE -> new PatternObservationWords("étkezések pontszáma", "jobb étkezések", "gyengébb étkezések",
                    "food", false, v -> plain(v * 100, 0) + "/100");
            case NOVA4_KCAL_PCT -> number("ultrafeldolgozott ételek aránya", "több ultrafeldolgozott étel",
                    "kevesebb ultrafeldolgozott étel", "food", "%");
            case MEDICATION_CYCLE_DAY -> number("nap a gyógyszer óta", "gyógyszertől távolabbi nap", "gyógyszerhez közelebbi nap", "other", "");
            case MEDICATION_DOSE_MG -> number("gyógyszeradag", "nagyobb gyógyszeradag", "kisebb gyógyszeradag", "other", " mg");
            case DAILY_WATER_ML -> number("vízbevitel", "több víz", "kevesebb víz", "water", " ml");
            case WEIGHT_DELTA_KG -> new PatternObservationWords("reggeli súlyváltozás", "magasabb reggeli súlyváltozás",
                    "alacsonyabb reggeli súlyváltozás", "weight", false, v -> (v > 0 ? "+" : "") + plain(v, 2) + NBSP + "kg");
            case WEIGHT_TREND_PCT_WK -> number("heti súlyváltozás", "magasabb heti súlyváltozás", "alacsonyabb heti súlyváltozás", "weight", "%");
            case CHECKIN_STRESS -> outOf10("stressz", "feszültebb nap", "nyugodtabb nap", "mind");
            case CHECKIN_ENERGY -> outOf10("energia", "több energia", "kevesebb energia", "mind");
            case CHECKIN_BODY -> outOf10("testérzet", "jobb testérzet", "rosszabb testérzet", "body");
            case CHECKIN_MENTAL -> outOf10("fejtisztaság", "tisztább fej", "fáradtabb fej", "mind");
            case CHECKIN_MOOD -> outOf10("hangulat", "jobb hangulat", "rosszabb hangulat", "mind");
            case CHECKIN_RESTED -> outOf10("kipihentség", "kipihentebb reggel", "fáradtabb reggel", "sleep");
            case CHECKIN_SORENESS -> outOf10("izomláz", "erősebb izomláz", "enyhébb izomláz", "body");
            case CHECKIN_PAIN -> outOf10("fájdalom", "erősebb fájdalom", "enyhébb fájdalom", "body");
            case CHECKIN_MOTIVATION -> outOf10("motiváció", "több motiváció", "kevesebb motiváció", "mind");
            case CHECKIN_HUNGER -> outOf10("éhség", "nagyobb éhség", "kisebb éhség", "food");
            case CHECKIN_CRAVING -> outOf10("sóvárgás", "erősebb sóvárgás", "enyhébb sóvárgás", "food");
            case CHECKIN_DIGESTION -> outOf10("emésztés", "jobb emésztés", "rosszabb emésztés", "body");
            case CHECKIN_CONNECTION -> outOf10("kapcsolódás", "erősebb kapcsolódás", "gyengébb kapcsolódás", "mind");
            case CHECKIN_DAY -> outOf10("a nap mérlege", "jobbnak érzett nap", "rosszabbnak érzett nap", "mind");
            case HABITS_DONE -> number("kész szokások", "több kész szokás", "kevesebb kész szokás", "habit", "");
            case RITUAL_CLOSED -> yesNo("esti lezárás", "lezárt este", "lezáratlan este", "habit");
            case DAILY_XP -> number("szokáspontok", "több szokáspont", "kevesebb szokáspont", "habit", "");
            case SOCIAL_MENTIONS -> number("említett emberek", "több említett ember", "kevesebb említett ember", "text", "");
            case WEEKEND -> yesNo("a hét napja", "hétvége", "hétköznap", "calendar");
            case TEXT_MOOD -> outOf5("hangulat a szövegeidben", "jobb hangulatú szöveg", "rosszabb hangulatú szöveg");
            case TEXT_ENERGY -> outOf5("energia a szövegeidben", "energikusabb szöveg", "fáradtabb szöveg");
            case TEXT_STRESS -> outOf5("feszültség a szövegeidben", "feszültebb szöveg",
                    "nyugodtabb szöveg");
            case TEXT_SOCIAL_CONTACT -> yesNo("társaság", "társas nap", "egyedül töltött nap", "text");
            case DAY_SCORE -> number("napi pontszám", "jobb nap", "gyengébb nap", "other", "");
            case STEPS -> number("lépések", "több lépés", "kevesebb lépés", "steps", " lépés");
            case RESTING_HR -> number("nyugalmi pulzus", "magasabb nyugalmi pulzus", "alacsonyabb nyugalmi pulzus", "body", "");
            case HRV_MS -> number("pulzus ingadozása", "nagyobb pulzusingadozás", "kisebb pulzusingadozás", "body", " ms");
            case DAY_CAPACITY_LOAD -> new PatternObservationWords("nap telítettsége", "telítettebb nap", "lazább nap",
                    "calendar", false, v -> plain(v * 100, 0) + "%");
            case ALCOHOL_DRINKS -> number("alkohol", "több alkohol", "kevesebb alkohol", "food", " ital");
            case CAFFEINE_CUPS -> number("koffein", "több koffein", "kevesebb koffein", "food", " adag");
            case AVG_HR -> number("átlagpulzus", "magasabb átlagpulzus", "alacsonyabb átlagpulzus", "body", "");
            case SUPPLEMENTS_TAKEN -> number("bevett kiegészítők", "több bevett kiegészítő", "kevesebb bevett kiegészítő",
                    "food", "");
            case MEALS_LOGGED -> number("étkezések száma", "több étkezés", "kevesebb étkezés", "food", "");
            case NEEDS_LEVEL -> number("szükségletek szintje", "jobban fedezett szükségletek",
                    "kevésbé fedezett szükségletek", "body", "%");
            case GYM_SETS -> number("sorozatok a kondiban", "több sorozat", "kevesebb sorozat", "training", "");
            case MOVEMENT_KCAL -> number("edzéssel elégetett energia", "több edzéssel elégetett energia",
                    "kevesebb edzéssel elégetett energia", "training", " kcal");
            case DAILY_DISTANCE_M -> number("megtett távolság", "hosszabb megtett távolság", "rövidebb megtett távolság",
                    "steps", " m");
            case TRAINING_ROUNDS -> number("körök száma", "több kör", "kevesebb kör", "training", "");
            case DECISION_OUTCOME -> outOf5("döntések kimenetele", "jobban sikerült döntés", "rosszabbul sikerült döntés");
        };
    }

    /** One day's line under its date: „Alvás másnap: 7 óra 50 perc”, or just „Hétvége” for a yes/no series. */
    String line(double v, int lagDays) {
        String when = switch (lagDays) {
            case 0 -> "";
            case 1 -> " másnap";
            default -> " " + lagDays + " nappal később";
        };
        if (value == null) {
            String word = v > 0 ? high : low;
            return when.isEmpty() ? capital(word) : capital(when.strip()) + ": " + word;
        }
        return capital(label) + when + ": " + value.apply(v);
    }

    /** „Több lépés”, or „Több lépés után” when the effect is read on a later day. */
    static String dayLabel(String word, int lagDays) {
        return capital(word) + (lagDays == 0 ? "" : " után");
    }

    /**
     * Why a day has no value, after „12 napon …”. For many series no row means that nothing happened,
     * not that something got lost: a rest day has no gym volume, and that is no gap in his data.
     */
    static String absence(String key) {
        if (key.startsWith(DerivedSeriesService.PEOPLE_PREFIX) || key.startsWith(DerivedSeriesService.TOPIC_PREFIX)) {
            return NO_TEXT;
        }
        return DerivedSeriesService.metricKey(key).map(metric -> switch (metric) {
            case SPORT_LOAD_MIN -> "nem volt sport";
            case GYM_VOLUME_KG -> "nem volt kondiedzés";
            case GYM_WORKLOAD, GYM_JOINT_PAIN -> "nincs kondiedzés utáni visszajelzés";
            case TRAINING_RPE -> "nincs edzés megadott erősséggel";
            case RUN_HR_RECOVERY_S -> "nincs futás mért pulzussal";
            case LATE_MEAL_HOUR, MEALS_LOGGED, DAILY_KCAL, DAILY_PROTEIN_G, DAILY_CARBS_G, DAILY_FAT_G ->
                    "nincs rögzített étkezés";
            case TEXT_MOOD, TEXT_ENERGY, TEXT_STRESS, TEXT_SOCIAL_CONTACT -> NO_TEXT;
            default -> null;
        }).orElseGet(() -> "nincs adat erről: " + of(key).label());
    }

    static String capital(String s) {
        int i = s.startsWith("„") ? 1 : 0;
        return s.length() <= i ? s : s.substring(0, i) + s.substring(i, i + 1).toUpperCase(HU) + s.substring(i + 1);
    }


    private static PatternObservationWords number(String label, String high, String low, String icon, String unit) {
        return new PatternObservationWords(label, high, low, icon, false,
                v -> plain(v, Math.abs(v) >= 20 ? 0 : 1) + unit.replace(" ", NBSP));
    }

    private static PatternObservationWords outOf10(String label, String high, String low, String icon) {
        return new PatternObservationWords(label, high, low, icon, false, v -> plain(v, 1) + "/10");
    }

    private static PatternObservationWords outOf5(String label, String high, String low) {
        return new PatternObservationWords(label, high, low, "text", false, v -> plain(v, 1) + "/5");
    }

    private static PatternObservationWords clock(String label, String high, String low, String icon) {
        return new PatternObservationWords(label, high, low, icon, true, PatternObservationWords::clockTime);
    }

    private static PatternObservationWords yesNo(String label, String high, String low, String icon) {
        return new PatternObservationWords(label, high, low, icon, false, null);
    }

    /** Hungarian number: decimal comma, a thin group break from five digits, no trailing zero. */
    static String plain(double v, int digits) {
        java.math.BigDecimal rounded = java.math.BigDecimal.valueOf(v)
                .setScale(digits, java.math.RoundingMode.HALF_UP).stripTrailingZeros();
        String text = rounded.signum() == 0 ? "0" : rounded.toPlainString();
        int dot = text.indexOf('.');
        String whole = dot < 0 ? text : text.substring(0, dot);
        int sign = whole.startsWith("-") ? 1 : 0;
        if (whole.length() - sign > 4) {
            whole = whole.replaceAll("(?<=\\d)(?=(\\d{3})+$)", NBSP);
        }
        return dot < 0 ? whole : whole + "," + text.substring(dot + 1);
    }

    static String duration(double hours) {
        long minutes = Math.round(hours * 60);
        long h = minutes / 60;
        long m = minutes % 60;
        return h + NBSP + "óra" + (m == 0 ? "" : " " + m + NBSP + "perc");
    }

    /** The series' fractional hour; after midnight it counts on from 24, so an evening sorts before it. */
    private static String clockTime(double hour) {
        long minutes = Math.floorMod(Math.round(hour * 60), 24 * 60L);
        return minutes / 60 + ":" + String.format(Locale.ROOT, "%02d", minutes % 60);
    }
}
