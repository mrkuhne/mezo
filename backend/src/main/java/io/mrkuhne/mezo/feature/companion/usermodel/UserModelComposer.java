package io.mrkuhne.mezo.feature.companion.usermodel;

import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties.UserModelBudget;
import io.mrkuhne.mezo.feature.companion.service.FactNeighbourLookup;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModel.Line;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModel.Origin;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModel.Placement;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModel.Section;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModel.SourceRef;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * Atlas 3.1 (mezo-r36n9.485.9): the pure rules of the picture — duplicates out, sections, rank, budget, rendering. No
 * model call, no database: the same inputs always give the same lines in the same order.
 */
public final class UserModelComposer {

    /** A fact with fewer content words (four letters or more) than this is never judged contained: two shared words
     *  prove nothing. */
    static final int MIN_WORDS = 3;
    /** A content word is a word of at least this many letters; shorter ones must match exactly. */
    private static final int CONTENT = 4;
    /** A sibling-block line is read clause by clause; a fact may span at most this many neighbouring clauses. */
    private static final int MAX_CLAUSES = 3;
    /** Share of the clauses' content words the fact must say back — the two must be about the same thing. */
    static final double SAME_THING = 0.7;
    /** Two forms of one word share at least this long a start… */
    private static final int SHARED_START = 3;
    /** …and differ in endings no longer than this („eszem” / „eszik”, "eats" / "eat", „dolgozom” / „dolgozik”). */
    private static final int ENDING = 2;

    private UserModelComposer() {
    }

    /**
     * One current, prompt-enabled fact, already in rank order (strongest first).
     *
     * @param temporary it carries an end date that has not passed
     * @param keep an observation the user confirmed or pinned — never trimmed
     */
    public record FactInput(UUID id, String category, String label, String text, String suffix, Origin origin,
            boolean temporary, boolean keep) {
    }

    /** One line a sibling block already carries (the personal background, the character dossier). */
    /**
     * A line a sibling block renders. {@code own}: the user's own text (the „Rólam” text, the baseline he filled in) —
     * only such a line may stand in for something he said; a derived line (the learned profile) may stand in for an
     * observation only. The dossier's lines never stand in for a fact.
     */
    public record BlockLine(Section section, String text, SourceRef source, boolean own) {
        public BlockLine(Section section, String text, SourceRef source) {
            this(section, text, source, true);
        }
    }

    public static UserModel compose(List<FactInput> rankedFacts, List<BlockLine> blockLines, UserModelBudget budget) {
        List<List<SourceRef>> blockSources = new ArrayList<>();
        List<List<String>> blockClauses = new ArrayList<>();
        for (BlockLine line : blockLines) {
            blockSources.add(new ArrayList<>(List.of(line.source())));
            blockClauses.add(clauses(line.text()));
        }

        // 1. duplicates out: a fact repeated word for word, and a fact a sibling block's line already says
        Map<String, Integer> seen = new HashMap<>();
        List<FactInput> kept = new ArrayList<>();
        List<List<SourceRef>> keptSources = new ArrayList<>();
        int dropped = 0;
        for (FactInput fact : rankedFacts) {
            SourceRef own = new SourceRef(SourceRef.FACT, fact.id().toString());
            String key = normalise(fact.text());
            Integer twin = seen.get(key);
            if (twin != null) {
                keptSources.get(twin).add(own);
                // the surviving line is the stronger claim: what he said (or what holds now) over an observation
                if (section(kept.get(twin)) == Section.OBSERVED && section(fact) != Section.OBSERVED) {
                    kept.set(twin, fact);
                }
                dropped++;
                continue;
            }
            // a pinned or confirmed fact is never dropped for a sibling line
            int carrier = fact.keep() ? -1 : carrier(fact, blockLines, blockClauses);
            if (carrier >= 0) {
                blockSources.get(carrier).add(own);
                dropped++;
                continue;
            }
            seen.put(key, kept.size());
            kept.add(fact);
            keptSources.add(new ArrayList<>(List.of(own)));
        }

        // 2. the compact picture: everything temporary and everything he said; the strongest observations up to the
        //    count, then trimmed from the weakest while the picture is over its budget
        Set<UUID> compact = new HashSet<>();
        List<FactInput> trimmable = new ArrayList<>();
        int chars = 0;
        int observations = 0;
        for (FactInput fact : kept) {
            boolean observed = section(fact) == Section.OBSERVED;
            if (observed && !fact.keep() && observations >= budget.observations()) {
                continue;
            }
            if (observed) {
                observations++;
                if (!fact.keep()) {
                    trimmable.add(fact);
                }
            }
            compact.add(fact.id());
            chars += rendered(fact).length();
        }
        for (int i = trimmable.size() - 1; i >= 0 && chars > budget.compactChars(); i--) {
            compact.remove(trimmable.get(i).id());
            chars -= rendered(trimmable.get(i)).length();
        }

        // 3. the lines, in prompt order: now, said, observed, then what did not fit, then the sibling blocks
        List<Line> lines = new ArrayList<>();
        for (Section section : List.of(Section.NOW, Section.SAID, Section.OBSERVED)) {
            for (int i = 0; i < kept.size(); i++) {
                FactInput fact = kept.get(i);
                if (section(fact) == section && compact.contains(fact.id())) {
                    lines.add(line(fact, keptSources.get(i), Placement.COMPACT));
                }
            }
        }
        for (int i = 0; i < kept.size(); i++) {
            if (!compact.contains(kept.get(i).id())) {
                lines.add(line(kept.get(i), keptSources.get(i), Placement.RESERVE));
            }
        }
        for (int i = 0; i < blockLines.size(); i++) {
            BlockLine block = blockLines.get(i);
            lines.add(new Line(block.section(), block.section() == Section.CHARACTER ? Origin.INFERRED : Origin.PROFILE,
                    null, "", block.text(), "", List.copyOf(blockSources.get(i)), null, Placement.OWN_BLOCK));
        }
        return new UserModel(List.copyOf(lines), dropped);
    }

