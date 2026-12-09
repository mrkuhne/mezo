package io.mrkuhne.mezo.feature.train.controller;

import io.mrkuhne.mezo.api.controller.MovementApi;
import io.mrkuhne.mezo.api.dto.DayMovementResponse;
import io.mrkuhne.mezo.api.dto.MovementDaysResponse;
import io.mrkuhne.mezo.feature.train.service.DayMovementService;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.time.LocalDate;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.RestController;

/** Boop „Aznapi mozgás” (mezo-r36n9.326) — one day's workouts; mappings come from {@link MovementApi}. */
@RestController
@RequiredArgsConstructor
public class MovementController implements MovementApi {

    private final DayMovementService dayMovementService;
    private final CurrentUserId currentUserId;

    @Override
    public DayMovementResponse getDayMovement(LocalDate date) {
        return dayMovementService.day(currentUserId.get(), date);
    }

    @Override
    public MovementDaysResponse listMovementDays(LocalDate from, LocalDate to) {
        return dayMovementService.days(currentUserId.get(), from, to);
    }
}
