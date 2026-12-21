package io.mrkuhne.mezo.feature.companion.history;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.service.FactSupersession;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.companion.tools.CompanionToolRegistry;
import io.mrkuhne.mezo.feature.companion.tools.FactHistoryTools;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Atlas 3.3 (mezo-r36n9.485.11), {@code change-history} OFF with the picture on: the model's side is what it was — no
 * history tool in the catalogue, no „Nemrég változott” part, and the tool itself answers nothing if called.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.user-model=true",
    "mezo.companion.atlas.trust-fence=true"
})
class FactHistoryModelOffIT extends AbstractIntegrationTest {

    @Autowired private FactHistoryTools tool;
    @Autowired private CompanionToolRegistry registry;
    @Autowired private KnowledgeFactService factService;
    @Autowired private FactSupersession supersession;
    @Autowired private KnowledgeFactRepository facts;
    @Autowired private KnowledgeFactPopulator knowledgeFacts;
    @Autowired private DatabasePopulator users;
    @Autowired private OwnerToday ownerToday;
    @Autowired private TransactionTemplate tx;

    @Test
    void testModelSide_shouldBeUnchanged_whenTheSwitchIsOff() {
        UUID user = users.populateUser("atlas-33-model-off@test.local");
        LocalDate today = ownerToday.today();
        KnowledgeFactEntity old = knowledgeFacts.fact(user, "A nyomdában dolgozik.", "life", 1);
        KnowledgeFactEntity now = knowledgeFacts.fact(user, "A könyvtárban dolgozik.", "life", 1);
        tx.executeWithoutResult(s -> supersession.supersede(user, facts.findById(old.getId()).orElseThrow(), now.getId(), today.minusDays(3)));

        assertThat(registry.conversationCallbacks(registry.newTurnAudit()))
                .extracting(cb -> cb.getToolDefinition().name()).doesNotContain(FactHistoryTools.TOOL_NAME);
        assertThat(factService.renderPromptBlock(user)).contains("A könyvtárban dolgozik.")
                .doesNotContain("Nemrég változott").doesNotContain("nyomdában");
        assertThat(tool.readFactHistory(null, null, new ToolContext(registry.toolContext(user, registry.newTurnAudit()))))
                .isEqualTo("nincs adat");
    }
}
