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
    public record BlockLine(Section section, String text, SourceRef source) {
    }

    public static UserModel compose(List<FactInput> rankedFacts, List<BlockLine> blockLines, UserModelBudget budget) {
        List<List<SourceRef>> blockSources = new ArrayList<>();
        List<List<String>> blockWords = new ArrayList<>();
        for (BlockLine line : blockLines) {
            blockSources.add(new ArrayList<>(List.of(line.source())));
            blockWords.add(words(line.text()));
        }

        // 1. duplicates out: a fact repeated word for word, and a fact a sibling block's line already says
        Map<String, List<SourceRef>> seen = new HashMap<>();
        List<FactInput> kept = new ArrayList<>();
        List<List<SourceRef>> keptSources = new ArrayList<>();
        int dropped = 0;
        for (FactInput fact : rankedFacts) {
            SourceRef own = new SourceRef(SourceRef.FACT, fact.id().toString());
            String key = normalise(fact.text());
            List<SourceRef> twin = seen.get(key);
            if (twin != null) {
                twin.add(own);
                dropped++;
                continue;
            }
            int carrier = carrier(fact.text(), blockLines, blockWords);
            if (carrier >= 0) {
                blockSources.get(carrier).add(own);
                dropped++;
                continue;
            }
            List<SourceRef> sources = new ArrayList<>(List.of(own));
            seen.put(key, sources);
            kept.add(fact);
            keptSources.add(sources);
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
     * The first sibling-block line that already says everything {@code fact} says, or -1. Strict on purpose — the
     * fact is dropped from the prompt, so the line must carry EVERY word of it: content words in the same or another
     * form (the block is written in the first person, the fact in the third), short words exactly (a number word, a
     * negation), and no number or negation may differ. A fact that adds a single word stays.
     */
    private static int carrier(String fact, List<BlockLine> blockLines, List<List<String>> blockWords) {
        List<String> words = words(fact);
        if (words.stream().filter(word -> word.length() >= CONTENT).count() < MIN_WORDS) {
            return -1;
        }
        for (int i = 0; i < blockLines.size(); i++) {
            List<String> other = blockWords.get(i);
            if (words.stream().allMatch(word -> other.stream().anyMatch(candidate -> sameWord(word, candidate)))
                    && !FactNeighbourLookup.conflictCue(fact, blockLines.get(i).text())) {
                return i;
            }
        }
        return -1;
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
