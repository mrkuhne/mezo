package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.companion.service.FactNeighbourLookup.PoolEntry;
import io.mrkuhne.mezo.feature.companion.service.FactNeighbourLookup.Result;
import io.mrkuhne.mezo.feature.companion.service.MemoryDecisionEngine.Neighbour;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;

/** Atlas memória B4 / B3 (mezo-r36n9.485.23): the neighbour lookup's pool cap, its visible truncation, BLOCKED kind. */
class FactNeighbourLookupTest {

    private static final UUID USER = UUID.randomUUID();

    /** Texts containing "ROK" share one vector (cosine 1), every other text its own near-orthogonal one. */
    private static final class Stub implements EmbeddingPort {
        final List<Integer> batches = new ArrayList<>();
        boolean fail;

        @Override public List<float[]> embedDocuments(List<String> texts) {
            if (fail) {
                throw new IllegalArgumentException("down");
            }
            batches.add(texts.size());
            return texts.stream().map(Stub::vector).toList();
        }

        @Override public float[] embedQuery(String text) {
            return vector(text);
        }

        private static float[] vector(String text) {
            float[] v = new float[DIMENSIONS];
            if (text.contains("ROK")) {
                v[0] = 1f;
            } else {
                v[1 + Math.floorMod(text.hashCode(), DIMENSIONS - 1)] = 1f;
            }
            return v;
        }
    }

    /** Pool entries with no word in common with each other or with the candidate (lexical 0). */
    private static List<PoolEntry> pool(int size, int rokonAt, Neighbour.Kind rokonKind) {
        List<PoolEntry> pool = new ArrayList<>();
        for (int i = 0; i < size; i++) {
            String text = i == rokonAt ? "Kedvenc ROK tény" : "Ismert tényszöveg" + Integer.toString(i, 36).repeat(2);
            pool.add(new PoolEntry(i == rokonAt ? rokonKind : Neighbour.Kind.LIVE, UUID.randomUUID(), "train", text));
        }
        return pool;
    }

    @Test
    void testLookup_shouldFindALexicallyUnrelatedParaphrase_beyondTheOldSixtyCap() {
        Stub embedding = new Stub();
        List<PoolEntry> pool = pool(80, 70, Neighbour.Kind.LIVE);

        Result result = new FactNeighbourLookup(embedding, new LlmCallContextHolder()).lookup(USER, List.of("Valami ROK mondat"), pool);

        assertThat(result.vectors()).isTrue();
        assertThat(result.truncated()).isFalse();
        assertThat(result.neighbours().getFirst()).first().satisfies(n -> {
            assertThat(n.id()).isEqualTo(pool.get(70).id());
            assertThat(n.cosine()).isGreaterThan(0.99);
        });
    }

    @Test
    void testLookup_shouldChunkTheEmbeddingCall_andStayWithinAProviderBatch() {
        Stub embedding = new Stub();

        new FactNeighbourLookup(embedding, new LlmCallContextHolder()).lookup(USER, List.of("Valami mondat"), pool(250, -1, Neighbour.Kind.LIVE));

        assertThat(embedding.batches).isNotEmpty().allSatisfy(size -> assertThat(size).isLessThanOrEqualTo(100));
        assertThat(embedding.batches.stream().mapToInt(Integer::intValue).sum()).isEqualTo(251);
    }

    @Test
    void testLookup_shouldReportTruncation_onlyWhenThePoolExceedsTheCap() {
        FactNeighbourLookup lookup = new FactNeighbourLookup(new Stub(), new LlmCallContextHolder());

        assertThat(lookup.lookup(USER, List.of("Valami mondat"), pool(FactNeighbourLookup.MAX_POOL, -1,
                Neighbour.Kind.LIVE)).truncated()).isFalse();
        Result over = lookup.lookup(USER, List.of("Valami mondat"), pool(FactNeighbourLookup.MAX_POOL + 1, -1,
                Neighbour.Kind.LIVE));
        assertThat(over.truncated()).isTrue();
        assertThat(over.vectors()).isTrue();
    }

    @Test
    void testLookup_shouldFailClosed_whenAnyChunkOfTheEmbeddingFails() {
        Stub embedding = new Stub();
        embedding.fail = true;

        Result result = new FactNeighbourLookup(embedding, new LlmCallContextHolder()).lookup(USER, List.of("Valami ROK mondat"),
                pool(150, 3, Neighbour.Kind.LIVE));

        assertThat(result.vectors()).isFalse();
    }

