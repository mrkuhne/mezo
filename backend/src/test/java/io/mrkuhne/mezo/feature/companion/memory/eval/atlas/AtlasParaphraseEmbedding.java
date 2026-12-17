package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import io.mrkuhne.mezo.feature.companion.llm.FakeEmbeddingAdapter;
import java.util.List;
import java.util.Random;

/**
 * Atlas 1.3 (mezo-r36n9.485.3): the deterministic suite's stand-in for a semantic embedding model. The fake adapter
 * maps distinct texts to near-orthogonal vectors, so it can never call two sentences paraphrases; here a text naming an
 * anchor of a scenario's paraphrase group (a fact with {@code paraphraseOf} and the fact it restates) gets that group's
 * vector plus a small text-specific tilt — cosine about 0.9 to every other text of the group, about 0 to the rest. Every
 * other text is the fake adapter's vector, unchanged. The real threshold is tuned on paid eval run 2, not here.
 */
final class AtlasParaphraseEmbedding implements EmbeddingPort {

    private static final double TILT = 0.3;

    private final AtlasScriptBook book;
    private final FakeEmbeddingAdapter fake;

    AtlasParaphraseEmbedding(AtlasScriptBook book, FakeEmbeddingAdapter fake) {
        this.book = book;
        this.fake = fake;
    }

    @Override
    public List<float[]> embedDocuments(List<String> texts) {
        return texts.stream().map(t -> vector(t, false)).toList();
    }

    @Override
    public float[] embedQuery(String text) {
        return vector(text, true);
    }

    private float[] vector(String text, boolean query) {
        int group = book.paraphraseGroup(text);
        if (group < 0) {
            return query ? fake.embedQuery(text) : fake.embedDocuments(List.of(text)).getFirst();
        }
        float[] base = gaussian(new Random(0x5EED_0000L + group));
        float[] tilt = gaussian(new Random(text.hashCode()));
        float[] v = new float[DIMENSIONS];
        for (int i = 0; i < DIMENSIONS; i++) {
            v[i] = (float) (base[i] + TILT * tilt[i]);
        }
        return normalize(v);
    }

    private static float[] gaussian(Random random) {
        float[] v = new float[DIMENSIONS];
        for (int i = 0; i < DIMENSIONS; i++) {
            v[i] = (float) random.nextGaussian();
        }
        return normalize(v);
    }

    private static float[] normalize(float[] v) {
        double sum = 0;
        for (float x : v) {
            sum += (double) x * x;
        }
        double norm = Math.sqrt(sum);
        float[] out = new float[v.length];
        for (int i = 0; i < v.length; i++) {
            out[i] = (float) (v[i] / norm);
        }
        return out;
    }
}
