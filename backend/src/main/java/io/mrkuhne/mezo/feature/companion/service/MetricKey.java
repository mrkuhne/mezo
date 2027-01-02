package io.mrkuhne.mezo.feature.companion.service;

import static io.mrkuhne.mezo.feature.companion.service.MetricReading.NO_FACT;
import static io.mrkuhne.mezo.feature.companion.service.MetricReading.of;
import static io.mrkuhne.mezo.feature.companion.service.MetricReading.workedOut;
import static io.mrkuhne.mezo.feature.lifelog.fact.DailySeries.count;
import static io.mrkuhne.mezo.feature.lifelog.fact.DailySeries.latestHour;
import static io.mrkuhne.mezo.feature.lifelog.fact.DailySeries.max;
import static io.mrkuhne.mezo.feature.lifelog.fact.DailySeries.mean;
import static io.mrkuhne.mezo.feature.lifelog.fact.DailySeries.sum;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.train.service.sport.SportWorkoutKinds;
import java.util.Set;

/**
 * The per-day scalar metrics the V3.1 pattern engine can correlate — {@link #correlatable()} says
 * which of them the engine and the catalog actually SEE. Each says with its {@link MetricReading}
 * what it reads from the common record; what one recipe cannot give is worked out in
 * {@link MetricSeriesService}. The pair catalog ({@code mezo.companion.patterns.pairs}) wires
 * pairs of these — config can trim/re-lag pairs without code, a new number needs a new line here.
 * {@code sourceHu} + {@code domain} a Motor tab UI-mezői (mezo-18bx): honnan jön az adat, és
 * melyik élet-doménhez tartozik a metrika.
 */
public enum MetricKey {

