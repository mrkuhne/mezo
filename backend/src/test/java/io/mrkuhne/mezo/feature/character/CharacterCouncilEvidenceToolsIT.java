package io.mrkuhne.mezo.feature.character;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.character.config.CharacterCouncilDebateProperties;
import io.mrkuhne.mezo.feature.character.service.CharacterCouncilBudget;
import io.mrkuhne.mezo.feature.character.service.CharacterCouncilEvidenceTools;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallQuota;
import io.mrkuhne.mezo.feature.companion.tools.RecordingToolCallback;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import java.time.LocalDate;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

@ActiveProfiles("companion-fake")
@Transactional
class CharacterCouncilEvidenceToolsIT extends AbstractIntegrationTest {
    @Autowired private CharacterCouncilEvidenceTools tools;
    @Autowired private CharacterCouncilDebateProperties properties;
    @Autowired private CharacterCouncilBudget budget;
    @Autowired private DatabasePopulator users;
    @Autowired private JournalPopulator journals;

    @Test
    void testRead_shouldFilterForeignSources_whenCouncilHasNoChatSession() {
        var owner = users.populateUser("council-evidence@test.local");
        var other = users.populateUser("council-other@test.local");
        journals.createEntry(owner, LocalDate.now(), "Owner council evidence", "quickinput");
        journals.createEntry(other, LocalDate.now(), "Foreign council secret", "quickinput");
        var session = tools.open(owner);
        assertThat(session.callbacks()).extracting(callback -> callback.getToolDefinition().name())
                .containsExactlyInAnyOrder("list_personal_sources", "read_personal_records", "compare_council_periods");
        var read = session.callbacks().stream()
                .filter(callback -> callback.getToolDefinition().name().equals("read_personal_records"))
                .findFirst().orElseThrow();
        String result = read.call("{\"source\":\"journal_entry\"}", new ToolContext(session.context()));
        assertThat(result).contains("Owner council evidence").doesNotContain("Foreign council secret");
        assertThat(session.audit().toolOutcomes()).singleElement()
                .satisfies(outcome -> assertThat(outcome.result()).isEqualTo(result));
    }

    /**
     * mezo-r36n9.323: an exhausted read budget used to THROW out of the tool call, which killed the
     * whole Szkeptikus LLM call (28 of 42 in prod, 10 days) and refused the cycle quota. The read is
     * now refused softly: the model gets the "answer from what you already read" result and the cycle
     * quota stays usable for the integrator. The refusal is on record (mezo-r36n9.573).
     */
    @Test
    void testRead_shouldRefuseSoftlyAtSharedBudget_whenMultipleToolsUseSameSession() {
        var owner = users.populateUser("council-budget@test.local");
        String afterBudget = budget.run(owner, false, () -> {
            var session = tools.open(owner);
            var context = new ToolContext(session.context());
            for (int i = 0; i < properties.maxToolCalls(); i++) {
                session.callbacks().getFirst().call("{}", context);
            }
            String refused = session.callbacks().getLast().call("{}", context);
            assertThat(session.audit().callCount()).isEqualTo(properties.maxToolCalls() + 1);
            assertThat(session.audit().toolOutcomes().getLast().result())
                    .isEqualTo(RecordingToolCallback.BUDGET_EXHAUSTED);
            assertThat(LlmCallQuota.canRun(false, 0)).isTrue();
            return refused;
        });
        assertThat(afterBudget).isEqualTo(RecordingToolCallback.BUDGET_EXHAUSTED);
    }

    @Test
    void testSuccessfulToolNames_shouldExcludeFailedRead_whenSourceIsUnknown() {
        var session = tools.open(users.populateUser("council-invalid@test.local"));
        var read = session.callbacks().stream()
                .filter(callback -> callback.getToolDefinition().name().equals("read_personal_records"))
                .findFirst().orElseThrow();
        read.call("{\"source\":\"not_a_source\"}", new ToolContext(session.context()));
        assertThat(session.successfulToolNames(0)).isEmpty();
    }
}
