package io.mrkuhne.mezo.feature.lifelog;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doAnswer;

import io.mrkuhne.mezo.api.dto.ConversationResponse;
import io.mrkuhne.mezo.api.dto.CreateDecisionEntryRequest;
import io.mrkuhne.mezo.api.dto.DecisionEntryResponse;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.meal.service.WaterFactReader;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

/**
 * One source of the owner's day that cannot be read is named in the text and nothing more (mezo-r36n9.585): what he
 * just wrote is kept. A failed query ends the database transaction it runs in, so the day is read before one opens.
 */
@ActiveProfiles("companion-fake")
class FailedReadKeepsTheWriteIT extends ApiIntegrationTest {

    @MockitoSpyBean private WaterFactReader water;
    @Autowired private JdbcTemplate jdbc;

    private HttpHeaders user;

    @BeforeEach
    void theWaterCannotBeRead() {
        user = registerUser("failed-read").headers();
        doAnswer(call -> jdbc.queryForList("select broken from no_such_table"))
            .when(water).read(any(), any(), any());
    }

    @Test
    void hisQuestionIsAnswered() {
        ConversationResponse conversation = postForBody("/api/companion/conversation", null, user, HttpStatus.CREATED,
            ConversationResponse.class);

        MessageResponse answer = postForBody("/api/companion/conversation/" + conversation.getId() + "/message",
            SendMessageRequest.builder().content("Milyen napom van?").build(), user, HttpStatus.OK,
            MessageResponse.class);

        assertThat(answer.getContent()).contains("Nem elérhető most: víz");
    }

    @Test
    void hisDecisionIsSaved() {
        DecisionEntryResponse decision = postForBody("/api/journal/decision",
            CreateDecisionEntryRequest.builder().decisionText("Korábban fekszem.").build(), user, HttpStatus.CREATED,
            DecisionEntryResponse.class);

        assertThat(decision.getId()).isNotNull();
    }
}
