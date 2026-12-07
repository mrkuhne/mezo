package io.mrkuhne.mezo.feature.meal.controller;

import io.mrkuhne.mezo.api.controller.KajaApi;
import io.mrkuhne.mezo.api.dto.KajaDay;
import io.mrkuhne.mezo.api.dto.KajaGoalItem;
import io.mrkuhne.mezo.api.dto.SetKajaGoalRequest;
import io.mrkuhne.mezo.feature.meal.service.kaja.KajaDayService;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.time.LocalDate;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.RestController;

/** /api/fuel/kaja surface (Boop Kaja page, mezo-r36n9.288.8) — mappings come from the generated {@link KajaApi}. */
@RestController
@RequiredArgsConstructor
public class KajaController implements KajaApi {

    private final KajaDayService kajaDayService;
    private final CurrentUserId currentUserId;

    @Override
    public KajaDay getKajaDay(LocalDate date, Boolean week) {
        return kajaDayService.day(currentUserId.get(), date, !Boolean.FALSE.equals(week));
    }

    @Override
    public KajaGoalItem setKajaGoal(String key, SetKajaGoalRequest setKajaGoalRequest, LocalDate date) {
        return kajaDayService.setGoal(currentUserId.get(), key, setKajaGoalRequest.getValue(), date);
    }
}