    SLEEP_QUALITY("alvásminőség", "Alvás-napló", MetricDomain.SLEEP,
            of(max(Measure.SLEEP_QUALITY, FactType.SLEEP))),
    SLEEP_DURATION_H("alváshossz", "Alvás-napló", MetricDomain.SLEEP,
            of(max(Measure.SLEEP_H, FactType.SLEEP))),
    TRAINING_RPE("edzés-RPE", "Sport- és futás-napló (RPE)", MetricDomain.TRAIN,
            of(mean(Measure.RPE, FactType.SPORT, FactType.RUN).except(MetricKey::walk))),
    SPORT_LOAD_MIN("sportterhelés", "Sport-napló (perc)", MetricDomain.TRAIN,
            of(sum(Measure.DURATION_MIN, FactType.SPORT).except(MetricKey::walk))),
    GYM_VOLUME_KG("gym-volumen", "Workout szettek (súly×ism.)", MetricDomain.TRAIN,
            of(sum(Measure.VOLUME_KG, FactType.GYM).aboveZero())),
    LATE_MEAL_HOUR("utolsó étkezés ideje", "Étkezés-napló (utolsó étkezés)", MetricDomain.FUEL,
            of(latestHour(FactType.MEAL)), MetricValueKind.CLOCK_HOUR),
    DAILY_KCAL("napi kalória", "Étkezés-napló", MetricDomain.FUEL,
            of(sum(Measure.KCAL, FactType.MEAL).aboveZero())),
    MEDICATION_CYCLE_DAY("Gyógyszer-ciklusnap", "Gyógyszer-napló", MetricDomain.FUEL,
            workedOut(Set.of(FactType.MEDICATION), Set.of(Measure.DOSE))),
    DAILY_WATER_ML("vízbevitel", "Víz-számláló", MetricDomain.FUEL,
            of(sum(Measure.WATER_ML, FactType.WATER).aboveZero())),
    WEIGHT_DELTA_KG("reggeli súlyváltozás", "Reggeli mérlegelés", MetricDomain.BODY,
            workedOut(Set.of(FactType.WEIGHT), Set.of(Measure.WEIGHT_KG))),
    CHECKIN_STRESS("stressz-szint", "Check-in sheet", MetricDomain.MIND,
            of(mean(Measure.STRESS, FactType.CHECK_IN))),
    CHECKIN_ENERGY("energia-szint", "Check-in sheet", MetricDomain.MIND,
            of(mean(Measure.ENERGY, FactType.CHECK_IN))),
    GYM_WORKLOAD("gym-terhelésérzet", "Set debrief a workoutban", MetricDomain.TRAIN,
            of(mean(Measure.WORKLOAD, FactType.GYM))),
    GYM_JOINT_PAIN("ízületi fájdalom", "Set debrief a workoutban", MetricDomain.TRAIN,
            of(max(Measure.JOINT_PAIN, FactType.GYM))),
    CHECKIN_BODY("testérzet", "Check-in sheet", MetricDomain.BODY,
            of(mean(Measure.BODY, FactType.CHECK_IN))),
    CHECKIN_MENTAL("mentális állapot", "Check-in sheet", MetricDomain.MIND,
            of(mean(Measure.MENTAL, FactType.CHECK_IN))),
    BEDTIME_HOUR("lefekvés ideje", "Alvás-napló", MetricDomain.SLEEP,
            of(max(Measure.BEDTIME_HOUR, FactType.SLEEP)), MetricValueKind.CLOCK_HOUR),
    WAKEUP_HOUR("ébredés ideje", "Alvás-napló", MetricDomain.SLEEP,
            of(max(Measure.WAKEUP_HOUR, FactType.SLEEP)), MetricValueKind.CLOCK_HOUR),
    SLEEP_AWAKENINGS("éjszakai ébredések", "Alvás-napló", MetricDomain.SLEEP,
            of(max(Measure.AWAKENINGS, FactType.SLEEP))),
    DAILY_PROTEIN_G("napi fehérje", "Étkezés-napló", MetricDomain.FUEL,
            of(sum(Measure.PROTEIN_G, FactType.MEAL).aboveZero())),
    MEAL_SCORE("étkezés-pontszám", "Étkezés-pontozó", MetricDomain.FUEL,
            of(mean(Measure.MEAL_SCORE, FactType.MEAL))),
    MEDICATION_DOSE_MG("Gyógyszer-dózis", "Gyógyszer-napló", MetricDomain.FUEL,
            workedOut(Set.of(FactType.MEDICATION), Set.of(Measure.DOSE))),
    HABITS_DONE("kész szokások", "Szokás-követő", MetricDomain.MIND,
            workedOut(Set.of(FactType.HABIT), Set.of(Measure.DONE))),
    RITUAL_CLOSED("esti lezárás", "Esti lezárás rituálé", MetricDomain.MIND,
            workedOut(Set.of(FactType.RITUAL), Set.of()), MetricValueKind.BINARY),
    DAILY_XP("napi XP", "Szokás XP", MetricDomain.MIND,
            NO_FACT),
    SOCIAL_MENTIONS("társas említések", "People-említések (kurált névlista)", MetricDomain.MIND,
            of(count(FactType.MENTION))),
    RUN_HR_RECOVERY_S("pulzus-visszaállás", "Futás-napló (pulzus-visszaállás)", MetricDomain.TRAIN,
            of(mean(Measure.HR_RECOVERY_S, FactType.RUN))),
    WEEKEND("hétvége", "naptár (származtatott)", MetricDomain.OTHER,
            NO_FACT, MetricValueKind.BINARY),
    ACWR("akut:krónikus terhelés", "származtatott: sport + gym terhelésből", MetricDomain.TRAIN,
            workedOut(Load.TYPES, Load.MEASURES)),
    TRAINING_MONOTONY("edzés-monotónia", "származtatott: a napi terhelés szórásából", MetricDomain.TRAIN,
            workedOut(Load.TYPES, Load.MEASURES)),
    BEDTIME_VARIABILITY("lefekvés-szórás", "származtatott: a lefekvési időkből", MetricDomain.SLEEP,
            workedOut(Set.of(FactType.SLEEP), Set.of(Measure.BEDTIME_HOUR))),
    SHOULDER_STRAIN("váll-terhelés", "Sport-napló (shoulder strain csúcs)", MetricDomain.TRAIN,
            of(max(Measure.SHOULDER_STRAIN, FactType.SPORT))),
    WEIGHT_TREND_PCT_WK("súlytrend %/hét", "származtatott: 7 napos súly-regresszió", MetricDomain.BODY,
            workedOut(Set.of(FactType.WEIGHT), Set.of(Measure.WEIGHT_KG))),
    COMBINED_LOAD_MIN("kombinált terhelés", "származtatott: sport-perc + gym perc-ekvivalens", MetricDomain.TRAIN,
            workedOut(Load.TYPES, Load.MEASURES)),
    TEXT_MOOD("hangulat (szöveg)", "Napló- és hála-bejegyzések (LLM-jel)", MetricDomain.MIND,
            NO_FACT),
    TEXT_ENERGY("energia (szöveg)", "Napló- és hála-bejegyzések (LLM-jel)", MetricDomain.MIND,
            NO_FACT),
    TEXT_STRESS("feszültség (szöveg)", "Napló- és hála-bejegyzések (LLM-jel)", MetricDomain.MIND,
            NO_FACT),
    /** bd mezo-dqzm: NEM korrelálható — a „társas nap" kérdésre a {@link #SOCIAL_MENTIONS} felel. */
    TEXT_SOCIAL_CONTACT("társas nap (szöveg)", "Napló- és hála-bejegyzések (LLM-jel)", MetricDomain.MIND,
            NO_FACT, MetricValueKind.BINARY, false),
    DAILY_CARBS_G("napi szénhidrát", "Étkezés-napló", MetricDomain.FUEL,
            of(sum(Measure.CARBS_G, FactType.MEAL).aboveZero())),
    DAILY_FAT_G("napi zsír", "Étkezés-napló", MetricDomain.FUEL,
            of(sum(Measure.FAT_G, FactType.MEAL).aboveZero())),
    DAILY_SUGAR_G("napi cukor", "Étkezés-napló (címke-pillanatképek)", MetricDomain.FUEL,
            of(sum(Measure.SUGAR_G, FactType.MEAL))),
    DAILY_SALT_G("napi só", "Étkezés-napló (címke-pillanatképek)", MetricDomain.FUEL,
            of(sum(Measure.SALT_G, FactType.MEAL))),
    DAILY_FIBER_G("napi rost", "Étkezés-napló (címke-pillanatképek)", MetricDomain.FUEL,
            of(sum(Measure.FIBER_G, FactType.MEAL))),
    // Check-in 2.0 (mezo-ck2, spec §3.8): a nap megválaszolt slotjainak átlaga (NULL = nem
    // válaszolt, sosem számít) — kivéve CHECKIN_PAIN, ami a nap csúcs-intenzitása, „Nem" = 0.
    CHECKIN_MOOD("hangulat", "Check-in sheet", MetricDomain.MIND,
            of(mean(Measure.MOOD, FactType.CHECK_IN))),
    CHECKIN_RESTED("kipihentség", "Check-in sheet (reggel)", MetricDomain.SLEEP,
            of(mean(Measure.RESTED, FactType.CHECK_IN))),
    CHECKIN_SORENESS("izomláz", "Check-in sheet", MetricDomain.BODY,
            of(mean(Measure.SORENESS, FactType.CHECK_IN))),
    CHECKIN_PAIN("fájdalom (napi csúcs)", "Check-in sheet (fájdalom-lépés)", MetricDomain.BODY,
            of(max(Measure.PAIN, FactType.CHECK_IN))),
    CHECKIN_MOTIVATION("motiváció", "Check-in sheet", MetricDomain.MIND,
            of(mean(Measure.MOTIVATION, FactType.CHECK_IN))),
    CHECKIN_HUNGER("éhség", "Check-in sheet", MetricDomain.FUEL,
            of(mean(Measure.HUNGER, FactType.CHECK_IN))),
    CHECKIN_CRAVING("sóvárgás", "Check-in sheet", MetricDomain.FUEL,
            of(mean(Measure.CRAVING, FactType.CHECK_IN))),
    CHECKIN_DIGESTION("emésztés", "Check-in sheet", MetricDomain.FUEL,
            of(mean(Measure.DIGESTION, FactType.CHECK_IN))),
    CHECKIN_CONNECTION("kapcsolódás", "Check-in sheet (este)", MetricDomain.MIND,
            of(mean(Measure.CONNECTION, FactType.CHECK_IN))),
    CHECKIN_DAY("a nap mérlege", "Check-in sheet (este)", MetricDomain.MIND,
            // the evening close writes it there on ten steps; its own row keeps the five of the old page
            of(mean(Measure.DAY_RATING, FactType.CHECK_IN))),
    // Check-in 2.0 follow-up B (mezo-ck2, spec §3.8/§3.4b): az app lezárt napjainak pontszáma
    // (a DayEvaluationEngine alapja — csak a mai nap előtti napok, pontszám nélküli nap = nincs
    // adat), és a nap NOVA-besorolt kalóriájából a NOVA 4 (ultrafeldolgozott) százaléka.
    DAY_SCORE("napi pontszám (app)", "Napértékelés (lezárt napok)", MetricDomain.MIND,
            NO_FACT),
    NOVA4_KCAL_PCT("ultrafeldolgozott arány", "Étkezés-napló (NOVA-besorolás)", MetricDomain.FUEL,
            workedOut(Set.of(FactType.MEAL), Set.of(Measure.KCAL, Measure.NOVA_KNOWN_KCAL, Measure.NOVA4_KCAL))),
    // mezo-r36n9.321: the watch (Apple Health daily aggregates, daily_metric) and the day capacity join the search.
    // A missing or zero reading is no data (a day the watch was off), never a real 0.
    STEPS("lépésszám", "Óra (Apple Health)", MetricDomain.BODY,
            of(max(Measure.STEPS, FactType.DAILY_METRIC).aboveZero())),
    RESTING_HR("nyugalmi pulzus", "Óra (Apple Health)", MetricDomain.BODY,
            of(max(Measure.RESTING_HR, FactType.DAILY_METRIC).aboveZero())),
    ACTIVE_KCAL("aktív energia", "Óra (Apple Health)", MetricDomain.TRAIN,
            of(max(Measure.ACTIVE_KCAL, FactType.DAILY_METRIC).aboveZero())),
    EXERCISE_MIN("mozgásperc", "Óra (Apple Health)", MetricDomain.TRAIN,
            of(max(Measure.EXERCISE_MIN, FactType.DAILY_METRIC).aboveZero())),
    HRV_MS("szívritmus-változékonyság", "Óra (Apple Health)", MetricDomain.BODY,
            of(max(Measure.HRV_MS, FactType.DAILY_METRIC).aboveZero())),
    DAY_CAPACITY_LOAD("a nap telítettsége", "Napi kapacitás (igény ÷ teherbírás)", MetricDomain.MIND,
            NO_FACT),
    // mezo-r36n9.585: numbers he logs, or the app keeps for him, that no seeker of patterns could see.
    ALCOHOL_DRINKS("alkohol (ital)", "A nap jelölői", MetricDomain.FUEL,
            of(sum(Measure.ALCOHOL, FactType.DAY_MARKER))),
    CAFFEINE_CUPS("koffein (adag)", "A nap jelölői", MetricDomain.FUEL,
            of(sum(Measure.CAFFEINE, FactType.DAY_MARKER))),
    AVG_HR("átlagpulzus", "Óra (Apple Health)", MetricDomain.BODY,
            of(max(Measure.AVG_HR, FactType.DAILY_METRIC).aboveZero())),
    SUPPLEMENTS_TAKEN("bevett kiegészítők", "Kiegészítő-napló", MetricDomain.FUEL,
            of(count(FactType.SUPPLEMENT))),
    MEALS_LOGGED("étkezések száma", "Étkezés-napló", MetricDomain.FUEL,
            of(count(FactType.MEAL))),
    // Served, but not offered as a pattern: each asks the same as a series above, or comes too rarely to compare days.
    NEEDS_LEVEL("szükségletek szintje", "Szükségletek (vízből, alvásból, mozgásból számolva)", MetricDomain.MIND,
            of(mean(Measure.NEED_LEVEL, FactType.NEEDS)), MetricValueKind.NUMBER, false),
    GYM_SETS("gym-sorozatok", "Workout szettek", MetricDomain.TRAIN,
            of(sum(Measure.SETS, FactType.GYM)), MetricValueKind.NUMBER, false),
    MOVEMENT_KCAL("mozgással elégetett kalória", "Sport-, futás-napló és óra", MetricDomain.TRAIN,
            of(sum(Measure.KCAL, FactType.SPORT, FactType.RUN, FactType.WATCH_WORKOUT).orElse(Measure.KCAL_ESTIMATE)),
            MetricValueKind.NUMBER, false),
    DAILY_DISTANCE_M("napi távolság", "Óra (Apple Health)", MetricDomain.TRAIN,
            of(max(Measure.DISTANCE_M, FactType.DAILY_METRIC).aboveZero()), MetricValueKind.NUMBER, false),
    TRAINING_ROUNDS("körök száma", "Sport- és futás-napló", MetricDomain.TRAIN,
            of(sum(Measure.ROUNDS, FactType.SPORT, FactType.RUN)), MetricValueKind.NUMBER, false),
    DECISION_OUTCOME("döntések kimenetele", "Döntés-napló", MetricDomain.MIND,
            of(mean(Measure.OUTCOME, FactType.DECISION)), MetricValueKind.NUMBER, false);

