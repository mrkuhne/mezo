package io.mrkuhne.mezo.feature.credit;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.service.ChatService;
import io.mrkuhne.mezo.feature.credit.entity.CreditKind;
import io.mrkuhne.mezo.feature.credit.entity.Tier;
import io.mrkuhne.mezo.feature.credit.repository.CreditAccountRepository;
import io.mrkuhne.mezo.feature.credit.service.AllowanceService;
import io.mrkuhne.mezo.feature.credit.service.CreditLedgerService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.techcore.credit.CreditDays;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import io.mrkuhne.mezo.techcore.credit.CreditRequiredException;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicReference;
import java.util.function.Supplier;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/** mezo-r36n9.458 spec §4.6 Deep vs quick: the month's deep answers first, then a quick one with „Mélyebben”. */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {"mezo.companion.memory-platform.serving-mode=OLD",
        "mezo.credit.gating-enabled=true", "mezo.credit.default-tier=FREE"})
class ChatAllowanceIT extends AbstractIntegrationTest {

    private static final String DEEP_QUESTION = "Miért voltam fáradt az edzésen tegnap, és mit csináljak ma másképp?";

    @Autowired private ChatService chatService;
    @Autowired private AiMessageRepository messageRepository;
    @Autowired private AiConversationPopulator conversationPopulator;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private CreditLedgerService ledger;
    @Autowired private CreditAccountRepository accounts;
    @Autowired private AllowanceService allowances;

    private UUID user(String email, Tier tier, int balance) {
        UUID u = databasePopulator.populateUser(email);
        var a = ledger.account(u);
        a.setTier(tier);
        a.setTierComped(tier != Tier.FREE);
        a.setCycleAnchor(CreditDays.today());
        accounts.save(a);
        if (balance > 0) {
            ledger.post(u, CreditKind.ADJUST, balance, null, "test:seed");
        }
        return u;
    }

    private <T> T as(UUID u, Supplier<T> body) {
        AtomicReference<T> out = new AtomicReference<>();
        LlmActorContext.runAs(u, () -> out.set(body.get()));
        return out.get();
    }

    private MessageResponse ask(UUID u, UUID conversation, String q, boolean pay) {
        return as(u, () -> chatService.sendMessage(u, conversation,
                SendMessageRequest.builder().content(q).mode(SendMessageRequest.ModeEnum.ADAPTIVE).payWithCredit(pay).build()));
    }

    private void useUpDeep(UUID u, int n) {
        LocalDate today = CreditDays.today();
        for (int i = 0; i < n; i++) {
            allowances.tryConsume(u, CreditFeature.DEEP_ANSWER, today);
        }
    }

    @Test
    void deepUsesAllowance() {
        UUID u = user("allow-a@test.local", Tier.PLUS, 0);
        AiConversationEntity c = conversationPopulator.conversation(u);
        MessageResponse answer = ask(u, c.getId(), DEEP_QUESTION, false);
        assertThat(answer.getSmartModel()).isTrue();
        assertThat(answer.getDeeperPriceTenths()).isNull();
        assertThat(allowances.status(u, CreditFeature.DEEP_ANSWER, CreditDays.today()).used()).isEqualTo(1);
    }

    @Test
    void usedUpFallsBackToQuickWithOffer() {
        UUID u = user("allow-b@test.local", Tier.PLUS, 0);
        useUpDeep(u, 60);
        AiConversationEntity c = conversationPopulator.conversation(u);
        MessageResponse answer = ask(u, c.getId(), DEEP_QUESTION, false);
        assertThat(answer.getSmartModel()).isFalse();
        assertThat(answer.getDeeperPriceTenths()).isEqualTo(10);
        assertThat(ledger.balance(u)).isZero();
    }

    @Test
    void deepenSpendsOneCredit() {
        UUID u = user("allow-c@test.local", Tier.PLUS, 20);
        useUpDeep(u, 60);
        AiConversationEntity c = conversationPopulator.conversation(u);
        MessageResponse quick = ask(u, c.getId(), DEEP_QUESTION, false);
        MessageResponse deep = as(u, () -> chatService.deepen(u, c.getId(), quick.getId()));
        assertThat(deep.getSmartModel()).isTrue();
        assertThat(deep.getId()).isNotEqualTo(quick.getId());
        assertThat(ledger.balance(u)).isEqualTo(10);
        List<AiMessageEntity> live = messageRepository.findByConversationIdAndCreatedByAndDeletedFalseOrderByCreatedAtAsc(c.getId(), u);
        assertThat(live).filteredOn(m -> "user".equals(m.getRole())).hasSize(1);
        assertThat(live).extracting(AiMessageEntity::getId).doesNotContain(quick.getId());
    }

    @Test
    void deepenWithoutCreditIsRefusedBeforeTheModel() {
        UUID u = user("allow-d@test.local", Tier.PLUS, 9);
        useUpDeep(u, 60);
        AiConversationEntity c = conversationPopulator.conversation(u);
        MessageResponse quick = ask(u, c.getId(), DEEP_QUESTION, false);
        int rows = messageRepository.findByConversationIdAndCreatedByAndDeletedFalseOrderByCreatedAtAsc(c.getId(), u).size();
        assertThatThrownBy(() -> as(u, () -> chatService.deepen(u, c.getId(), quick.getId())))
                .isInstanceOf(CreditRequiredException.class)
                .satisfies(e -> assertThat(((CreditRequiredException) e).denial().reason()).isEqualTo("NOT_ENOUGH_CREDIT"));
        assertThat(ledger.balance(u)).isEqualTo(9);
        assertThat(messageRepository.findByConversationIdAndCreatedByAndDeletedFalseOrderByCreatedAtAsc(c.getId(), u))
                .hasSize(rows);
    }

    @Test
    void freeQuickNeedsPay() {
        UUID u = user("allow-e@test.local", Tier.FREE, 10);
        AiConversationEntity c = conversationPopulator.conversation(u);
        assertThatThrownBy(() -> ask(u, c.getId(), DEEP_QUESTION, false))
                .isInstanceOf(CreditRequiredException.class)
                .satisfies(e -> {
                    var d = ((CreditRequiredException) e).denial();
                    assertThat(d.reason()).isEqualTo("ALLOWANCE_USED");
                    assertThat(d.priceTenths()).isEqualTo(2);
                });
        MessageResponse paid = ask(u, c.getId(), DEEP_QUESTION, true);
        assertThat(paid.getSmartModel()).isFalse();
        assertThat(paid.getDeeperPriceTenths()).isEqualTo(10);
        assertThat(ledger.balance(u)).isEqualTo(8);
    }
}
