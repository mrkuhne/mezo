package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;

import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.service.ForgetPropagationListener;
import io.mrkuhne.mezo.feature.companion.service.ForgetService;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import io.mrkuhne.mezo.feature.people.service.PersonFactService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import java.time.Duration;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/** mezo-r36n9.485.24: with {@code forget-complete} off (the default) a forget and an undo do what they did before. */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.atlas.durable-jobs=true",
    "mezo.companion.atlas.forget-v2=true"
})
class ForgetCompleteOffIT extends AbstractIntegrationTest {

    @Autowired private ForgetService forget;
    @Autowired private ForgetPropagationListener propagation;
    @Autowired private PersonFactService personFacts;
    @Autowired private DatabasePopulator users;
    @Autowired private KnowledgeFactPopulator knowledgeFacts;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private PersonPopulator people;
    @Autowired private JdbcTemplate jdbc;

    @Test
    void testOff_shouldHideNoOtherTurn_liftNothing_andLeaveTheUndoneFactsMessage() {
        UUID user = users.populateUser("fc-off@test.local");
        AiMessageEntity said = messages.message(conversations.conversation(user), AiMessageEntity.ROLE_USER,
                "Keddenként kerámiázol.");
        UUID dori = people.createPerson(user, "Dóri").getId();
        PersonFactEntity fact = personFacts.capture(user, PersonFactEntity.SOURCE_CHAT_TURN, said.getId().toString(),
                List.of(new PersonFactService.PersonFactCapture(dori, PersonFactEntity.KIND_PREFERENCE,
                        "Szereti a pisztáciát", "high"))).getFirst();

        personFacts.undoByOwner(user, dori, fact.getId());
        forget.forgetFact(user, knowledgeFacts.fact(user, "Keddenként kerámiázol", "life", 1).getId());
        await().atMost(Duration.ofSeconds(20)).until(() -> Integer.valueOf(1).equals(jdbc.queryForObject(
                "select count(*) from memory_job where created_by = ? and kind = 'FORGET_PROPAGATION' and status = 'done'",
                Integer.class, user)));
        propagation.payOwedSummaries(user);

        assertThat(jdbc.queryForObject("select extraction_blocked from ai_message where id = ?", Boolean.class,
                said.getId())).isFalse();
        assertThat(forget.liftVetoes(user, List.of("keddenként kerámiázol"))).isZero();
        assertThat(jdbc.queryForObject("select count(*) from memory_forget_veto where created_by = ? and not is_deleted",
                Integer.class, user)).as("the fact's own refusal only").isEqualTo(1);
    }
}