    /** What the load metrics stand on: minutes of movement and the lifted weight. */
    private static final class Load {
        private static final Set<FactType> TYPES = Set.of(FactType.SPORT, FactType.RUN, FactType.GYM);
        private static final Set<Measure> MEASURES = Set.of(Measure.DURATION_MIN, Measure.VOLUME_KG);
    }

    private final String labelHu;
    private final String sourceHu;
    private final MetricDomain domain;
    private final MetricReading reading;
    private final MetricValueKind valueKind;
    private final boolean correlatable;

    MetricKey(String labelHu, String sourceHu, MetricDomain domain, MetricReading reading) {
        this(labelHu, sourceHu, domain, reading, MetricValueKind.NUMBER);
    }

    MetricKey(String labelHu, String sourceHu, MetricDomain domain, MetricReading reading, MetricValueKind valueKind) {
        this(labelHu, sourceHu, domain, reading, valueKind, true);
    }

    MetricKey(String labelHu, String sourceHu, MetricDomain domain, MetricReading reading, MetricValueKind valueKind,
            boolean correlatable) {
        this.labelHu = labelHu;
        this.sourceHu = sourceHu;
        this.domain = domain;
        this.reading = reading;
        this.valueKind = valueKind;
        this.correlatable = correlatable;
    }

