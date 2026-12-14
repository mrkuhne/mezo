package io.mrkuhne.mezo.feature.credit;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.credit.entity.Tier;
import io.mrkuhne.mezo.feature.credit.repository.CreditAccountRepository;
import io.mrkuhne.mezo.feature.credit.service.CreditLedgerService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/** mezo-r36n9.458 rollout §4.7: with gating off a Free account's chat answers exactly as today. */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {"mezo.companion.memory-platform.serving-mode=OLD", "mezo.credit.default-tier=FREE"})
class ChatAllowanceOffIT extends AbstractIntegrationTest {

    @Autowired private ChatService chatService;
    @Autowired private AiConversationPopulator conversationPopulator;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private CreditLedgerService ledger;
    @Autowired private CreditAccountRepository accounts;

    @Test
    void gatingOffKeepsTodaysChat() {
        UUID u = databasePopulator.populateUser("allow-off@test.local");
        var a = ledger.account(u);
        a.setTier(Tier.FREE);
        accounts.save(a);
        AiConversationEntity c = conversationPopulator.conversation(u);
        AtomicReference<MessageResponse> out = new AtomicReference<>();
        LlmActorContext.runAs(u, () -> out.set(chatService.sendMessage(u, c.getId(), SendMessageRequest.builder()
                .content("Miért voltam fáradt az edzésen?").mode(SendMessageRequest.ModeEnum.ADAPTIVE).build())));
        assertThat(out.get().getSmartModel()).isTrue();
        assertThat(out.get().getDeeperPriceTenths()).isNull();
        assertThat(ledger.balance(u)).isZero();
    }
}
