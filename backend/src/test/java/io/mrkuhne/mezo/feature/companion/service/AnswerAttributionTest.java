package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.llm.AnswerMode;
import java.util.ArrayList;
import java.util.List;
import java.util.stream.Collectors;
import java.util.stream.IntStream;
import org.junit.jupiter.api.Test;

/** mezo-r36n9.371: the post-hoc answer attribution's pure parts — the reply parse, the caps and the offer. */
class AnswerAttributionTest {

    @Test
    void parseDropsUnknownAndDuplicateHandles() {
        AnswerAttribution.Handles handles = AnswerAttribution.parse("e2, e2, e99, t1, t1, x3", 3, 2);

        assertThat(handles.memories()).containsExactly(2);
        assertThat(handles.facts()).containsExactly(1);
    }

    @Test
    void capsAtTwentyMemoriesAndTwelveFacts() {
        String reply = IntStream.rangeClosed(1, 30).mapToObj(i -> "e" + i + ", t" + i).collect(Collectors.joining(", "));

        AnswerAttribution.Handles handles = AnswerAttribution.parse(reply, 30, 30);

        assertThat(handles.memories()).hasSize(20).startsWith(1, 2, 3);
        assertThat(handles.facts()).hasSize(12);
    }

    @Test
    void noneMeansNothingUsed() {
        AnswerAttribution.Handles handles = AnswerAttribution.parse("nincs", 3, 3);

        assertThat(handles.memories()).isEmpty();
        assertThat(handles.facts()).isEmpty();
        assertThat(AnswerAttribution.parse(null, 3, 3).memories()).isEmpty();
    }

    @Test
    void skippedForFastOrBlank() {
        assertThat(AnswerAttribution.applies(AnswerMode.FAST, "Válasz.")).isFalse();
        assertThat(AnswerAttribution.applies(AnswerMode.ADAPTIVE, "  ")).isFalse();
        assertThat(AnswerAttribution.applies(AnswerMode.ADAPTIVE, null)).isFalse();
        assertThat(AnswerAttribution.applies(AnswerMode.THINKING, "Válasz.")).isTrue();
    }

    @Test
    void factsOfferedUpToTwoHundred() {
        List<KnowledgeFactEntity> facts = new ArrayList<>();
        for (int i = 0; i < 250; i++) {
            KnowledgeFactEntity fact = new KnowledgeFactEntity();
            fact.setFactText("Tény " + i);
            facts.add(fact);
        }

        assertThat(AnswerAttribution.offeredFacts(facts)).hasSize(200).first().extracting(KnowledgeFactEntity::getFactText)
                .isEqualTo("Tény 0");
    }
}