    /** A walk is movement, not training: its low effort would only dilute a hard day (mezo-r36n9.547, .585). */
    private static boolean walk(LifeFact fact) {
        return SportWorkoutKinds.isWalk(fact.kind());
    }

    public String labelHu() {
        return labelHu;
    }

    /** Honnan jön az adat — gyűjtő-felület vagy derivált-magyarázat (Motor tab, mezo-18bx). */
    public String sourceHu() {
        return sourceHu;
    }

    public MetricDomain domain() {
        return domain;
    }

    /** Which facts and numbers of the record it is read from. */
    public MetricReading reading() {
        return reading;
    }

    public MetricValueKind valueKind() {
        return valueKind;
    }

    /**
     * Felajánlható-e a korrelációs motornak és a Motor tab metrika-katalógusának? (bd mezo-dqzm)
     * Egy {@code false} kulcs továbbra is kiszolgálható a {@link MetricSeriesService#series}-ből —
     * belső fogyasztói (életcél-jelforrás, származtatott sorozatok) megkapják —, csak nem áll ott
     * önálló sorként a katalógusban. Ez az a kapcsoló, amivel két, ugyanarra a kérdésre felelő
     * sorozat közül az egyik visszalép belső jellé, ahelyett hogy tautologikus „összefüggést"
     * ajánlanánk a felhasználónak.
     */
    public boolean correlatable() {
        return correlatable;
    }

    /**
     * A wire/config kulcs (kebab-case), pl. {@code SLEEP_DURATION_H → "sleep-duration-h"} —
     * pontosan az, amit a {@code mezo.companion.patterns.pairs} katalógus is használ.
     */
    public String wireKey() {
        return name().toLowerCase(java.util.Locale.ROOT).replace('_', '-');
    }
}
