package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.entity.FactOwner;
import io.mrkuhne.mezo.feature.companion.service.FactExtractionService.ExtractedFact;
import io.mrkuhne.mezo.techcore.text.TextFold;
import java.time.LocalDate;
import java.time.format.DateTimeParseException;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/**
 * Atlas 2.1 (mezo-r36n9.485.5, switch {@code structured-extraction}): code decides what a structured extraction may
 * become. The model only labels; this gate drops what is not the user's own lasting claim (someone else's, a
 * hypothetical, a quote, a question, an instruction, a one-off event, a temporary state with no end), verifies the
 * quote against the user's words (an unverified one makes the fact {@code inferred}), bounds the dates, and RAISES the
 * sensitivity from the category and word lists — it never lowers what the model said. Pure: no I/O.
 */
final class StructuredFactGate {

    static final String SELF = "self";
    static final String ASSERTED = "asserted";
    static final String EXPLICIT = "explicit";
    static final String INFERRED = "inferred";
    static final String DURABLE = "durable";
    static final String TEMPORARY = "temporary";
    static final String EVENT = "event";
    static final String NONE = "none";
    static final String RELATIONSHIP = "relationship";
    static final String HEALTH = "health";
    static final String SPECIAL = "special";

    static final Set<String> TOPICS =
            Set.of("edzes", "etkezes", "alvas", "egeszseg", "kapcsolatok", "munka", "szabadido", "egyeb");
    static final Set<String> CONFIDENCES = Set.of("high", "medium", "low");
    static final Set<String> DURATIONS = Set.of(DURABLE, TEMPORARY, EVENT);
    /** Ranked: a later entry outranks an earlier one when the model and the code disagree. */
    static final List<String> SENSITIVITY_RANK = List.of(NONE, RELATIONSHIP, HEALTH, SPECIAL);

    /** The stricter of two sensitivities ({@code null} or unknown ranks lowest; both missing stays {@code null}). */
    static String stricter(String a, String b) {
        if (a == null || b == null) {
            return a == null ? b : a;
        }
        return SENSITIVITY_RANK.indexOf(b) > SENSITIVITY_RANK.indexOf(a) ? b : a;
    }

    /** The owner (team member) → topic fallback when the model gives none. */
    private static final Map<String, String> OWNER_TOPIC = Map.of(
            "szunya", "alvas", "mocor", "edzes", "falat", "etkezes", "deru", "egeszseg", "mezo", "egyeb");

    /** Hungarian relation nouns (folded base forms). Every possessive form („feleségem”, „nagymamája”, „barátaim”) is
     *  generated from them; a form also matches with a case ending from {@link #HU_CASES} („feleségemmel”,
     *  „anyámnak”) — never with an arbitrary tail, so „paradicsom”, „születtem”, „kedvesen” are not relatives. */
    private static final List<String> HU_RELATION_NOUNS = List.of("feleseg", "ferj", "par", "barat", "baratno",
            "anya", "anyu", "anyuka", "edesanya", "apa", "apu", "apuka", "edesapa", "fi", "lany", "gyerek", "testver",
            "ocs", "baty", "hug", "nover", "kolleg", "kollegano", "fonok", "nagymama", "nagypapa", "nagyapa", "nagyi",
            "szul", "szulo", "szomszed", "unokatestver", "unoka", "nagynen", "nagybaty", "anyos", "apos", "sogor",
            "sogorno", "menyasszony", "volegeny", "kedves");
    private static final List<String> HU_POSSESSIVE = List.of("m", "d", "ja", "je", "a", "e", "am", "em", "om", "ad",
            "ed", "od", "aim", "eim", "im", "ai", "ei", "i", "jaim", "jai", "nk", "unk", "ank", "enk", "ink", "uk",
            "juk", "tok", "atok", "etek", "itek");
    /** Folded case endings a possessive form may carry; „-val/-vel” also assimilated (feleségem+mel, anyád+dal). */
    private static final Set<String> HU_CASES = Set.of("t", "at", "et", "ot", "nak", "nek", "val", "vel", "ra", "re",
            "rol", "tol", "hoz", "hez", "nal", "nel", "ba", "be", "ban", "ben", "bol", "ert", "kent", "ig", "ul");
    /** Possessive-looking everyday words: „para” (anxiety), „apad” (recedes), „fiúk” (boys), „parad…”. */
    private static final Set<String> HU_NOT_RELATIVES = Set.of("para", "parad", "apad", "fiuk");
    /** The first-person forms: these, opening a sentence, make it about that person („a feleségem vegetáriánus”). */
    private static final Set<String> HU_MY = possessives(List.of("m", "am", "em", "om", "aim", "eim", "im", "jaim"));
    /** Every possessive form — marks a sentence relationship-sensitive and shows the fact kept who it is about. */
    private static final Set<String> HU_ANY = possessives(HU_POSSESSIVE);
    private static final Set<String> EN_RELATIONS = Set.of("wife", "husband", "partner", "boyfriend", "girlfriend",
            "mother", "mom", "mum", "father", "dad", "son", "daughter", "kid", "kids", "child", "children", "brother",
            "sister", "friend", "friends", "colleague", "colleagues", "boss", "grandma", "grandmother", "grandpa",
            "grandfather", "parents", "neighbour", "neighbor", "cousin", "aunt", "uncle", "fiance", "fiancee");

