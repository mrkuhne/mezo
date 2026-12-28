package io.mrkuhne.mezo.feature.credit;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.auth.service.UserFanOut;
import io.mrkuhne.mezo.feature.credit.entity.CreditKind;
import io.mrkuhne.mezo.feature.credit.entity.Tier;
import io.mrkuhne.mezo.feature.credit.repository.CreditAccountRepository;
import io.mrkuhne.mezo.feature.credit.service.CreditGate;
import io.mrkuhne.mezo.feature.credit.service.CreditLedgerService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import java.time.LocalDate;
import java.util.HashSet;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.TestPropertySource;

/** mezo-r36n9.458 spec §4.4: the background AI runs on the tier's days, through the one fan-out. */
@TestPropertySource(properties = {"mezo.credit.gating-enabled=true", "mezo.credit.default-tier=FREE"})
class BackgroundTierIT extends AbstractIntegrationTest {

    private static final LocalDate WED = LocalDate.of(2026, 12, 16);
    private static final LocalDate THU = LocalDate.of(2026, 12, 17);
    private static final LocalDate SUN = LocalDate.of(2026, 12, 20);

    @Autowired private UserFanOut fanOut;
    @Autowired private CreditGate gate;
    @Autowired private CreditLedgerService ledger;
    @Autowired private CreditAccountRepository accounts;
    @Autowired private DatabasePopulator databasePopulator;

    private UUID user(String email, Tier tier) {
        UUID u = databasePopulator.populateUser(email);
        var a = ledger.account(u);
        a.setTier(tier);
        a.setTierComped(tier != Tier.FREE);
        accounts.save(a);
        return u;
    }

    private Set<UUID> ran(CreditFeature feature, LocalDate day) {
        Set<UUID> seen = new HashSet<>();
        fanOut.forEachUserAllowed("test " + feature, feature, day, u -> seen.add(u.getId()));
        return seen;
    }

    @Test
    void councilFollowsTheTierDays() {
        UUID plus = user("bg-plus@test.local", Tier.PLUS);
        UUID pro = user("bg-pro@test.local", Tier.PRO);
        UUID free = user("bg-free@test.local", Tier.FREE);
        assertThat(ran(CreditFeature.COUNCIL, WED)).contains(plus, pro).doesNotContain(free);
        assertThat(ran(CreditFeature.COUNCIL, THU)).contains(pro).doesNotContain(plus, free);
    }

    @Test
    void freeRunsOnlyOnABoughtExtraDay() {
        UUID free = user("bg-extra@test.local", Tier.FREE);
        ledger.post(free, CreditKind.EARN, 5, null, "earn:test:x");
        gate.buyExtra(free, CreditFeature.COUNCIL, THU);
        assertThat(ran(CreditFeature.COUNCIL, THU)).contains(free);
        assertThat(ran(CreditFeature.COUNCIL, WED)).doesNotContain(free);
    }

    @Test
    void reflectionForPlusOnlyOnSunday() {
        UUID plus = user("bg-night@test.local", Tier.PLUS);
        assertThat(ran(CreditFeature.NIGHT_SEARCH, SUN)).contains(plus);
        assertThat(ran(CreditFeature.NIGHT_SEARCH, WED)).doesNotContain(plus);
    }

    /** mezo-r36n9.576: new patterns are searched twice a week on PRO, Sunday included (PLUS's only night). */
    @Test
    void nightSearchForProOnThursdayAndSunday() {
        UUID pro = user("bg-night-pro@test.local", Tier.PRO);
        assertThat(ran(CreditFeature.NIGHT_SEARCH, THU)).contains(pro);
        assertThat(ran(CreditFeature.NIGHT_SEARCH, SUN)).contains(pro);
        assertThat(ran(CreditFeature.NIGHT_SEARCH, WED)).doesNotContain(pro);
    }

    /** The search runs at dawn, so a night bought during Tuesday is the run of Wednesday 03:40. */
    @Test
    void aBoughtNightIsTheRunOfTheNextDawn() {
        UUID free = user("bg-night-extra@test.local", Tier.FREE);
        ledger.post(free, CreditKind.EARN, 10, null, "earn:test:night");
        gate.buyExtra(free, CreditFeature.NIGHT_SEARCH, WED.minusDays(1));
        assertThat(ran(CreditFeature.NIGHT_SEARCH, WED)).contains(free);
        assertThat(ran(CreditFeature.NIGHT_SEARCH, WED.minusDays(1))).doesNotContain(free);
    }

    @Test
    void factMergeCadences() {
        UUID pro = user("bg-fm-pro@test.local", Tier.PRO);
        UUID plus = user("bg-fm-plus@test.local", Tier.PLUS);
        UUID free = user("bg-fm-free@test.local", Tier.FREE);
        // 2026-12-16 is ISO week 51 (odd), day 16
        assertThat(ran(CreditFeature.FACT_MERGE, WED)).contains(pro).doesNotContain(plus, free);
        // 2026-12-07 is ISO week 50 (even), day 7
        LocalDate evenEarly = LocalDate.of(2026, 12, 7);
        assertThat(ran(CreditFeature.FACT_MERGE, evenEarly)).contains(pro, plus, free);
    }
}
