package io.mrkuhne.mezo.feature.companion.usermodel.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;

/** Atlas 3.1 (mezo-r36n9.485.9): with {@code user-model} off the fact block is the facts-always dump, unchanged. */
@ActiveProfiles("companion-fake")
class UserModelOffIT extends AbstractIntegrationTest {

    @Autowired private KnowledgeFactService facts;
    @Autowired private KnowledgeFactPopulator factPopulator;
    @Autowired private DatabasePopulator users;

    @Test
    void testRenderPromptBlock_shouldStayTheDumpWhenOff() {
        UUID user = users.populateUser("um-off@example.com");
        for (int i = 0; i < 15; i++) {
            factPopulator.fact(user, "Megfigyelés a " + i + ". mintáról.", "health", 0, true, KnowledgeFactEntity.SOURCE_PATTERN);
        }

        String block = facts.renderPromptBlock(user);

        assertThat(block).contains("MEGERŐSÍTETT TÉNYEK").doesNotContain("KÉP ", "[Megfigyelések", "[Amit elmondott");
        assertThat(block.lines().filter(line -> line.startsWith("- (egészség) "))).hasSize(15);
        assertThat(facts.promptFacts(user, "Mit edzek ma?", java.util.Set.of())).hasSize(15);
        assertThat(facts.renderDetailBlock(user, "Mit edzek ma?")).isEmpty();
        assertThat(facts.renderChatPromptBlock(user)).isEqualTo(block);
        assertThat(facts.pictureOn()).isFalse();
    }
}
