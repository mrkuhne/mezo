package io.mrkuhne.mezo.feature.companion.eval.area;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.feature.companion.eval.AreaCases;
import io.mrkuhne.mezo.feature.companion.eval.EvalCase;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * The chat area drives the streaming path and hands back the stored answer (mezo-r36n9.534). Against the fake model:
 * no key, no money. Not transactional, because the streamed turn commits in two transactions of its own.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.companion.memory-platform.serving-mode=OLD")
@Import(ChatCases.class)
class ChatCasesTest extends AbstractIntegrationTest {

    @Autowired private ChatCases chat;
    @Autowired private DatabasePopulator databasePopulator;

    private static EvalCase aCase(String message) {
        return new EvalCase("chat-test-1", ChatCases.STREAM, null, LocalDate.now(), EvalCase.TUNING,
            Map.of("message", message, "mustMention", List.of("nincs ilyen szó|terv")), null);
    }

    @Test
    void run_shouldReturnTheStoredAnswer_whenTheStreamIsDone() {
        UUID user = databasePopulator.populateUser("chat-cases-done@test.local");

        Object out = LlmActorContext.runAsCaptured(user, () -> chat.run(aCase("mi a terv ma?"), user));

        assertThat(out).isInstanceOf(AreaCases.Result.class);
        AreaCases.Result result = (AreaCases.Result) out;
        assertThat(result.output()).isInstanceOf(String.class);
        assertThat((String) result.output()).isNotBlank();
        assertThat(result.lookups()).isNotNull();
        assertThat(result.context()).isNotBlank();
        assertThat(result.check()).containsKeys("mode", "degraded", "hits").containsEntry("total", 1);
    }

    @Test
    void run_shouldFail_whenTheStreamEndsWithAnError() {
        UUID user = databasePopulator.populateUser("chat-cases-error@test.local");

        // "aludtam" keeps the turn on the branch where the fake's scripted stream failure is wired in
        assertThatThrownBy(() -> LlmActorContext.runAsCaptured(user,
            () -> chat.run(aCase("aludtam jól, szállj el " + FakeCompanionLlm.FAIL_STREAM), user)))
            .isInstanceOf(IllegalStateException.class).hasMessageContaining("COMPANION_STREAM_FAILED");
    }

    @Test
    void mentions_shouldAcceptAnyAlternative_ignoringCase() {
        assertThat(ChatCases.mentions("Ma 7,4 órát aludtál.", "7.4|7,4")).isTrue();
        assertThat(ChatCases.mentions("Ma keveset aludtál.", "7.4|7,4")).isFalse();
        assertThat(ChatCases.mentions(null, "bármi")).isFalse();
    }
}