    /** The compact fact part under its three section titles — "" when the picture has no fact. */
    public static String renderCompact(UserModel model) {
        StringBuilder block = new StringBuilder();
        appendSection(block, model, Section.NOW, "[Most zajlik — átmeneti, a megadott napig érvényes]\n");
        appendSection(block, model, Section.SAID, "[Amit elmondott — a saját szavai]\n");
        appendSection(block, model, Section.OBSERVED,
                "[Megfigyelések — a kísérő észrevételei az adataiból, nem a saját szavai; a legerősebbek]\n");
        return block.toString();
    }

    /** The reserve lines of {@code domains}, strongest first, within {@code maxChars}. */
    public static List<Line> detail(UserModel model, Set<String> domains, int maxChars) {
        List<Line> chosen = new ArrayList<>();
        int chars = 0;
        for (Line line : model.reserve()) {
            if (!domains.contains(line.domain())) {
                continue;
            }
            int size = line.rendered().length();
            if (chars + size > maxChars) {
                break;
            }
            chosen.add(line);
            chars += size;
        }
        return chosen;
    }

    private static void appendSection(StringBuilder block, UserModel model, Section section, String title) {
        List<Line> lines = model.compactFacts().stream().filter(l -> l.section() == section).toList();
        if (lines.isEmpty()) {
            return;
        }
        block.append(title);
        lines.forEach(line -> block.append(line.rendered()));
    }

    /** A fact line outside the compact picture. */
    public static Line reserved(FactInput fact) {
        return line(fact, List.of(new SourceRef(SourceRef.FACT, fact.id().toString())), Placement.RESERVE);
    }

    static Section section(FactInput fact) {
        if (fact.temporary()) {
            return Section.NOW;
        }
        return fact.origin() == Origin.OBSERVED || fact.origin() == Origin.INFERRED ? Section.OBSERVED : Section.SAID;
    }

    private static Line line(FactInput fact, List<SourceRef> sources, Placement placement) {
        return new Line(section(fact), fact.origin(), fact.category(), fact.label(), fact.text(), fact.suffix(),
                List.copyOf(sources), fact.id(), placement);
    }

    private static String rendered(FactInput fact) {
        return "- " + (fact.label().isEmpty() ? "" : "(" + fact.label() + ") ") + fact.text() + fact.suffix() + "\n";
    }

