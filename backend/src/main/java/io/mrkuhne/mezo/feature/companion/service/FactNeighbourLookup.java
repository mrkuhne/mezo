package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.companion.service.MemoryDecisionEngine.Neighbour;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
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

    /** At most this many pool texts are embedded with the candidates. */
    static final int MAX_POOL = 60;
    /** Neighbours kept per candidate, best score first. */
    static final int TOP = 3;

    private static final Pattern NUMBER = Pattern.compile("\\d+(?:[.,]\\d+)?");
    private static final Set<String> NEGATIONS = Set.of("nem", "sem", "soha", "semmi", "sosem", "többé",
            "abbahagytam", "abbahagyta", "leszoktam", "felhagytam", "not", "never", "no", "nothing", "anymore",
            "stopped", "quit", "without");

    private final EmbeddingPort embeddingPort;

    /** One text a candidate may relate to: a live fact or a pending proposal of the same owner. */
    public record PoolEntry(Neighbour.Kind kind, UUID id, String category, String text) {
    }

    /** Per candidate (same order as asked) its best {@link #TOP} neighbours; {@code vectors} false = outage. */
    public record Result(List<List<Neighbour>> neighbours, boolean vectors) {
    }

    public Result lookup(UUID userId, List<String> candidates, List<PoolEntry> pool) {
        if (candidates.isEmpty() || pool.isEmpty()) {
            return new Result(candidates.stream().map(c -> List.<Neighbour>of()).toList(), true);
        }
        List<PoolEntry> kept = pool.stream()
                .sorted(Comparator.comparingDouble((PoolEntry p) -> candidates.stream()
                        .mapToDouble(c -> lexical(c, p.text())).max().orElse(0)).reversed())
                .limit(MAX_POOL)
                .toList();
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
            out.add(List.copyOf(found.subList(0, Math.min(TOP, found.size()))));
        }
        return new Result(out, vectors != null);
    }

    private float[][] embed(UUID userId, List<String> candidates, List<PoolEntry> pool) {
        List<String> texts = new ArrayList<>(candidates);
        pool.forEach(p -> texts.add(p.text()));
        try {
            List<float[]> vectors = embeddingPort.embedDocuments(texts);
            if (vectors == null || vectors.size() != texts.size()) {
                log.warn("Decision-engine neighbour embedding returned {} vectors for {} texts (user {}) — exact + "
                        + "lexical only", vectors == null ? 0 : vectors.size(), texts.size(), userId);
                return null;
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

    private static double dot(float[] a, float[] b) {
        double sum = 0;
        for (int i = 0; i < Math.min(a.length, b.length); i++) {
            sum += (double) a[i] * b[i];
        }
        return sum;
    }
}
