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

    /** The owner (team member) → topic fallback when the model gives none. */
    private static final Map<String, String> OWNER_TOPIC = Map.of(
            "szunya", "alvas", "mocor", "edzes", "falat", "etkezes", "deru", "egeszseg", "mezo", "egyeb");

    /** Hungarian relation nouns in the nominative with the 1st-person possessive (folded). As the sentence's first
     *  word they make the sentence about that person; with any suffix they still mark it relationship-sensitive. */
    private static final Set<String> HU_RELATIONS = Set.of("felesegem", "ferjem", "parom", "baratom", "baratnom",
            "anyam", "anyukam", "edesanyam", "apam", "apukam", "edesapam", "fiam", "lanyom", "gyerekem", "gyerekeim",
            "testverem", "ocsem", "batyam", "hugom", "noverem", "kollegam", "fonokom", "nagymamam", "nagyapam",
            "szuleim", "szomszedom");
    private static final Set<String> EN_RELATIONS = Set.of("wife", "husband", "partner", "boyfriend", "girlfriend",
            "mother", "mom", "mum", "father", "dad", "son", "daughter", "kid", "kids", "child", "children", "brother",
            "sister", "friend", "colleague", "boss", "grandma", "grandmother", "grandpa", "grandfather", "parents",
            "neighbour", "neighbor");
    /** Special-category word stems (folded prefixes): religion, politics, sexuality. */
    private static final List<String> SPECIAL_STEMS = List.of("vallas", "templom", "imadkoz", "politik", "szexual",
            "religio", "church", "pray", "politic", "sexual");

    private static final int MAX_YEARS_BACK = 20;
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

    static Verdict judge(ExtractedFact f, String userContent, LocalDate today) {
        String subject = label(f.subject(), SELF);
        if (!SELF.equals(subject)) {
            return Verdict.drop("subject");
        }
        if (!ASSERTED.equals(label(f.modality(), ASSERTED))) {
            return Verdict.drop("modality");
        }
        String duration = DURATIONS.contains(label(f.duration(), DURABLE)) ? label(f.duration(), DURABLE) : DURABLE;
        if (EVENT.equals(duration)) {
            return Verdict.drop("event");
        }
        String quote = f.quote() == null || f.quote().isBlank() ? null : f.quote().trim();
        if (startsWithRelative(quote) || startsWithRelative(f.fact())) {
            return Verdict.drop("third-party");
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
        String model = label(f.sensitivity(), NONE);
        int rank = Math.max(0, SENSITIVITY_RANK.indexOf(model));
        if ("health".equals(f.category()) || "deru".equals(f.owner())) {
            rank = Math.max(rank, SENSITIVITY_RANK.indexOf(HEALTH));
        }
        String text = (f.fact() == null ? "" : f.fact()) + " " + (quote == null ? "" : quote);
        List<String> words = words(text);
        if (mentionsRelative(words)) {
            rank = Math.max(rank, SENSITIVITY_RANK.indexOf(RELATIONSHIP));
        }
        if (words.stream().anyMatch(w -> SPECIAL_STEMS.stream().anyMatch(w::startsWith))) {
            rank = Math.max(rank, SENSITIVITY_RANK.indexOf(SPECIAL));
        }
        return SENSITIVITY_RANK.get(rank);
    }

    /** "a feleségem …", "anyám …", "my wife …": the sentence is about that person, not the user. */
    static boolean startsWithRelative(String text) {
        List<String> words = words(text);
        int i = !words.isEmpty() && (words.get(0).equals("a") || words.get(0).equals("az")) ? 1 : 0;
        if (words.size() > i && HU_RELATIONS.contains(words.get(i))) {
            return true;
        }
        return words.size() > 1 && (words.get(0).equals("my") || words.get(0).equals("our"))
                && EN_RELATIONS.contains(words.get(1));
    }

    private static boolean mentionsRelative(List<String> words) {
        for (int i = 0; i < words.size(); i++) {
            String w = words.get(i);
            if (HU_RELATIONS.stream().anyMatch(w::startsWith)) {
                return true;
            }
            if ((w.equals("my") || w.equals("our")) && i + 1 < words.size() && EN_RELATIONS.contains(words.get(i + 1))) {
                return true;
            }
        }
        return false;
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

    private static List<String> words(String text) {
        if (text == null) {
            return List.of();
        }
        return Arrays.stream(TextFold.fold(text).split("[^\\p{L}\\p{N}]+")).filter(w -> !w.isEmpty()).toList();
    }

    private static String label(String value, String fallback) {
        return value == null || value.isBlank() ? fallback : value.trim().toLowerCase(Locale.ROOT);
    }
}
