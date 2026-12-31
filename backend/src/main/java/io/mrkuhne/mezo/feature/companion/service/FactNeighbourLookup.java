package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.companion.service.MemoryDecisionEngine.Neighbour;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * Atlas 2.2 (mezo-r36n9.485.6): the neighbours of each extracted candidate among the owner's live facts and pending
 * proposals — lexical stem overlap always, cosine when the embedding call works. One {@code embedDocuments} batch per
 * turn (the candidates plus the {@link #MAX_POOL} lexically closest / newest pool texts), compared in memory: no vector
 * read from the database, so nothing touches a transaction. Fail-open: an embedding failure leaves exact + lexical
 * (cosine NaN), never an error and never a lost candidate.
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class FactNeighbourLookup {

    /**
     * At most this many pool texts are embedded with the candidates (B4, mezo-r36n9.485.23: 60 let a paraphrase of an
     * older fact slip past the novelty guard once the owner knew more than 60 texts). Beyond it the result is
     * {@link Result#truncated()} and the caller treats it like an embedding outage for auto-learning.
     */
    static final int MAX_POOL = 400;
    /** One {@code embedDocuments} call carries at most this many texts (the providers' batch ceiling is 100). */
    static final int EMBED_CHUNK = 100;
    /** Neighbours kept per candidate, best score first. */
    static final int TOP = 3;

    private static final Pattern NUMBER = Pattern.compile("\\d+(?:[.,]\\d+)?");
    private static final Set<String> NEGATIONS = Set.of("nem", "sem", "soha", "semmi", "sosem", "többé",
            "abbahagytam", "abbahagyta", "leszoktam", "felhagytam", "not", "never", "no", "nothing", "anymore",
            "stopped", "quit", "without");

    /** Numbers written out: only for {@link #saidDiffers}. Bare „hét” is left out (it also means week), „egy” / "one" too. */
    private static final Pattern NUMBER_WORD = Pattern.compile("(?:(kettő|két|három|négy|öt|hat|nyolc|kilenc|tíz"
            + "|tizenegy|tizenkettő|tizenkét|húsz|harminc)(?:kor|szor|szer|ször|ig|től|tól|re|ra)?|(hét)(?:kor|szer)"
            + "|(twice|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|twenty|thirty))");
    private static final Map<String, String> NUMBER_WORDS = Map.ofEntries(Map.entry("két", "2"),
            Map.entry("kettő", "2"), Map.entry("három", "3"), Map.entry("négy", "4"), Map.entry("öt", "5"),
            Map.entry("hat", "6"), Map.entry("hét", "7"), Map.entry("nyolc", "8"), Map.entry("kilenc", "9"),
            Map.entry("tíz", "10"), Map.entry("tizenegy", "11"), Map.entry("tizenkettő", "12"),
            Map.entry("tizenkét", "12"), Map.entry("húsz", "20"), Map.entry("harminc", "30"), Map.entry("twice", "2"),
            Map.entry("two", "2"), Map.entry("three", "3"), Map.entry("four", "4"), Map.entry("five", "5"),
            Map.entry("six", "6"), Map.entry("seven", "7"), Map.entry("eight", "8"), Map.entry("nine", "9"),
            Map.entry("ten", "10"), Map.entry("eleven", "11"), Map.entry("twelve", "12"), Map.entry("twenty", "20"),
            Map.entry("thirty", "30"));

    private final EmbeddingPort embeddingPort;
    private final LlmCallContextHolder llmCallContextHolder;

    /**
     * One text a candidate may relate to: a live fact or a pending proposal of the same owner — or, kind
     * {@code BLOCKED}, a text the owner turned down (a rejected proposal, a muted fact, a forget without a vector):
     * it only guards novelty, it never drives an action.
     */
    public record PoolEntry(Neighbour.Kind kind, UUID id, String category, String text) {
    }

    /**
     * Per candidate (same order as asked) its best {@link #TOP} engine neighbours (live / pending) plus its single
     * best BLOCKED one; {@code vectors} false = outage; {@code truncated} = the pool was larger than {@link #MAX_POOL},
     * so some texts were never compared.
     */
    public record Result(List<List<Neighbour>> neighbours, boolean vectors, boolean truncated) {
        public Result(List<List<Neighbour>> neighbours, boolean vectors) {
            this(neighbours, vectors, false);
        }
    }

    public Result lookup(UUID userId, List<String> candidates, List<PoolEntry> pool) {
        if (candidates.isEmpty() || pool.isEmpty()) {
            return new Result(candidates.stream().map(c -> List.<Neighbour>of()).toList(), true);
        }
        boolean truncated = pool.size() > MAX_POOL;
        List<PoolEntry> kept = pool;
        if (truncated) {
            // the engine's own entries first, then the lexically closest; the BLOCKED overflow is what gets dropped
            kept = pool.stream()
                    .sorted(Comparator.comparingInt((PoolEntry p) -> p.kind() == Neighbour.Kind.BLOCKED ? 1 : 0)
                            .thenComparing(Comparator.comparingDouble((PoolEntry p) -> candidates.stream()
                                    .mapToDouble(c -> lexical(c, p.text())).max().orElse(0)).reversed()))
                    .limit(MAX_POOL)
                    .toList();
        }
        float[][] vectors = embed(userId, candidates, kept);
        List<List<Neighbour>> out = new ArrayList<>();
        for (int c = 0; c < candidates.size(); c++) {
            List<Neighbour> found = new ArrayList<>();
            for (int p = 0; p < kept.size(); p++) {
                PoolEntry entry = kept.get(p);
                double cosine = vectors == null ? Double.NaN : dot(vectors[c], vectors[candidates.size() + p]);
                double lexical = lexical(candidates.get(c), entry.text());
                found.add(new Neighbour(entry.kind(), entry.id(), entry.category(), cosine, lexical,
                        conflictCue(candidates.get(c), entry.text())));
            }
            found.sort(Comparator.comparingDouble(Neighbour::score).reversed());
            List<Neighbour> best = new ArrayList<>(found.stream().filter(n -> n.kind() != Neighbour.Kind.BLOCKED)
                    .limit(TOP).toList());
            found.stream().filter(n -> n.kind() == Neighbour.Kind.BLOCKED).findFirst().ifPresent(best::add);
            best.sort(Comparator.comparingDouble(Neighbour::score).reversed());
            out.add(List.copyOf(best));
        }
        return new Result(out, vectors != null, truncated);
    }

    private float[][] embed(UUID userId, List<String> candidates, List<PoolEntry> pool) {
        List<String> texts = new ArrayList<>(candidates);
        pool.forEach(p -> texts.add(p.text()));
        try {
            List<float[]> vectors = new ArrayList<>(texts.size());
            for (int from = 0; from < texts.size(); from += EMBED_CHUNK) {
                List<String> chunk = texts.subList(from, Math.min(from + EMBED_CHUNK, texts.size()));
                List<float[]> part = llmCallContextHolder.runWith(
                        LlmCallContext.of(AiFeature.MEMORY_EMBEDDING, "neighbour_check"),
                        () -> embeddingPort.embedDocuments(chunk));
                if (part == null || part.size() != chunk.size()) {
                    log.warn("Decision-engine neighbour embedding returned {} vectors for {} texts (user {}) — exact "
                            + "+ lexical only", part == null ? 0 : part.size(), chunk.size(), userId);
                    return null; // one bad chunk fails the whole turn closed: a partial pool proves nothing
                }
                vectors.addAll(part);
            }
            return vectors.toArray(new float[0][]);
        } catch (RuntimeException e) {
            log.warn("Decision-engine neighbour embedding failed for user {} — exact + lexical only", userId, e);
            return null;
        }
    }

    /** Shared word stems over the smaller stem set (0 when either side has fewer than two stems). */
    static double lexical(String a, String b) {
        Set<String> sa = FactExtractionService.stems(a);
        Set<String> sb = FactExtractionService.stems(b);
        int min = Math.min(sa.size(), sb.size());
        if (min < 2) {
            return 0;
        }
        Set<String> shared = new HashSet<>(sa);
        shared.retainAll(sb);
        return shared.size() / (double) min;
    }

    /**
     * Whether a strong embedding match between {@code a} and {@code b} would hide a real difference: their numbers
     * differ („3-szor” / „5-ször”), or one is negated and the other is not („eszem húst” / „már nem eszem húst”).
     */
    public static boolean conflictCue(String a, String b) {
        return !numbers(a).equals(numbers(b)) || negated(a) != negated(b);
    }

    /**
     * Atlas 4.5: {@link #conflictCue} that also reads numbers written out („hatkor” = 6, "twice" = 2), for the forget
     * veto's guard. The decision engine keeps the plain cue: a wider one would change it without a switch.
     */
    public static boolean saidDiffers(String a, String b) {
        return !allNumbers(a).equals(allNumbers(b)) || negated(a) != negated(b);
    }

    /** Whether exactly one of the two texts is negated. */
    static boolean negationDiffers(String a, String b) {
        return negated(a) != negated(b);
    }

    private static Set<String> allNumbers(String text) {
        Set<String> found = numbers(text);
        for (String word : text.toLowerCase(Locale.ROOT).split("[^\\p{L}]+")) {
            Matcher m = NUMBER_WORD.matcher(word);
            if (m.matches()) {
                found.add(NUMBER_WORDS.get(m.group(1) != null ? m.group(1) : m.group(2) != null ? m.group(2) : m.group(3)));
            }
        }
        return found;
    }

    private static Set<String> numbers(String text) {
        Set<String> found = new HashSet<>();
        Matcher m = NUMBER.matcher(text);
        while (m.find()) {
            found.add(m.group().replace(',', '.'));
        }
        return found;
    }

    private static boolean negated(String text) {
        String lower = text.toLowerCase(Locale.ROOT);
        if (lower.contains("n't") || lower.contains("n’t")) {
            return true;
        }
        for (String word : lower.split("[^\\p{L}]+")) {
            if (NEGATIONS.contains(word)) {
                return true;
            }
        }
        return false;
    }

    static double dot(float[] a, float[] b) {
        double sum = 0;
        for (int i = 0; i < Math.min(a.length, b.length); i++) {
            sum += (double) a[i] * b[i];
        }
        return sum;
    }
}
