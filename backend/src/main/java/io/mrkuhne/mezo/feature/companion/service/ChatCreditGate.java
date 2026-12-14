package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.SendMessageRequest;
import io.mrkuhne.mezo.feature.companion.llm.AnswerMode;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.techcore.credit.AiCreditGate;
import io.mrkuhne.mezo.techcore.credit.CreditDays;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import io.mrkuhne.mezo.techcore.credit.CreditRequiredException;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * mezo-r36n9.458 spec §4.6 Deep vs quick: a chat turn's tier gate. A deep turn uses the month's deep answers; once they
 * are gone it is answered on the quick model with a „Mélyebben” offer instead (never a 402 for that). A quick turn is
 * unlimited on Plus/Pro; on Free it costs credit, only after the priced tap ({@code payWithCredit}).
 */
@Component
@RequiredArgsConstructor
public class ChatCreditGate {

    /** The mode the turn runs in, and the „Mélyebben” price when it was downgraded. */
    public record Gated(AnswerMode mode, Integer deeperPriceTenths) {
        public static Gated as(AnswerMode mode) {
            return new Gated(mode, null);
        }
    }

    private final AiCreditGate gate;
    private final AiMessageRepository messageRepository;

    public Gated gate(UUID userId, SendMessageRequest request, AnswerMode mode) {
        boolean pay = Boolean.TRUE.equals(request.getPayWithCredit());
        String key = "chat:" + UUID.randomUUID();
        Integer offer = null;
        AnswerMode effective = mode;
        if (mode != AnswerMode.FAST) {
            try {
                gate.use(userId, CreditFeature.DEEP_ANSWER, false, key, CreditDays.today());
                return Gated.as(mode);
            } catch (CreditRequiredException e) {
                if (!"ALLOWANCE_USED".equals(e.denial().reason())) {
                    throw e;
                }
                offer = e.denial().priceTenths();
                effective = AnswerMode.FAST;
            }
        }
        gate.use(userId, CreditFeature.QUICK_ANSWER, pay, key, CreditDays.today());
        return new Gated(effective, offer);
    }

    /** „Mélyebben”: spends one deep answer's price, once per message. */
    public void payDeepen(UUID userId, UUID messageId) {
        gate.use(userId, CreditFeature.DEEP_ANSWER, true, "deepen:" + messageId, CreditDays.today());
    }

    /** Stamps the „Mélyebben” offer on the stored answer and the response. */
    @Transactional
    public MessageResponse withOffer(MessageResponse response, Gated gated) {
        if (gated.deeperPriceTenths() != null && response != null && response.getId() != null) {
            messageRepository.findById(response.getId()).ifPresent(m -> {
                m.setDeeperPriceTenths(gated.deeperPriceTenths());
                messageRepository.save(m);
            });
            response.setDeeperPriceTenths(gated.deeperPriceTenths());
        }
        return response;
    }
}
