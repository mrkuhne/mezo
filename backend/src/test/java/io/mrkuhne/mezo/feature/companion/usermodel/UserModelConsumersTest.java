package io.mrkuhne.mezo.feature.companion.usermodel;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

/**
 * Atlas 3.1 (mezo-r36n9.485.9): the picture replaces the dump at ONE switch point — {@code
 * KnowledgeFactService.renderPromptBlock}. Every generator that puts the user's facts in a prompt must ask that
 * method, or it would keep the dump (or skip the pause / forget rules) when user-model is on.
 */
class UserModelConsumersTest {

    private static final Path MAIN = Path.of("src/main/java/io/mrkuhne/mezo/feature");

    @ParameterizedTest
    @ValueSource(strings = {
        "proactive/service/CompanionMessageGenerator.java",
        "proactive/service/PredictionGenerator.java",
        "proactive/service/MemoirGenerator.java",
        "proactive/service/WeeklySuggestionGenerator.java",
        "proactive/service/ChallengeGenerator.java",
        "proactive/service/ExperimentProposalGenerator.java",
        "proactive/service/FeedContextAssembler.java",
        "companion/service/ChatService.java"
    })
    void testConsumer_shouldAskTheOneSwitchPoint(String file) throws IOException {
        String source = Files.readString(MAIN.resolve(file));

        assertThat(source).contains("renderPromptBlock(");
        assertThat(source).doesNotContain("rankedPromptFacts(");
    }

    @org.junit.jupiter.api.Test
    void testNoOtherClass_shouldBuildItsOwnFactBlock() throws IOException {
        try (var files = Files.walk(MAIN)) {
            List<String> builders = files.filter(p -> p.toString().endsWith(".java"))
                    .filter(p -> {
                        try {
                            return Files.readString(p).contains("rankedPromptFacts(");
                        } catch (IOException e) {
                            throw new java.io.UncheckedIOException(e);
                        }
                    })
                    .map(p -> p.getFileName().toString()).sorted().toList();

            assertThat(builders).containsExactly("KnowledgeFactService.java", "UserModelService.java");
        }
    }
}
