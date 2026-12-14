package io.mrkuhne.mezo.feature.credit;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.credit.entity.CreditKind;
import io.mrkuhne.mezo.feature.credit.service.AllowanceService;
import io.mrkuhne.mezo.feature.credit.service.CreditLedgerService;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.techcore.credit.CreditDays;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.test.context.TestPropertySource;
import org.springframework.util.LinkedMultiValueMap;

/** mezo-r36n9.458 spec §4.6: on-demand AI asks for the priced tap once the tier's allowance is gone. */
@TestPropertySource(properties = {"mezo.credit.gating-enabled=true", "mezo.credit.default-tier=FREE"})
class LazyGateIT extends ApiIntegrationTest {

    @Autowired private AllowanceService allowances;
    @Autowired private CreditLedgerService ledger;

    @Test
    void freeMealDraftWithoutPayIsRefusedWithThePrice() {
        var parts = new LinkedMultiValueMap<String, Object>();
        parts.add("date", CreditDays.today().toString());
        parts.add("text", "zabkása banánnal");
        ResponseEntity<String> r = postMultipartForResponse("/api/meal/ai-draft", parts, String.class);
        assertThat(r.getStatusCode()).isEqualTo(HttpStatus.PAYMENT_REQUIRED);
        assertThat(r.getBody()).contains("\"reason\":\"ALLOWANCE_USED\"").contains("\"feature\":\"BASE_AI\"")
                .contains("\"priceTenths\":2");
    }

    @Test
    void freeSecondRefreshNeedsPayAndThenCredit() {
        RegisteredUser u = registerUser("Frissito Ede");
        allowances.tryConsume(u.id(), CreditFeature.MA_REFRESH, CreditDays.today());
        String uri = "/api/boop/brief/regenerate?date=" + CreditDays.today();
        ResponseEntity<String> refused = exchangeForResponse(HttpMethod.POST, uri, null, u.headers());
        assertThat(refused.getStatusCode()).isEqualTo(HttpStatus.PAYMENT_REQUIRED);
        assertThat(refused.getBody()).contains("\"reason\":\"ALLOWANCE_USED\"");
        ResponseEntity<String> poor = exchangeForResponse(HttpMethod.POST, uri + "&pay=true", null, u.headers());
        assertThat(poor.getStatusCode()).isEqualTo(HttpStatus.PAYMENT_REQUIRED);
        assertThat(poor.getBody()).contains("\"reason\":\"NOT_ENOUGH_CREDIT\"");
        ledger.post(u.id(), CreditKind.EARN, 2, null, "earn:test:r");
        ResponseEntity<String> paid = exchangeForResponse(HttpMethod.POST, uri + "&pay=true", null, u.headers());
        assertThat(paid.getStatusCode()).isNotEqualTo(HttpStatus.PAYMENT_REQUIRED);
        assertThat(ledger.balance(u.id())).isZero();
    }
}
