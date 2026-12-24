package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.companion.llm.FakeEmbeddingAdapter;
import java.util.List;
import java.util.Set;
import java.util.TreeSet;
import java.util.concurrent.ConcurrentSkipListSet;

/**
 * Atlas 4.5 (mezo-r36n9.485.22): the embedder of the real-similarity rows — every text gets the vector the production
 * model gave it ({@link AtlasVectorFixture}). A text without a recorded vector is noted ({@link #missing()}) and gets
 * the fake adapter's; the row then fails and names the recorder, so a changed scenario can never quietly measure noise.
 */
final class AtlasRecordedEmbedding implements EmbeddingPort {

    private final AtlasVectorFixture fixture = AtlasVectorFixture.load();
    private final FakeEmbeddingAdapter fake;
    private final Set<String> missing = new ConcurrentSkipListSet<>();

    AtlasRecordedEmbedding(FakeEmbeddingAdapter fake) {
        this.fake = fake;
    }

    @Override
    public List<float[]> embedDocuments(List<String> texts) {
        return texts.stream().map(this::vector).toList();
    }

    @Override
    public float[] embedQuery(String text) {
        return vector(text);
    }

    Set<String> missing() {
        return new TreeSet<>(missing);
    }

    private float[] vector(String text) {
        float[] recorded = fixture.get(text);
        if (recorded != null) {
            return recorded;
        }
        missing.add(text);
        return fake.embedDocuments(List.of(text)).getFirst();
    }
}
