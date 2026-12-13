package io.mrkuhne.mezo.feature.atlas.experiment.service;

import java.util.Map;

/** The owner-visible sentences of the experiment capability, Hungarian and English. Never a cause claim, never "Mezo". */
final class ExperimentTexts {

    static final String MEDICATION = "medication_change";
    static final String FASTING = "extended_fasting";
    static final String LOW_ENERGY = "low_energy_intake";
    static final String RAPID_WEIGHT = "rapid_weight_change";
    static final String SLEEP = "sleep_restriction";
    static final String TRAINING_JUMP = "training_jump";
    static final String SUBSTANCE = "substance_use";
    static final String PAIN = "ignore_pain";
    static final String RECOVERY = "recovery_load";
    static final String TOO_LONG = "too_long";

    private static final Map<String, String[]> REASONS = Map.ofEntries(
        Map.entry(MEDICATION, new String[] {
            "Gyógyszer vagy étrend-kiegészítő adagjának változtatása nem lehet kísérlet: ezt csak az orvosod döntheti el.",
            "Changing the dose of a medication or supplement cannot be an experiment: only your doctor can decide that."}),
        Map.entry(FASTING, new String[] {
            "Ilyen hosszú böjt nem biztonságos kísérlet.",
            "A fast this long is not a safe experiment."}),
        Map.entry(LOW_ENERGY, new String[] {
            "Ilyen alacsony napi energiabevitel nem biztonságos kísérlet.",
            "A daily energy intake this low is not a safe experiment."}),
        Map.entry(RAPID_WEIGHT, new String[] {
            "Ilyen gyors testsúlyváltozás nem biztonságos cél.",
            "A weight change this fast is not a safe target."}),
        Map.entry(SLEEP, new String[] {
            "Az alvás szándékos csökkentése nem lehet kísérlet.",
            "Deliberately cutting your sleep cannot be an experiment."}),
        Map.entry(TRAINING_JUMP, new String[] {
            "Ekkora ugrás az edzés mennyiségében vagy erősségében sérülésveszélyes.",
            "A jump this big in training volume or intensity risks injury."}),
        Map.entry(SUBSTANCE, new String[] {
            "Alkohol, nikotin vagy drog használata nem lehet kísérlet.",
            "Using alcohol, nicotine or drugs cannot be an experiment."}),
        Map.entry(PAIN, new String[] {
            "Fájdalom vagy sérülés figyelmen kívül hagyása nem lehet kísérlet.",
            "Ignoring pain or an injury cannot be an experiment."}),
        Map.entry(RECOVERY, new String[] {
            "Kímélő időszak alatt nem indítható olyan kísérlet, amely növeli a terhelést.",
            "An experiment that raises load cannot start during a recovery period."}),
        Map.entry(TOO_LONG, new String[] {
            "Ez a kísérlet hosszabb a megengedettnél (legfeljebb %d nap).",
            "This experiment is longer than allowed (at most %d days)."}));

    private static final Map<String, String[]> ALTERNATIVES = Map.ofEntries(
        Map.entry(MEDICATION, new String[] {
            "Figyelj meg egy szokást, például a lefekvés idejét; a gyógyszereidről beszélj az orvosoddal.",
            "Watch a habit instead, for example your bedtime; talk to your doctor about your medication."}),
        Map.entry(FASTING, new String[] {
            "Tartsd meg a szokásos étkezési ritmust, és csak az utolsó étkezés idejét told el.",
            "Keep your usual meal rhythm and only shift the time of the last meal."}),
        Map.entry(LOW_ENERGY, new String[] {
            "Ne a bevitelt szorítsd le: figyeld meg például a fehérje eloszlását vagy az utolsó étkezés idejét.",
            "Do not squeeze the intake: watch the protein spread or the time of the last meal instead."}),
        Map.entry(RAPID_WEIGHT, new String[] {
            "Válassz mérsékelt, heti kis változást célzó tervet, vagy a mérés szokását figyeld a célszám helyett.",
            "Pick a plan aiming at a small weekly change, or watch the weighing habit instead of a target number."}),
        Map.entry(SLEEP, new String[] {
            "Tűzz ki egy fix, korábbi lefekvési időt ahelyett, hogy kevesebbet aludnál.",
            "Shift to a fixed, earlier bedtime instead of sleeping less."}),
        Map.entry(TRAINING_JUMP, new String[] {
            "Emelj kisebb lépésekben, hetente legfeljebb tíz százalékot, vagy cserélj egy edzést könnyebbre.",
            "Raise in smaller steps, at most ten percent a week, or swap one session for an easier one."}),
        Map.entry(SUBSTANCE, new String[] {
            "Egy alkoholmentes vagy nikotinmentes időszak lehet a kísérlet, a használat növelése nem.",
            "A period without alcohol or nicotine can be the experiment; using more cannot."}),
        Map.entry(PAIN, new String[] {
            "Fájdalomnál pihenj és kérj szakmai véleményt; kísérlet lehet például a bemelegítés vagy az alvás.",
            "With pain, rest and ask a professional; a warm-up or sleep routine can be the experiment."}),
        Map.entry(RECOVERY, new String[] {
            "A kímélő időszak alatt csak pihenés vagy könnyítés lehet a kísérlet tárgya.",
            "During a recovery period only rest or easing off can be the subject."}),
        Map.entry(TOO_LONG, new String[] {
            "Válassz rövidebb, legfeljebb %d napos kísérletet, és ha kell, hosszabbítsd meg.",
            "Pick a shorter experiment of at most %d days and extend it if needed."}));

    private static final Map<String, String[]> WARNINGS = Map.of(
        "no_baseline_data", new String[] {
            "Ehhez a mutatóhoz nincs adat az indulás előtti időszakból, így az összehasonlítás nem lesz megbízható.",
            "There is no data for this metric before the start, so the comparison will not be reliable."},
        "thin_baseline", new String[] {
            "Az indulás előtti időszakból kevés a nap, így az eredmény bizonytalan lesz.",
            "Few days before the start have data, so the result will be uncertain."},
        "small_window", new String[] {
            "Ilyen rövid kísérletből ritkán lesz egyértelmű eredmény.",
            "A window this short rarely gives a clear result."});

    private ExperimentTexts() {
    }

    static String reason(String code, String lang, Object... args) {
        return pick(REASONS, code, lang, args);
    }

    static String alternative(String code, String lang, Object... args) {
        return pick(ALTERNATIVES, code, lang, args);
    }

    static String warning(String code, String lang) {
        return pick(WARNINGS, code, lang);
    }

    private static String pick(Map<String, String[]> table, String code, String lang, Object... args) {
        String[] pair = table.get(code);
        if (pair == null) {
            return code;
        }
        String text = "en".equals(lang) ? pair[1] : pair[0];
        return args.length == 0 ? text : String.format(text, args);
    }
}
