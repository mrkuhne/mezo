package io.mrkuhne.mezo.feature.companion.memory.eval.atlas;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import io.mrkuhne.mezo.feature.companion.entity.MemoryForgetVetoEntity;
import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.stream.Stream;
import org.springframework.core.io.ClassPathResource;

/**
 * Atlas 4.5 (mezo-r36n9.485.22): the invented sentences the similarity thresholds are chosen on — 40 topics (20 HU, 20
 * EN), each a base fact, two rewordings, and one refinement, change, correction, end and a different fact beside it.
 * Topics alternate between {@code tune} (thresholds are read from these) and {@code holdout} (they are only checked).
 */
final class AtlasThresholdCorpus {

    static final String RESOURCE = "eval/memory/atlas-v1/threshold-pairs.json";

    record Topic(String id, String lang, String split, String base, List<String> same, Map<String, String> variants) {
        List<String> all() {
            return Stream.of(List.of(base), same, List.copyOf(variants.values())).flatMap(List::stream).toList();
        }
    }

    private AtlasThresholdCorpus() {
    }

    static List<Topic> load() {
        try (InputStream in = new ClassPathResource(RESOURCE).getInputStream()) {
            return new ObjectMapper().readValue(in, new TypeReference<List<Topic>>() { });
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
    }

    /** Every text as the decision engine embeds it and as the forget veto does (normalised). */
    static List<String> texts() {
        List<String> out = new ArrayList<>();
        load().stream().flatMap(t -> t.all().stream()).forEach(text -> {
            out.add(text);
            out.add(MemoryForgetVetoEntity.factTextVetoKey(text));
        });
        return out;
    }
}
