package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.DataInputStream;
import java.io.DataOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Map;
import java.util.TreeMap;
import java.util.regex.Pattern;
import org.springframework.core.io.ClassPathResource;

/**
 * Atlas 4.5 (mezo-r36n9.485.22): the recorded vectors of the production embedder ({@code text-embedding-3-small}, 768
 * dimensions) for the suite's invented texts, so the free suite can replay real similarity. One record per text: the
 * first 8 bytes of its SHA-256, a scale, and one byte per dimension — a cosine read back differs from the original by
 * less than 0.002, far under the 0.01 steps the thresholds are chosen in. Written by {@link AtlasVectorRecorderIT}.
 */
final class AtlasVectorFixture {

    static final String RESOURCE = "eval/memory/atlas-v1/vectors-text-embedding-3-small-768.bin";
    private static final int DIMENSIONS = EmbeddingPort.DIMENSIONS;

    private final Map<Long, float[]> vectors;

    private AtlasVectorFixture(Map<Long, float[]> vectors) {
        this.vectors = vectors;
    }

    static AtlasVectorFixture load() {
        ClassPathResource resource = new ClassPathResource(RESOURCE);
        if (!resource.exists()) {
            return new AtlasVectorFixture(new TreeMap<>());
        }
        try (InputStream in = resource.getInputStream()) {
            return read(in.readAllBytes());
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    /** The unit vector recorded for {@code text}, or null. */
    float[] get(String text) {
        float[] found = vectors.get(key(text));
        return found == null ? null : found.clone();
    }

    void put(String text, float[] vector) {
        vectors.put(key(text), vector);
    }

    int size() {
        return vectors.size();
    }

    static AtlasVectorFixture read(byte[] bytes) {
        Map<Long, float[]> out = new TreeMap<>();
        try (DataInputStream in = new DataInputStream(new ByteArrayInputStream(bytes))) {
            int n = in.readInt();
            for (int i = 0; i < n; i++) {
                long key = in.readLong();
                float scale = in.readFloat();
                byte[] packed = in.readNBytes(DIMENSIONS);
                float[] v = new float[DIMENSIONS];
                for (int d = 0; d < DIMENSIONS; d++) {
                    v[d] = packed[d] * scale;
                }
                out.put(key, normalize(v));
            }
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
        return new AtlasVectorFixture(out);
    }

    byte[] bytes() {
        ByteArrayOutputStream bytes = new ByteArrayOutputStream();
        try (DataOutputStream out = new DataOutputStream(bytes)) {
            out.writeInt(vectors.size());
            for (Map.Entry<Long, float[]> entry : vectors.entrySet()) {
                float max = 0;
                for (float x : entry.getValue()) {
                    max = Math.max(max, Math.abs(x));
                }
                float scale = max / 127f;
                out.writeLong(entry.getKey());
                out.writeFloat(scale);
                for (float x : entry.getValue()) {
                    out.writeByte(Math.round(x / scale));
                }
            }
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
        return bytes.toByteArray();
    }

    static double cosine(float[] a, float[] b) {
        double sum = 0;
        for (int i = 0; i < a.length; i++) {
            sum += (double) a[i] * b[i];
        }
        return sum;
    }

    static float[] normalize(float[] v) {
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

    /** A check-in line carries the wall-clock minute the run logged it at: not a different text. */
    private static final Pattern CLOCK = Pattern.compile("Check-in \\(\\d\\d:\\d\\d\\)");

    private static long key(String raw) {
        String text = CLOCK.matcher(raw).replaceAll("Check-in (00:00)");
        try {
            return ByteBuffer.wrap(MessageDigest.getInstance("SHA-256")
                    .digest(text.getBytes(StandardCharsets.UTF_8))).getLong();
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
