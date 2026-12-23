package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.regex.Pattern;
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
    /** A quarrel, a separation, a loss, money or drink between people: closed even in a sentence about his health. */
    private static final List<String> CONFLICT_STARTS = List.of("veszeked", "osszevesz", "szakit", "szerelm", "randi",
            "hazassag", "megcsal", "feltekeny", "parkapcsol", "eljegyz", "eskuvo", "kibekul", "valas$", "valasa",
            "valasuk", "valik$", "valofel", "elval", "exem", "exet$", "ex$", "kulonkolt", "kulonel", "elkolt", "elhagy",
            "elmenekul", "kidob", "kirug", "szereto", "reszeg", "ittas", "italoz", "meghal", "halal",
            "elhuny", "gyasz", "temet", "kolcson", "tartoz", "hazud", "harag", "duhos", "serteget", "bantalm", "bantja$",
            "megver", "megut", "quarrel", "breakup", "marriage", "dating$", "divorc", "jealous", "relationship", "wedding",
            "engaged$", "died$", "dead$", "death", "funeral", "grie", "debt", "lied$", "angry", "upset", "hate", "drunk", "affair", "cheat", "abus", "argue", "arguing",
            "argument", "fight", "shout");
    /** The same in several words, where the single word is an everyday one („left over”, „another shelf”). */
    private static final List<String> CONFLICT_PHRASES = List.of("left him", "left her", "left us", "left them", "left me",
            "leave him", "leave her", "leave us", "leave them", "leave me", "leaves him", "leaves her", "leaving him",
            "leaving her", "leaving us", "leaving me", "wants to leave", "moved out", "moving out", "another man",
            "another woman", "masik ferfi", "masik ferfit", "masik ferfival", "masik no", "masik not", "masik novel",
            "mas ferfi", "mas ferfival", "mas novel", "sokat iszik", "drinks too much", "drinks a lot", "drinking again");
    /** Words that tell how things stand between people: a sentence with one of them is never {@link #plainKin}. */
    private static final List<String> TENSION_STARTS = java.util.stream.Stream.concat(CONFLICT_STARTS.stream(),
            java.util.stream.Stream.of("volt$", "kulon", "egyedul", "nelkul", "penz", "bant", "nem$", "sem$", "soha",
                    "ritkan", "mar$", "alig", "former", "owe", "money", "lie$", "alone", "without", "apart$", "separate",
                    "szomoru", "magany", "nehez", "aggod", "lelki", "sad$", "lonely", "worried", "hard$", "not$", "never",
                    "hardly", "rarely", "anymore", "t$")).toList();
    /** What a sentence that only places a relative says: where they live or work, a thing done together. */
    private static final List<String> PLAIN_STARTS = List.of("lakik$", "laknak$",
            "dolgozik$", "tanul$", "szulet", "turaz", "kirandul", "setal", "edz", "futnak$",
            "fut$", "usz", "bicikl", "jatsz", "tarsasjatek", "ebedel", "vacsoraz", "foz$", "foznek$", "lives$", "live$",
            "works$", "studies$", "birthday", "born$", "helped$", "helps$", "hike", "walks$", "swims$",
            "runs$", "trains$", "plays$", "cooks$");
    /** „él”, „élnek” with its accent: folded it is the prefix of „el akar költözni”. */
    private static final Pattern LIVES = Pattern.compile("(?iu)(?<!\\p{L})él(?:nek)?(?!\\p{L})");
    /** Possessive forms the relation nouns do not build („apa” → „apja”); the learning gate's list stays as it is. */
    private static final List<String> KIN_STARTS = List.of("apja", "apjuk", "anyja", "anyjuk", "occse");
    private static final Pattern COUNTED = Pattern.compile(
            "\\d|\\b(ket|ketto|harom|negy|ot|egy|one|two|three|four|five)\\b");
    private static final List<String> HAS = List.of("van$", "vannak$", "has$", "have$", "had$");
    private static final int PLAIN_WORDS = 16;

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
        return StructuredFactGate.mentionsRelative(words) || startsAny(words, KIN_STARTS)
                || startsAny(words, RELATIONSHIP_STARTS)
                || relationshipPhrase(words)
                || RELATIONSHIP.equals(StructuredFactGate.floor(text));
    }

    /**
     * The text tells nothing about how things stand between people: „A testvére Győrben lakik”, "Has two kids". Every
     * sentence with a relative must say one of a closed list of plain things, and no sentence a word of tension,
     * absence, loss or a heavy heart; anything else stays a relationship memory. A text with no relative (its label
     * came from the user's own sentence: „a feleségemmel túrázom” kept as „Hétvégente túrázik”) must be plain whole.
     */
    static boolean plainKin(String text) {
        List<String> sentences = Arrays.stream(text.split("(?<=[.!?…;])\\s+|\\n+"))
                .filter(sentence -> !words(sentence).isEmpty()).toList();
        if (sentences.isEmpty() || sentences.stream().map(Sensitivity::words)
                .anyMatch(s -> startsAny(s, TENSION_STARTS) || hasPhrase(s, CONFLICT_PHRASES) || relationshipPhrase(s))) {
            return false;
        }
        List<String> kin = sentences.stream().filter(sentence -> namesKin(words(sentence))).toList();
        return (kin.isEmpty() ? sentences : kin).stream().allMatch(Sensitivity::plain);
    }

    private static boolean plain(String sentence) {
        List<String> words = words(sentence);
        boolean counted = startsAny(words, HAS) && COUNTED.matcher(String.join(" ", words)).find();
        return words.size() <= PLAIN_WORDS
                && (counted || startsAny(words, PLAIN_STARTS) || hasPhrase(words, List.of("came over"))
                        || LIVES.matcher(sentence).find());
    }

    /**
     * A health sentence that also tells how things stand between people („a veszekedések miatt altatót szed”), by its
     * words or its stored label: it needs both areas open. „A lánya mogyoróallergiás” does not.
     */
    static boolean alsoRelationship(String label, String text) {
        List<String> words = words(text);
        boolean conflict = startsAny(words, CONFLICT_STARTS) || hasPhrase(words, CONFLICT_PHRASES)
                || relationshipPhrase(words);
        return conflict && namesRelationship(text) || RELATIONSHIP.equals(label) && (conflict || !namesKin(words));
    }

    /** The text names a relative or the family and has no word about how things stand between them. */
    static boolean calmKin(String text) {
        List<String> words = words(text);
        return namesKin(words) && !startsAny(words, TENSION_STARTS) && !hasPhrase(words, CONFLICT_PHRASES)
                && !relationshipPhrase(words);
    }

    private static boolean namesKin(List<String> words) {
        return StructuredFactGate.mentionsRelative(words) || startsAny(words, KIN_STARTS)
                || startsAny(words, List.of("csalad", "family"));
    }

    private static boolean relationshipPhrase(List<String> words) {
        return hasPhrase(words, RELATIONSHIP_PHRASES);
    }

    /** Whether the words of {@code text} show what the stored label says; if not, nobody knows which part it means. */
    static boolean shows(String label, String text) {
        return switch (label) {
            case "special" -> !subjects(text).isEmpty() || SPECIAL.equals(StructuredFactGate.floor(text));
            case "relationship" -> namesRelationship(text);
            case "health" -> namesHealth(text);
            default -> true;
        };
    }

    static boolean namesHealth(String text) {
        return HEALTH.equals(StructuredFactGate.floor(text)) || startsAny(words(text), HEALTH_STARTS);
    }

    static boolean hasPhrase(List<String> words, List<String> phrases) {
        String joined = " " + String.join(" ", words) + " ";
        return phrases.stream().anyMatch(phrase -> joined.contains(" " + phrase + " "));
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
