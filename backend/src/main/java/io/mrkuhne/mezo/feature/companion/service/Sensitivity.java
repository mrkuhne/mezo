package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;

/**
 * Atlas 4.2 (mezo-r36n9.485.13): how sensitive a memory is, from its words. The floor under every stored label: a
 * label may be stricter, never milder, and a memory without one is judged by its words alone — never taken as „none”.
 * Built on {@link StructuredFactGate}'s lists (which also decide what may be learned, so they are not widened here).
 * Over-matching keeps a memory out of an unrelated answer; the question that names the area still gets it.
 */
public final class Sensitivity {

    public static final String NONE = StructuredFactGate.NONE;
    public static final String RELATIONSHIP = StructuredFactGate.RELATIONSHIP;
    public static final String HEALTH = StructuredFactGate.HEALTH;
    public static final String SPECIAL = StructuredFactGate.SPECIAL;

    /** The subjects a {@code special} memory can be about, by folded word starts ({@code $} = the whole word). */
    private static final Map<String, List<String>> SPECIAL_SUBJECTS = new LinkedHashMap<>();

    static {
        SPECIAL_SUBJECTS.put("belief", List.of("vallas", "templom", "imadkoz", "imat$", "isten", "hivo$",
                "hivok$", "hitem$", "hited$", "hite$", "hitet$", "hitben$", "hitu$", "hitrol$", "gyulekezet", "mise$",
                "misere$", "misen$", "biblia", "reformatus", "protestans", "katolik", "evangelik", "zsido", "muszlim",
                "iszlam", "buddhis", "ateist", "kereszten", "gyon$", "gyonas", "gyontam", "lelkipasztor", "religio",
                "church", "pray", "god$", "bible", "faith", "mosque", "synagog", "christian", "catholic", "muslim",
                "islam", "jewish", "jew$", "atheis", "agnosti", "worship"));
        SPECIAL_SUBJECTS.put("politics", List.of("politik", "politic", "szavaz", "valasztas", "partra$", "partba$",
                "partot$", "kormany$", "kormanyt$", "kormanyrol", "ellenzek", "parlament", "tuntet", "voted$", "vote$",
                "voting$", "voter", "election", "parliament", "government", "protest$", "protests$", "protested$", "conservativ", "socialis",
                "liberalis"));
        SPECIAL_SUBJECTS.put("intimacy", List.of("szexual", "szex$", "szexu", "szexel", "szexet$", "libido",
                "homoszex", "biszex", "leszbi", "transznem", "intimitas", "intim$", "intimebb$", "potenc", "merevedes",
                "orgazm", "sexual", "sex$", "gay$", "lesbian", "bisexual", "queer", "transgender",
                "intimacy", "erection", "orgasm"));
    }

    /** Relationship words the learning gate does not know: conflicts, love life, family life. */
    private static final List<String> RELATIONSHIP_STARTS = List.of("veszeked", "osszevesz", "szakit", "szerelm",
            "randi", "hazassag", "megcsal", "feltekeny", "parkapcsol", "csalad", "eljegyz", "eskuvo", "kibekul",
            "quarrel", "breakup", "marriage", "married", "marry", "dating$", "divorc", "jealous", "relationship", "family",
            "wedding", "engaged$", "girlfriend", "boyfriend", "spouse", "roommate", "laktars");
    private static final List<String> RELATIONSHIP_PHRASES = List.of("broke up", "break up", "in love", "argued with",
            "argument with", "fight with", "fell out with", "nem beszelunk egymassal", "haragban vagyok");
    /** Health words the learning gate leaves out because they are only daily complaints there. */
    private static final List<String> HEALTH_STARTS = List.of("betegseg", "ongyilk", "suicid", "addict", "alkoholis",
            "fuggoseg", "ideggyog", "pszichiat", "epilep", "adhd", "autis", "bulimi", "anorexi", "veteles", "vetelt$",
            "miscarr", "infertil", "meddo", "torott$", "fracture", "sprain", "ficam", "porckorong", "herniat",
            "gyulladas", "inflamm", "tabletta", "antidepress", "mentalis");

    private Sensitivity() {
    }

    /** The sensitivity the words of {@code text} show at least. */
    public static String floor(String text) {
        if (text == null || text.isBlank()) {
            return NONE;
        }
        List<String> words = words(text);
        if (!subjects(text).isEmpty()) {
            return SPECIAL;
        }
        String known = StructuredFactGate.floor(text);
        if (NONE.equals(known) || RELATIONSHIP.equals(known)) {
            if (startsAny(words, HEALTH_STARTS)) {
                return HEALTH;
            }
        }
        if (NONE.equals(known) && namesRelationship(text)) {
            return RELATIONSHIP;
        }
        return known;
    }

    /** The label raised by the words; an unknown or missing label is the words' verdict alone. */
    public static String of(String label, String text) {
        String floor = floor(text);
        return known(label) ? StructuredFactGate.stricter(label, floor) : floor;
    }

    static boolean known(String label) {
        return label != null && StructuredFactGate.SENSITIVITY_RANK.contains(label);
    }

    /** The special subjects {@code text} names: {@code belief · politics · intimacy}. */
    public static Set<String> subjects(String text) {
        List<String> words = words(text);
        return SPECIAL_SUBJECTS.entrySet().stream().filter(subject -> startsAny(words, subject.getValue()))
                .map(Map.Entry::getKey).collect(Collectors.toCollection(LinkedHashSet::new));
    }

    /** A relation, a separation, love or family life is named. */
    static boolean namesRelationship(String text) {
        List<String> words = words(text);
        String joined = " " + String.join(" ", words) + " ";
        return StructuredFactGate.mentionsRelative(words) || startsAny(words, RELATIONSHIP_STARTS)
                || RELATIONSHIP_PHRASES.stream().anyMatch(phrase -> joined.contains(" " + phrase + " "))
                || RELATIONSHIP.equals(StructuredFactGate.floor(text));
    }

    static boolean namesHealth(String text) {
        return HEALTH.equals(StructuredFactGate.floor(text)) || startsAny(words(text), HEALTH_STARTS);
    }

    static boolean startsAny(List<String> words, List<String> starts) {
        return words.stream().anyMatch(word -> starts.stream().anyMatch(start -> start.endsWith("$")
                ? word.equals(start.substring(0, start.length() - 1)) : word.startsWith(start)));
    }

    static List<String> words(String text) {
        return text == null ? List.of()
                : Arrays.stream(ToolText.fold(text).split("[^\\p{L}\\p{N}]+")).filter(word -> !word.isEmpty()).toList();
    }
}