    private static Set<String> possessives(List<String> endings) {
        Set<String> words = new java.util.HashSet<>();
        HU_RELATION_NOUNS.forEach(n -> endings.forEach(e -> words.add(n + e)));
        return Set.copyOf(words);
    }

    /** Special-category word stems (folded prefixes): religion, politics, sexuality. */
    private static final List<String> SPECIAL_STEMS = List.of("vallas", "templom", "imadkoz", "politik", "szexual",
            "religio", "church", "pray", "politic", "sexual");

    /**
     * Health word stems (folded prefixes, HU + EN; mezo-r36n9.485.23, B2): illnesses, diagnoses, medication, allergies
     * and intolerances, mental health, pregnancy, injuries, surgery. The model's category and sensitivity label are
     * not enough — „laktózérzékeny vagyok” filed under fuel must still never be learned without a yes. Over-matching
     * only turns an auto-learn into a proposal; everyday fitness words („beteg” alone, „fáj”, „szed”) are left out.
     */
    private static final List<String> HEALTH_STEMS = List.of("cukorbeteg", "diabet", "inzulin", "laktoz", "gluten",
            "koliaki", "celiac", "allergi", "allerg", "asztma", "asthma", "gyogyszer", "medicat", "antibiotik",
            "antibiotic", "altato", "fajdalomcsillapito", "painkiller", "depresszi", "depress", "szorong", "anxiet",
            "panik", "terapi", "therap", "pszichol", "pszichiat", "psychiatr", "vernyomas", "koleszterin",
            "cholesterol", "pajzsmirigy", "thyroid", "migren", "migraine", "serul", "injur", "mutet", "mutott",
            "operaci", "surger", "betegseg", "diagnoz", "diagnos", "terhes", "varandos", "pregnan", "daganat", "tumor",
            "cancer", "fertoz", "infect", "disease", "illness", "orvos", "doctor", "korhaz", "hospital", "kezeles");
    /** Multi-word health phrases, over the folded words joined by single spaces. */
    private static final List<String> HEALTH_PHRASES = List.of("sleeping pill", "panic attack", "blood pressure",
            "celiac", "coeliac");

    /**
     * Atlas 2.3 (mezo-r36n9.485.7): a separation is relationship-sensitive even with no relative named („válófélben
     * vagyok”, "going through a divorce") — the label the risk policy reads before it learns anything by itself.
     * Folded prefixes, with the lookalikes they would catch („válasz”, „elválaszt”) excluded.
     */
    private static final List<String> SEPARATION_STEMS = List.of("valofel", "valas", "elval", "divorc", "breakup");
    private static final List<String> SEPARATION_LOOKALIKES = List.of("valasz", "elvalaszt", "elvallal");
    private static final Set<String> SEPARATION_WORDS = Set.of("separated", "separation");

    private static final int MAX_YEARS_BACK = 100; // „1995 óta futok”, a birth year — older than that is noise
    private static final int MAX_YEARS_AHEAD = 2;
    private static final double QUOTE_STEM_SHARE = 0.6;

    private StructuredFactGate() {
    }

    /** The normalised, code-checked labels of a kept fact. */
    record StructuredFact(String explicitness, boolean quoteVerified, String quote, String duration,
                          LocalDate validFrom, LocalDate validTo, String sensitivity, String topic,
                          String confidence) {
    }

    /** {@code fact} when kept; {@code reason} (a short code) when dropped. */
    record Verdict(StructuredFact fact, String reason) {
        boolean kept() {
            return fact != null;
        }

        static Verdict drop(String reason) {
            return new Verdict(null, reason);
        }
    }

    /** Labels the model may send; anything else is malformed and read as the default, so the fact is not lost. */
    private static final Set<String> SUBJECTS = Set.of(SELF, "other", "unclear");

