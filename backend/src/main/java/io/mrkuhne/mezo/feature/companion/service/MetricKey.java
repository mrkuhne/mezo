package io.mrkuhne.mezo.feature.companion.service;

/**
 * The per-day scalar metrics the V3.1 pattern engine can correlate — {@link #correlatable()} says
 * which of them the engine and the catalog actually SEE. Extractors live in
 * {@link MetricSeriesService}; the pair catalog ({@code mezo.companion.patterns.pairs}) wires
 * pairs of these — config can trim/re-lag pairs without code, new metrics need a new enum entry.
 * {@code sourceHu} + {@code domain} a Motor tab UI-mezői (mezo-18bx): honnan jön az adat, és
 * melyik élet-doménhez tartozik a metrika.
 */
public enum MetricKey {

    SLEEP_QUALITY("alvásminőség", "Alvás-napló", MetricDomain.SLEEP),
    SLEEP_DURATION_H("alváshossz", "Alvás-napló", MetricDomain.SLEEP),
    TRAINING_RPE("edzés-RPE", "Sport- és futás-napló (RPE)", MetricDomain.TRAIN),
    SPORT_LOAD_MIN("sportterhelés", "Sport-napló (perc)", MetricDomain.TRAIN),
    GYM_VOLUME_KG("gym-volumen", "Workout szettek (súly×ism.)", MetricDomain.TRAIN),
    LATE_MEAL_HOUR("utolsó étkezés ideje", "Étkezés-napló (utolsó étkezés)", MetricDomain.FUEL,
            MetricValueKind.CLOCK_HOUR),
    DAILY_KCAL("napi kalória", "Étkezés-napló", MetricDomain.FUEL),
    MEDICATION_CYCLE_DAY("Gyógyszer-ciklusnap", "Gyógyszer-napló", MetricDomain.FUEL),
    DAILY_WATER_ML("vízbevitel", "Víz-számláló", MetricDomain.FUEL),
    WEIGHT_DELTA_KG("reggeli súlyváltozás", "Reggeli mérlegelés", MetricDomain.BODY),
    CHECKIN_STRESS("stressz-szint", "Check-in sheet", MetricDomain.MIND),
    CHECKIN_ENERGY("energia-szint", "Check-in sheet", MetricDomain.MIND),
    GYM_WORKLOAD("gym-terhelésérzet", "Set debrief a workoutban", MetricDomain.TRAIN),
    GYM_JOINT_PAIN("ízületi fájdalom", "Set debrief a workoutban", MetricDomain.TRAIN),
    CHECKIN_BODY("testérzet", "Check-in sheet", MetricDomain.BODY),
    CHECKIN_MENTAL("mentális állapot", "Check-in sheet", MetricDomain.MIND),
    BEDTIME_HOUR("lefekvés ideje", "Alvás-napló", MetricDomain.SLEEP, MetricValueKind.CLOCK_HOUR),
    WAKEUP_HOUR("ébredés ideje", "Alvás-napló", MetricDomain.SLEEP, MetricValueKind.CLOCK_HOUR),
    SLEEP_AWAKENINGS("éjszakai ébredések", "Alvás-napló", MetricDomain.SLEEP),
    DAILY_PROTEIN_G("napi fehérje", "Étkezés-napló", MetricDomain.FUEL),
    MEAL_SCORE("étkezés-pontszám", "Étkezés-pontozó", MetricDomain.FUEL),
    MEDICATION_DOSE_MG("Gyógyszer-dózis", "Gyógyszer-napló", MetricDomain.FUEL),
    HABITS_DONE("kész szokások", "Szokás-követő", MetricDomain.MIND),
    RITUAL_CLOSED("esti lezárás", "Esti lezárás rituálé", MetricDomain.MIND, MetricValueKind.BINARY),
    DAILY_XP("napi XP", "Szokás XP", MetricDomain.MIND),
    SOCIAL_MENTIONS("társas említések", "People-említések (kurált névlista)", MetricDomain.MIND),
    RUN_HR_RECOVERY_S("pulzus-visszaállás", "Futás-napló (pulzus-visszaállás)", MetricDomain.TRAIN),
    WEEKEND("hétvége", "naptár (származtatott)", MetricDomain.OTHER, MetricValueKind.BINARY),
    ACWR("akut:krónikus terhelés", "származtatott: sport + gym terhelésből", MetricDomain.TRAIN),
    TRAINING_MONOTONY("edzés-monotónia", "származtatott: a napi terhelés szórásából", MetricDomain.TRAIN),
    BEDTIME_VARIABILITY("lefekvés-szórás", "származtatott: a lefekvési időkből", MetricDomain.SLEEP),
    SHOULDER_STRAIN("váll-terhelés", "Sport-napló (shoulder strain csúcs)", MetricDomain.TRAIN),
    WEIGHT_TREND_PCT_WK("súlytrend %/hét", "származtatott: 7 napos súly-regresszió", MetricDomain.BODY),
    COMBINED_LOAD_MIN("kombinált terhelés", "származtatott: sport-perc + gym perc-ekvivalens", MetricDomain.TRAIN),
    TEXT_MOOD("hangulat (szöveg)", "Napló- és hála-bejegyzések (LLM-jel)", MetricDomain.MIND),
    TEXT_ENERGY("energia (szöveg)", "Napló- és hála-bejegyzések (LLM-jel)", MetricDomain.MIND),
    TEXT_STRESS("feszültség (szöveg)", "Napló- és hála-bejegyzések (LLM-jel)", MetricDomain.MIND),
    /** bd mezo-dqzm: NEM korrelálható — a „társas nap" kérdésre a {@link #SOCIAL_MENTIONS} felel. */
    TEXT_SOCIAL_CONTACT("társas nap (szöveg)", "Napló- és hála-bejegyzések (LLM-jel)", MetricDomain.MIND,
            MetricValueKind.BINARY, false),
    DAILY_CARBS_G("napi szénhidrát", "Étkezés-napló", MetricDomain.FUEL),
    DAILY_FAT_G("napi zsír", "Étkezés-napló", MetricDomain.FUEL),
    DAILY_SUGAR_G("napi cukor", "Étkezés-napló (címke-pillanatképek)", MetricDomain.FUEL),
    DAILY_SALT_G("napi só", "Étkezés-napló (címke-pillanatképek)", MetricDomain.FUEL),
    DAILY_FIBER_G("napi rost", "Étkezés-napló (címke-pillanatképek)", MetricDomain.FUEL),
    // Check-in 2.0 (mezo-ck2, spec §3.8): a nap megválaszolt slotjainak átlaga (NULL = nem
    // válaszolt, sosem számít) — kivéve CHECKIN_PAIN, ami a nap csúcs-intenzitása, „Nem" = 0.
    CHECKIN_MOOD("hangulat", "Check-in sheet", MetricDomain.MIND),
    CHECKIN_RESTED("kipihentség", "Check-in sheet (reggel)", MetricDomain.SLEEP),
    CHECKIN_SORENESS("izomláz", "Check-in sheet", MetricDomain.BODY),
    CHECKIN_PAIN("fájdalom (napi csúcs)", "Check-in sheet (fájdalom-lépés)", MetricDomain.BODY),
    CHECKIN_MOTIVATION("motiváció", "Check-in sheet", MetricDomain.MIND),
    CHECKIN_HUNGER("éhség", "Check-in sheet", MetricDomain.FUEL),
    CHECKIN_CRAVING("sóvárgás", "Check-in sheet", MetricDomain.FUEL),
    CHECKIN_DIGESTION("emésztés", "Check-in sheet", MetricDomain.FUEL),
    CHECKIN_CONNECTION("kapcsolódás", "Check-in sheet (este)", MetricDomain.MIND),
    CHECKIN_DAY("a nap mérlege", "Check-in sheet (este)", MetricDomain.MIND),
    // Check-in 2.0 follow-up B (mezo-ck2, spec §3.8/§3.4b): az app lezárt napjainak pontszáma
    // (a DayEvaluationEngine alapja — csak a mai nap előtti napok, pontszám nélküli nap = nincs
    // adat), és a nap NOVA-besorolt kalóriájából a NOVA 4 (ultrafeldolgozott) százaléka.
    DAY_SCORE("napi pontszám (app)", "Napértékelés (lezárt napok)", MetricDomain.MIND),
    NOVA4_KCAL_PCT("ultrafeldolgozott arány", "Étkezés-napló (NOVA-besorolás)", MetricDomain.FUEL),
    // mezo-r36n9.321: the watch (Apple Health daily aggregates, daily_metric) and the day capacity join the search.
    // A missing or zero reading is no data (a day the watch was off), never a real 0.
    STEPS("lépésszám", "Óra (Apple Health)", MetricDomain.BODY),
    RESTING_HR("nyugalmi pulzus", "Óra (Apple Health)", MetricDomain.BODY),
    ACTIVE_KCAL("aktív energia", "Óra (Apple Health)", MetricDomain.TRAIN),
    EXERCISE_MIN("mozgásperc", "Óra (Apple Health)", MetricDomain.TRAIN),
    HRV_MS("szívritmus-változékonyság", "Óra (Apple Health)", MetricDomain.BODY),
    DAY_CAPACITY_LOAD("a nap telítettsége", "Napi kapacitás (igény ÷ teherbírás)", MetricDomain.MIND);

    private final String labelHu;
    private final String sourceHu;
    private final MetricDomain domain;
    private final MetricValueKind valueKind;
    private final boolean correlatable;

    MetricKey(String labelHu, String sourceHu, MetricDomain domain) {
        this(labelHu, sourceHu, domain, MetricValueKind.NUMBER);
    }

    MetricKey(String labelHu, String sourceHu, MetricDomain domain, MetricValueKind valueKind) {
        this(labelHu, sourceHu, domain, valueKind, true);
    }

    MetricKey(String labelHu, String sourceHu, MetricDomain domain, MetricValueKind valueKind,
            boolean correlatable) {
        this.labelHu = labelHu;
        this.sourceHu = sourceHu;
        this.domain = domain;
        this.valueKind = valueKind;
        this.correlatable = correlatable;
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