    @Test
    void testLookup_shouldKeepABlockedNeighbourBesideTheEngineNeighbours() {
        Stub embedding = new Stub();
        List<PoolEntry> pool = new ArrayList<>(pool(10, -1, Neighbour.Kind.LIVE));
        pool.add(new PoolEntry(Neighbour.Kind.BLOCKED, UUID.randomUUID(), "train", "Elvetett ROK tény"));

        Result result = new FactNeighbourLookup(embedding, new LlmCallContextHolder()).lookup(USER, List.of("Valami ROK mondat"), pool);

        List<Neighbour> found = result.neighbours().getFirst();
        assertThat(found).hasSizeLessThanOrEqualTo(FactNeighbourLookup.TOP + 1);
        assertThat(found).anySatisfy(n -> {
            assertThat(n.kind()).isEqualTo(Neighbour.Kind.BLOCKED);
            assertThat(n.cosine()).isGreaterThan(0.99);
        });
    }

    @Test
    void testLookup_shouldNotLetBlockedEntriesCrowdOutTheEngineNeighbours() {
        Stub embedding = new Stub();
        List<PoolEntry> pool = new ArrayList<>();
        for (int i = 0; i < 5; i++) {
            pool.add(new PoolEntry(Neighbour.Kind.BLOCKED, UUID.randomUUID(), "train", "Elvetett ROK tény " + i));
        }
        pool.add(new PoolEntry(Neighbour.Kind.LIVE, UUID.randomUUID(), "train", "Élő ismert tény"));

        Result result = new FactNeighbourLookup(embedding, new LlmCallContextHolder()).lookup(USER, List.of("Valami ROK mondat"), pool);

        assertThat(result.neighbours().getFirst()).filteredOn(n -> n.kind() == Neighbour.Kind.LIVE).hasSize(1);
        assertThat(result.neighbours().getFirst()).filteredOn(n -> n.kind() == Neighbour.Kind.BLOCKED)
                .hasSizeLessThanOrEqualTo(1);
    }

    @Test
    void testLookup_shouldKeepEngineEntriesFirst_whenBlockedEntriesOverflowTheCap() {
        Stub embedding = new Stub();
        List<PoolEntry> pool = new ArrayList<>();
        for (int i = 0; i < FactNeighbourLookup.MAX_POOL; i++) {
            pool.add(new PoolEntry(Neighbour.Kind.BLOCKED, UUID.randomUUID(), "train", "Elvetett ROK tény " + i));
        }
        PoolEntry live = new PoolEntry(Neighbour.Kind.LIVE, UUID.randomUUID(), "train", "Kedvenc ROK élő tény");
        pool.add(live);

        Result result = new FactNeighbourLookup(embedding, new LlmCallContextHolder()).lookup(USER, List.of("Valami ROK mondat"), pool);

        assertThat(result.truncated()).isTrue();
        assertThat(result.neighbours().getFirst()).anySatisfy(n -> assertThat(n.id()).isEqualTo(live.id()));
    }

    @Test
    void testSaidDiffers_shouldReadNumbersWrittenOut_andLeaveThePlainCueAlone() {
        assertThat(FactNeighbourLookup.saidDiffers("Hatkor kel", "Nyolckor kel")).isTrue();
        assertThat(FactNeighbourLookup.saidDiffers("Wakes up at six", "Wakes up at seven thirty")).isTrue();
        assertThat(FactNeighbourLookup.saidDiffers("Két kutyája van", "2 kutyája van")).isFalse();
        assertThat(FactNeighbourLookup.saidDiffers("Swims twice a week", "Swims two times a week")).isFalse();
        assertThat(FactNeighbourLookup.saidDiffers("A hét végén pihen", "Vasárnap pihen")).as("hét = week").isFalse();
        assertThat(FactNeighbourLookup.saidDiffers("Eszik húst", "Nem eszik húst")).isTrue();
        // the decision engine's cue is unchanged
        assertThat(FactNeighbourLookup.conflictCue("Hatkor kel", "Nyolckor kel")).isFalse();
    }
}
