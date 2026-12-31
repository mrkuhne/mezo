package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import static org.assertj.core.api.Assertions.assertThat;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import io.mrkuhne.mezo.feature.companion.EmbeddingPort;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.TreeSet;
import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/**
 * Atlas 4.5 (mezo-r36n9.485.22): records the production embedder's vectors of the suite's invented texts — the texts a
 * real-similarity row reported missing and the threshold corpus. Embedding calls only, about 0.02 USD per million tokens;
 * refuses to send more than {@link #MAX_CHARS} characters. The request is the one {@code OpenAiEmbeddingAdapter} sends.
 *
 * <p>Opt-in: {@code ./mvnw test -Dtest=AtlasVectorRecorderIT -Datlas.eval.record=true -Dmezo.excludedTestGroups=}, after
 * the rows wrote their {@code missing-texts.json}; then run the rows again (later turns may embed new texts).
 */
@Tag("eval")
@EnabledIfSystemProperty(named = "atlas.eval.record", matches = "true")
class AtlasVectorRecorderIT {

    /** ≈ 1.2 million tokens at worst, ≈ 0.025 USD: under the approved 0.10 USD whatever the texts are. */
    private static final int MAX_CHARS = 3_000_000;
    private static final int BATCH = 100;
    private static final ObjectMapper MAPPER = new ObjectMapper();

    static Path missingFile(String switchSet) {
        return Path.of("target", "atlas-eval", switchSet, "missing-texts.json");
    }

    @Test
    void record_shouldAddEveryMissingVectorToTheFixture() throws Exception {
        TreeSet<String> wanted = new TreeSet<>(AtlasThresholdCorpus.texts());
        wanted.addAll(AtlasRestatingTurnsTest.texts());
        for (String row : List.of("real-vectors", "real-vectors-tuned")) {
            if (Files.exists(missingFile(row))) {
                wanted.addAll(MAPPER.readValue(missingFile(row).toFile(), new TypeReference<List<String>>() { }));
            }
        }
        AtlasVectorFixture fixture = AtlasVectorFixture.load();
        List<String> texts = wanted.stream().filter(t -> fixture.get(t) == null).toList();
        int chars = texts.stream().mapToInt(String::length).sum();
        assertThat(chars).as("characters to send").isLessThanOrEqualTo(MAX_CHARS);
        System.out.println("Recording " + texts.size() + " texts, " + chars + " characters");

        long tokens = 0;
        try (HttpClient client = HttpClient.newHttpClient()) {
            for (int from = 0; from < texts.size(); from += BATCH) {
                List<String> batch = texts.subList(from, Math.min(from + BATCH, texts.size()));
                JsonNode answer = embed(client, batch);
                tokens += answer.path("usage").path("total_tokens").asLong();
                List<JsonNode> data = new ArrayList<>();
                answer.path("data").forEach(data::add);
                assertThat(data).hasSameSizeAs(batch);
                for (JsonNode item : data) {
                    float[] v = new float[EmbeddingPort.DIMENSIONS];
                    assertThat(item.path("embedding").size()).isEqualTo(v.length);
                    for (int i = 0; i < v.length; i++) {
                        v[i] = (float) item.path("embedding").get(i).asDouble();
                    }
                    fixture.put(batch.get(item.path("index").asInt()), AtlasVectorFixture.normalize(v));
                }
            }
        }
        Files.write(Path.of("src", "test", "resources").resolve(AtlasVectorFixture.RESOURCE), fixture.bytes());
        System.out.println("Fixture holds " + fixture.size() + " vectors; this run used " + tokens + " tokens");
    }

    private static JsonNode embed(HttpClient client, List<String> batch) throws Exception {
        String body = MAPPER.writeValueAsString(Map.of("model", "text-embedding-3-small",
                "dimensions", EmbeddingPort.DIMENSIONS, "input", batch));
        HttpResponse<String> response = client.send(HttpRequest.newBuilder(URI.create("https://api.openai.com/v1/embeddings"))
                .timeout(Duration.ofSeconds(60))
                .header("Authorization", "Bearer " + System.getenv("OPENAI_API_KEY"))
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(body)).build(), HttpResponse.BodyHandlers.ofString());
        assertThat(response.statusCode()).as("provider status").isEqualTo(200);
        return MAPPER.readTree(response.body());
    }
}