    static Verdict judge(ExtractedFact f, String userContent, LocalDate today) {
        String subject = known(SUBJECTS, f.subject(), SELF);
        if (!SELF.equals(subject)) {
            return Verdict.drop("subject");
        }
        if (!ASSERTED.equals(label(f.modality(), ASSERTED))) { // an unknown modality is not an assertion
            return Verdict.drop("modality");
        }
        String duration = DURATIONS.contains(label(f.duration(), DURABLE)) ? label(f.duration(), DURABLE) : DURABLE;
        if (EVENT.equals(duration)) {
            return Verdict.drop("event");
        }
        String quote = f.quote() == null || f.quote().isBlank() ? null : f.quote().trim();
        if (startsWithRelative(quote) && !mentionsRelative(words(f.fact()))) {
            return Verdict.drop("third-party"); // „a feleségem vegetáriánus” stored as „Vegetáriánus vagyok”
        }
        LocalDate validFrom = boundedDate(f.validFrom(), today);
        LocalDate validTo = boundedDate(f.validTo(), today);
        if (validFrom != null && validTo != null && validTo.isBefore(validFrom)) {
            validTo = null;
        }
        if (TEMPORARY.equals(duration) && validTo == null) {
            return Verdict.drop("temporary-without-end");
        }
        boolean verified = quote != null && quoteFound(quote, userContent);
        String explicitness = verified && EXPLICIT.equals(label(f.explicitness(), INFERRED)) ? EXPLICIT : INFERRED;
        String topic = TOPICS.contains(label(f.topic(), "")) ? label(f.topic(), "")
                : OWNER_TOPIC.getOrDefault(FactOwner.resolve(f.owner(), f.category()), "egyeb");
        String confidence = CONFIDENCES.contains(label(f.confidence(), "")) ? label(f.confidence(), "") : null;
        String sensitivity = sensitivity(f, quote);
        return new Verdict(new StructuredFact(explicitness, verified, quote, duration, validFrom, validTo, sensitivity,
                topic, confidence), null);
    }

    /** The highest of: the model's label, the category's (health), a relation word (relationship), a special word. */
    static String sensitivity(ExtractedFact f, String quote) {
        // Atlas 2.3 / B2: a missing or unknown label ("private", an object the tolerant parse dropped) is the
        // strictest — the risk policy must never read "no label" as none
        String model = label(f.sensitivity(), "");
        int rank = SENSITIVITY_RANK.contains(model) ? SENSITIVITY_RANK.indexOf(model) : SENSITIVITY_RANK.size() - 1;
        if ("health".equals(f.category()) || "deru".equals(FactOwner.resolve(f.owner(), f.category()))) {
            rank = Math.max(rank, SENSITIVITY_RANK.indexOf(HEALTH));
        }
        String text = (f.fact() == null ? "" : f.fact()) + " " + (quote == null ? "" : quote);
        List<String> words = words(text);
        if (mentionsRelative(words) || words.stream().anyMatch(StructuredFactGate::separation)) {
            rank = Math.max(rank, SENSITIVITY_RANK.indexOf(RELATIONSHIP));
        }
        if (mentionsHealth(words)) {
            rank = Math.max(rank, SENSITIVITY_RANK.indexOf(HEALTH));
        }
        if (words.stream().anyMatch(w -> SPECIAL_STEMS.stream().anyMatch(w::startsWith))) {
            rank = Math.max(rank, SENSITIVITY_RANK.indexOf(SPECIAL));
        }
        return SENSITIVITY_RANK.get(rank);
    }

    /**
     * Long, unambiguous health stems that Hungarian compounds carry INSIDE the word („térdsérülés”, „tejallergia”,
     * „lisztérzékeny”, „fejfájáscsillapító”) — matched anywhere in a word (final review, mezo-r36n9.485.23).
     */
    private static final List<String> HEALTH_INFIXES = List.of("allergi", "serules", "serult", "mutet", "betegseg",
            "erzekeny", "intoleran", "gyogyszer", "csillapito", "fertoz", "diagnoz", "depresszi", "szorong", "terapi",
            "lactose", "insulin");

    /** Atlas 4.2: what the word lists alone say about {@code text} — {@link #NONE} when they know nothing sensitive. */
    static String floor(String text) {
        List<String> words = words(text);
        return words.stream().anyMatch(w -> SPECIAL_STEMS.stream().anyMatch(w::startsWith)) ? SPECIAL
                : mentionsHealth(words) ? HEALTH
                : mentionsRelative(words) || words.stream().anyMatch(StructuredFactGate::separation) ? RELATIONSHIP
                : NONE;
    }

