package io.mrkuhne.mezo.feature.boop.controller;

import io.mrkuhne.mezo.api.controller.BoopApi;
import io.mrkuhne.mezo.api.dto.BoopBrief;
import io.mrkuhne.mezo.api.dto.BoopNight;
import io.mrkuhne.mezo.api.dto.SessionTime;
import io.mrkuhne.mezo.api.dto.SessionTimeRequest;
import io.mrkuhne.mezo.feature.boop.service.BoopBriefService;
import io.mrkuhne.mezo.feature.boop.service.BoopNightService;
import io.mrkuhne.mezo.feature.boop.service.SessionTimeService;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.time.LocalDate;
import java.time.format.DateTimeParseException;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.RestController;

/** /api/boop surface (Boop S3, mezo-r36n9.7) — thin delegation, ownership from the principal. The
 *  {@code date} is the client's local day, already pattern-validated by the generated interface. */
@RestController
@RequiredArgsConstructor
public class BoopController implements BoopApi {

    private final BoopBriefService briefService;
    private final BoopNightService nightService;
    private final SessionTimeService sessionTimeService;
    private final CurrentUserId currentUserId;
    private final io.mrkuhne.mezo.techcore.credit.AiCreditGate creditGate;

    @Override
    public BoopBrief getBoopBrief(String date) {
        return briefService.get(currentUserId.get(), day(date));
    }

    @Override
    public BoopNight getBoopNight(String date) {
        return nightService.get(currentUserId.get(), day(date));
    }

    @Override
    public BoopBrief regenerateBoopBrief(String date, Boolean pay) {
        LocalDate day = day(date);
        java.util.UUID owner = currentUserId.get();
        // mezo-r36n9.458: a manual refresh uses the tier's refreshes, then costs credit (402 without the priced tap)
        creditGate.use(owner, io.mrkuhne.mezo.techcore.credit.CreditFeature.MA_REFRESH, Boolean.TRUE.equals(pay),
                "brief:" + day + ":" + java.util.UUID.randomUUID(), io.mrkuhne.mezo.techcore.credit.CreditDays.today());
        return briefService.regenerate(owner, day);
    }

    /** The pattern lets 2026-02-30 through; an impossible date is a 400, not a 500. */
    private static LocalDate day(String date) {
        try {
            return LocalDate.parse(date);
        } catch (DateTimeParseException e) {
            throw BoopBriefService.invalidDate();
        }
    }

    @Override
    public SessionTime setSessionTime(SessionTimeRequest request) {
        return sessionTimeService.set(currentUserId.get(), day(request.getDate()), request.getTime());
    }

    @Override
    public void clearSessionTime(String date) {
        sessionTimeService.clear(currentUserId.get(), day(date));
    }
}
