package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity;
import io.mrkuhne.mezo.feature.companion.memory.eval.atlas.AtlasThresholdCorpus.Topic;
import io.mrkuhne.mezo.feature.companion.service.RestatingTurns;
import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;
import org.springframework.core.io.ClassPathResource;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;

/**
 * mezo-r36n9.485.24: {@link RestatingTurns#SIMILARITY} against the production embedder's recorded vectors. Twenty of the
 * {@link AtlasThresholdCorpus} topics each get an invented answer that restates the fact inside a longer text, a message
 * that only reinforces it, and a message beside it that must stay. Chosen on {@code tune}, checked on {@code holdout}.
 */
class AtlasRestatingTurnsTest {

    private static final double VETO = AtlasThresholdsTest.VETO;

    record Turn(String id, String answer, String said, String other) {
    }

    private final AtlasVectorFixture fixture = AtlasVectorFixture.load();
    private final Map<String, Topic> topics = AtlasThresholdCorpus.load().stream()
            .collect(Collectors.toMap(Topic::id, Function.identity()));

    @Test
    void testRestates_shouldCatchAnswersAndReinforcingMessages_andNeverAnUnrelatedTurn() {
        List<Turn> turns = load();
        for (String split : List.of("tune", "holdout")) {
            List<Turn> of = turns.stream().filter(t -> topics.get(t.id()).split().equals(split)).toList();
            assertThat(of).hasSize(10);
            assertThat(of.stream().filter(t -> found(t.id(), t.answer())).count()).as("answers, " + split)
                    .isGreaterThanOrEqualTo(7);
            assertThat(of.stream().filter(t -> found(t.id(), t.said())).count()).as("reinforcing messages, " + split)
                    .isGreaterThanOrEqualTo(3);
            assertThat(of.stream().filter(t -> found(t.id(), t.other())).toList()).as("beside it, " + split).isEmpty();
        }
        assertThat(turns.stream().flatMap(t -> turns.stream().filter(u -> !u.id().equals(t.id()))
                        .flatMap(u -> Stream.of(u.answer(), u.said(), u.other())).filter(text -> found(t.id(), text))).toList())
                .as("turns about something else").isEmpty();
    }

    @Test
    void testRestates_shouldKeepAnotherFactOfTheSameArea_andADifferentNumber() {
        assertThat(topics.values().stream().filter(t -> restates(t.id(),
                MemoryForgetVetoEntity.factTextVetoKey(t.variants().get("COEXISTS")))).toList()).isEmpty();
        assertThat(RestatingTurns.restates("napi 3 kávét iszik", "napi 2 kávét iszik", 0.80, VETO)).isFalse();
        assertThat(RestatingTurns.restates("napi 3 kávét iszik", "3 kávé a napi adagom", 0.80, VETO)).isTrue();
    }

    private boolean found(String topic, String text) {
        return RestatingTurns.pieces(text).stream().anyMatch(piece -> restates(topic, piece));
    }

    private boolean restates(String topic, String piece) {
        String forgotten = MemoryForgetVetoEntity.factTextVetoKey(topics.get(topic).base());
        return RestatingTurns.restates(forgotten, piece,
                AtlasVectorFixture.cosine(fixture.get(forgotten), fixture.get(piece)), VETO);
    }

    private static List<Turn> load() {
        try (InputStream in = new ClassPathResource("eval/memory/atlas-v1/restating-turns.json").getInputStream()) {
            return new ObjectMapper().readValue(in, new TypeReference<List<Turn>>() { });
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    /** Every piece the sweep would embed, for {@link AtlasVectorRecorderIT}. */
    static List<String> texts() {
        return load().stream().flatMap(t -> Stream.of(t.answer(), t.said(), t.other()))
                .flatMap(t -> RestatingTurns.pieces(t).stream()).distinct().toList();
    }
}