    /**
     * The first sibling-block line that already says what {@code fact} says, or -1. Strict on purpose — the fact is
     * dropped from the prompt, so the two must say the same thing, not merely share words:
     * <ul>
     *   <li>the line is read clause by clause (comma, semicolon, colon, dash, bracket); the fact is compared with one
     *       clause or up to {@link #MAX_CLAUSES} neighbouring ones — „…otthonról dolgozom, a többi napon az
     *       irodában” does not say „csütörtökön az irodában dolgozik”;</li>
     *   <li>every word of the fact is there, in the fact's order: content words in the same or another form (the
     *       block is written in the first person, the fact in the third), short words exactly (a number word, a
     *       negation);</li>
     *   <li>the fact says back at least {@link #SAME_THING} of those clauses' content words;</li>
     *   <li>no number or negation differs.</li>
     * </ul>
     * Only a {@code PROFILE} line can carry a fact, and something he said only a line of his own text.
     */
    private static int carrier(FactInput fact, List<BlockLine> blockLines, List<List<String>> blockClauses) {
        List<String> words = words(fact.text());
        if (words.stream().filter(word -> word.length() >= CONTENT).count() < MIN_WORDS) {
            return -1;
        }
        boolean observed = section(fact) == Section.OBSERVED;
        for (int i = 0; i < blockLines.size(); i++) {
            BlockLine line = blockLines.get(i);
            if (line.section() != Section.PROFILE || !(line.own() || observed)) {
                continue;
            }
            if (says(blockClauses.get(i), fact.text(), words)) {
                return i;
            }
        }
        return -1;
    }

    /** Whether up to {@link #MAX_CLAUSES} neighbouring clauses of one line say the same thing as {@code text}. */
    private static boolean says(List<String> clauses, String text, List<String> words) {
        for (int from = 0; from < clauses.size(); from++) {
            for (int to = from + 1; to <= Math.min(clauses.size(), from + MAX_CLAUSES); to++) {
                String run = String.join(", ", clauses.subList(from, to));
                if (sameThing(words, words(run)) && !FactNeighbourLookup.conflictCue(text, run)) {
                    return true;
                }
            }
        }
        return false;
    }

    /**
     * Atlas 4.1: whether one of {@code lines} already says what {@code text} says — the same strict clause and
     * word-order rule a fact of the picture is dropped by. A text of fewer than {@link #MIN_WORDS} content words is
     * never judged: too little to compare.
     */
    public static boolean alreadySaid(String text, List<String> lines) {
        List<String> words = words(text);
        return words.stream().filter(word -> word.length() >= CONTENT).count() >= MIN_WORDS
                && lines.stream().anyMatch(line -> says(clauses(line), text, words));
    }

    /**
     * {@link #alreadySaid} for what is known about a person ({@code lines}, often without a subject: „Szereti a
     * tengert”): only a text that names them as its subject counts — „Zalánnal úszni járok” is about the user.
     */
    public static boolean alreadySaidOf(String person, String text, List<String> lines) {
        List<String> told = words(text);
        return words(person).stream().filter(told::contains).findFirst()
                .map(name -> alreadySaid(text, lines.stream()
                        .map(line -> words(line).contains(name) ? line : name + " " + line).toList()))
                .orElse(false);
    }

    /** Every word of the fact, in order, in {@code run} — and the fact says back most of the run's content words. */
    static boolean sameThing(List<String> fact, List<String> run) {
        int at = 0;
        for (String word : fact) {
            while (at < run.size() && !sameWord(word, run.get(at))) {
                at++;
            }
            if (at == run.size()) {
                return false;
            }
            at++;
        }
        List<String> content = run.stream().filter(word -> word.length() >= CONTENT).distinct().toList();
        long said = content.stream()
                .filter(word -> fact.stream().anyMatch(own -> sameWord(own, word) || sameWord(word, own))).count();
        return !content.isEmpty() && said / (double) content.size() >= SAME_THING;
    }

    /** The clauses of a sentence, as written. */
    static List<String> clauses(String text) {
        List<String> clauses = new ArrayList<>();
        for (String clause : text.split("[,;:()\\u2013\\u2014]")) {
            if (!clause.isBlank()) {
                clauses.add(clause.strip());
            }
        }
        return clauses;
    }

    /** Lower-cased words of two letters or more. */
    static List<String> words(String text) {
        List<String> words = new ArrayList<>();
        for (String word : text.toLowerCase(Locale.ROOT).split("[^\\p{L}\\p{N}]+")) {
            if (word.length() >= 2) {
                words.add(word);
            }
        }
        return words;
    }

    /** The same word, or — for a content word — two forms of it: a shared start and short endings on both. */
    static boolean sameWord(String word, String candidate) {
        if (word.equals(candidate)) {
            return true;
        }
        if (word.length() < CONTENT) {
            return false;
        }
        int shared = 0;
        while (shared < word.length() && shared < candidate.length() && word.charAt(shared) == candidate.charAt(shared)) {
            shared++;
        }
        return shared >= SHARED_START && word.length() - shared <= ENDING && candidate.length() - shared <= ENDING;
    }

    static String normalise(String text) {
        return text.toLowerCase(Locale.ROOT).replaceAll("[^\\p{L}\\p{N}]+", " ").strip();
    }
}
