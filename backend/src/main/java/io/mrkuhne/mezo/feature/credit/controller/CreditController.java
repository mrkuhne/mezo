package io.mrkuhne.mezo.feature.credit.controller;

import io.mrkuhne.mezo.api.controller.CreditApi;
import io.mrkuhne.mezo.api.dto.CreditExtraRequest;
import io.mrkuhne.mezo.api.dto.CreditOverview;
import io.mrkuhne.mezo.feature.credit.service.CreditGate;
import io.mrkuhne.mezo.feature.credit.service.CreditOverviewService;
import io.mrkuhne.mezo.techcore.credit.CreditDays;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.RestController;

/** mezo-r36n9.458: the credit overview and buying a background extra. */
@RestController
@RequiredArgsConstructor
public class CreditController implements CreditApi {

    private final CreditOverviewService overviewService;
    private final CreditGate gate;
    private final CurrentUserId currentUserId;

    @Override
    public CreditOverview getCreditOverview() {
        return overviewService.overview(currentUserId.get(), CreditDays.today());
    }

    @Override
    public CreditOverview buyCreditExtra(CreditExtraRequest request) {
        UUID userId = currentUserId.get();
        gate.buyExtra(userId, CreditFeature.valueOf(request.getFeature().getValue()), request.getDate());
        return overviewService.overview(userId, CreditDays.today());
    }
}
