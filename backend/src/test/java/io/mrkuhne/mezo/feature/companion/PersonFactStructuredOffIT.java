package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.companion.service.PersonFactExtractionService;
import io.mrkuhne.mezo.feature.people.entity.PersonEntity;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import io.mrkuhne.mezo.feature.people.repository.PersonFactRepository;
import io.mrkuhne.mezo.feature.people.service.PersonFactService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/** With {@code structured-extraction} off the person extractor's request and behaviour are unchanged (mezo-r36n9.485.29). */
@ActiveProfiles("companion-fake")
@Import(PersonFactStructuredOffIT.Configuration.class)
@TestPropertySource(properties = {
    "mezo.companion.atlas.structured-extraction=false",
    "mezo.companion.atlas.explicit-remember=true"
})
class PersonFactStructuredOffIT extends AbstractIntegrationTest {

    static class CapturingLlm extends FakeCompanionLlm {
        final AtomicReference<String> answer = new AtomicReference<>("[]");
        final AtomicReference<String> system = new AtomicReference<>();
        final AtomicReference<String> transcript = new AtomicReference<>();

        @Override public String complete(String system, String message) {
            if (system.startsWith(PersonFactExtractionService.PERSON_FACT_MARKER)) {
                this.system.set(system);
                this.transcript.set(message);
                return answer.get();
            }
            return super.complete(system, message);
        }
    }

    @TestConfiguration
    static class Configuration {
        @Bean @Primary CapturingLlm capturingLlm() { return new CapturingLlm(); }
    }

    @Autowired private PersonFactExtractionService extraction;
    @Autowired private PersonFactService personFacts;
    @Autowired private PersonFactRepository factRepository;
    @Autowired private PersonPopulator people;
    @Autowired private DatabasePopulator users;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private CapturingLlm llm;

    @Test
    void testExtract_shouldSendTheOldRequestAndRetireByKind_whenStructuredExtractionIsOff() {
        UUID user = users.populateUser("plo-off@test.local");
        PersonEntity zalan = people.createPerson(user, "Zalán");
        PersonFactEntity first = personFacts.capture(user, PersonFactEntity.SOURCE_CHAT_TURN, "old", List.of(
                new PersonFactService.PersonFactCapture(zalan.getId(), "relationship_state", "Zalán a barátom", "medium")))
                .getFirst();
        AiConversationEntity conversation = conversations.conversation(user);
        messages.message(conversation, AiMessageEntity.ROLE_USER, "Zalán kedden nálam alszik.");
        AiMessageEntity turn = messages.message(conversation, AiMessageEntity.ROLE_USER,
                "Jegyezd meg, hogy Zalán az életem egyik legfontosabb része.");
        llm.answer.set("[{\"name\":\"Zalán\",\"kind\":\"relationship_state\","
                + "\"fact\":\"Zalán az életem egyik legfontosabb része\",\"confidence\":\"high\"}]");

        extraction.extractFromTurn(user, turn.getId(), turn.getContent(), "Rendben.");

        assertThat(llm.transcript.get()).doesNotContain("ELŐZMÉNY").doesNotContain("EDDIGI TÉNYEK")
                .doesNotContain("KIFEJEZETT KÉRÉS").endsWith("\n\nISMERT SZEMÉLYEK: Zalán");
        assertThat(llm.system.get()).doesNotContain("replaces");
        assertThat(factRepository.findById(first.getId()).orElseThrow().isActive())
                .as("the legacy volatile rule still retires by kind").isFalse();
    }
}
