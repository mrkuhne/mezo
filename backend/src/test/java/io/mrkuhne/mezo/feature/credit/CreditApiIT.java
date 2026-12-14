package io.mrkuhne.mezo.feature.credit;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.CreditExtraRequest;
import io.mrkuhne.mezo.api.dto.CreditOverview;
import io.mrkuhne.mezo.feature.credit.entity.CreditKind;
import io.mrkuhne.mezo.feature.credit.service.CreditLedgerService;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import java.time.LocalDate;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

/** mezo-r36n9.458: the credit API — the overview the app reads, and buying a background extra. */
class CreditApiIT extends ApiIntegrationTest {

    @Autowired private CreditLedgerService ledger;

    @Test
    void meShowsProForEveryoneByDefault() {
        RegisteredUser u = registerUser("Kredit Anna");
        CreditOverview me = getForBody("/api/credit/me", u.headers(), HttpStatus.OK, CreditOverview.class);
        assertThat(me.getTier()).isEqualTo(CreditOverview.TierEnum.PRO);
        assertThat(me.getComped()).isTrue();
        assertThat(me.getBalanceTenths()).isZero();
        assertThat(me.getCeilingTenths()).isEqualTo(1000);
        assertThat(me.getNextGrantTenths()).isEqualTo(500);
        assertThat(me.getGatingEnabled()).isFalse();
        assertThat(me.getStoreEnabled()).isFalse();
        assertThat(me.getPackTenths()).isEqualTo(400);
        assertThat(me.getAllowances()).anySatisfy(a -> {
            assertThat(a.getFeature()).isEqualTo("DEEP_ANSWER");
            assertThat(a.getTotal()).isEqualTo(250);
        });
        assertThat(me.getPrices()).anySatisfy(p -> {
            assertThat(p.getFeature()).isEqualTo("DEEP_ANSWER");
            assertThat(p.getPriceTenths()).isEqualTo(10);
        });
        assertThat(me.getTiers()).hasSize(3);
        assertThat(me.getTiers().get(1).getPriceHuf()).isEqualTo(6990);
        assertThat(me.getTiers().get(1).getCouncilDaysPerWeek()).isEqualTo(2);
    }

    @Test
    void extrasSpendOnceAndRefuseWithTheTypedBody() {
        RegisteredUser u = registerUser("Kredit Bence");
        CreditExtraRequest req = new CreditExtraRequest(CreditExtraRequest.FeatureEnum.COUNCIL, LocalDate.of(2026, 12, 17));
        ResponseEntity<String> refused = exchangeForResponse(HttpMethod.POST, "/api/credit/extras", req, u.headers());
        assertThat(refused.getStatusCode()).isEqualTo(HttpStatus.PAYMENT_REQUIRED);
        assertThat(refused.getBody()).contains("\"reason\":\"NOT_ENOUGH_CREDIT\"").contains("\"priceTenths\":5")
                .contains("\"balanceTenths\":0").contains("\"feature\":\"COUNCIL\"");

        ledger.post(u.id(), CreditKind.EARN, 10, null, "earn:test:1");
        CreditOverview first = postForBody("/api/credit/extras", req, u.headers(), HttpStatus.OK, CreditOverview.class);
        CreditOverview again = postForBody("/api/credit/extras", req, u.headers(), HttpStatus.OK, CreditOverview.class);
        assertThat(first.getBalanceTenths()).isEqualTo(5);
        assertThat(again.getBalanceTenths()).isEqualTo(5);
    }

    @Test
    void meNeedsAToken() {
        getForBody("/api/credit/me", null, HttpStatus.UNAUTHORIZED, Void.class);
    }
}