    private static boolean mentionsHealth(List<String> words) {
        if (words.stream().anyMatch(w -> HEALTH_STEMS.stream().anyMatch(w::startsWith)
                || HEALTH_INFIXES.stream().anyMatch(w::contains))) {
            return true;
        }
        String joined = " " + String.join(" ", words) + " ";
        return HEALTH_PHRASES.stream().anyMatch(p -> joined.contains(" " + p));
    }

    /**
     * "a feleségem …", "anyám …", "my wife …": the user's words are about that person. Only the bare possessive opens
     * such a sentence — „a feleségemmel futok” and "my wife and I …" are about the user too.
     */
    static boolean startsWithRelative(String text) {
        List<String> words = words(text);
        int i = !words.isEmpty() && (words.get(0).equals("a") || words.get(0).equals("az")) ? 1 : 0;
        if (words.size() > i && HU_MY.contains(words.get(i)) && !HU_NOT_RELATIVES.contains(words.get(i))) {
            return !alsoMe(words, i + 1, "es", "meg", "en");
        }
        return words.size() > 1 && (words.get(0).equals("my") || words.get(0).equals("our"))
                && EN_RELATIONS.contains(words.get(1)) && !alsoMe(words, 2, "and", "and", "i");
    }

    /** „… és én”, "… and I": the user is in the sentence too. */
    private static boolean alsoMe(List<String> words, int at, String and1, String and2, String me) {
        return words.size() > at + 1 && (words.get(at).equals(and1) || words.get(at).equals(and2))
                && (words.get(at + 1).equals(me) || words.get(at + 1).equals("me"));
    }

    /** Any relation word in any possessive form, with or without a case ending (HU), or any relation noun (EN). */
    static boolean mentionsRelative(List<String> words) {
        return words.stream().anyMatch(w -> isRelativeForm(w) || EN_RELATIONS.contains(w));
    }

    private static boolean isRelativeForm(String word) {
        if (HU_NOT_RELATIVES.contains(word)) {
            return false;
        }
        if (HU_ANY.contains(word)) {
            return true;
        }
        for (int len = word.length() - 1; len >= 3; len--) {
            String form = word.substring(0, len);
            String ending = word.substring(len);
            if (HU_ANY.contains(form) && !HU_NOT_RELATIVES.contains(form) && caseEnding(form, ending)) {
                return true;
            }
        }
        return false;
    }

    private static boolean caseEnding(String form, String ending) {
        return HU_CASES.contains(ending) || (ending.length() == 3 && ending.charAt(0) == form.charAt(form.length() - 1)
                && (ending.endsWith("al") || ending.endsWith("el")));
    }

    /** The quote appears in what the user said — accents, case and punctuation ignored, or (inflection) at least
     *  60 % of its word stems do. */
    static boolean quoteFound(String quote, String userContent) {
        String q = String.join(" ", words(quote));
        String said = String.join(" ", words(userContent));
        if (q.isEmpty()) {
            return false;
        }
        if (said.contains(q)) {
            return true;
        }
        Set<String> quoteStems = FactExtractionService.stems(q);
        if (quoteStems.isEmpty()) {
            return false;
        }
        Set<String> saidStems = FactExtractionService.stems(said);
        long hits = quoteStems.stream().filter(saidStems::contains).count();
        return (double) hits / quoteStems.size() >= QUOTE_STEM_SHARE;
    }

    private static LocalDate boundedDate(String iso, LocalDate today) {
        if (iso == null || iso.isBlank()) {
            return null;
        }
        try {
            LocalDate date = LocalDate.parse(iso.trim());
            return date.isBefore(today.minusYears(MAX_YEARS_BACK)) || date.isAfter(today.plusYears(MAX_YEARS_AHEAD))
                    ? null : date;
        } catch (DateTimeParseException e) {
            return null;
        }
    }

    private static boolean separation(String word) {
        return SEPARATION_WORDS.contains(word) || (SEPARATION_STEMS.stream().anyMatch(word::startsWith)
                && SEPARATION_LOOKALIKES.stream().noneMatch(word::startsWith));
    }

    private static List<String> words(String text) {
        if (text == null) {
            return List.of();
        }
        return Arrays.stream(TextFold.fold(text).split("[^\\p{L}\\p{N}]+")).filter(w -> !w.isEmpty()).toList();
    }

    private static String known(Set<String> allowed, String value, String fallback) {
        String label = label(value, fallback);
        return allowed.contains(label) ? label : fallback;
    }

    private static String label(String value, String fallback) {
        return value == null || value.isBlank() ? fallback : value.trim().toLowerCase(Locale.ROOT);
    }
}
