package io.mrkuhne.mezo.feature.train.controller;

import io.mrkuhne.mezo.api.controller.TrainMesoLifeApi;
import io.mrkuhne.mezo.api.dto.MesocycleResponse;
import io.mrkuhne.mezo.api.dto.RenameMesocycleDayRequest;
import io.mrkuhne.mezo.api.dto.UpdateMesocyclePlanRequest;
import io.mrkuhne.mezo.api.dto.UpdateMesocycleWeeksRequest;
import io.mrkuhne.mezo.feature.train.service.MesocycleDayRenameService;
import io.mrkuhne.mezo.feature.train.service.MesocycleDeleteService;
import io.mrkuhne.mezo.feature.train.service.MesocyclePauseService;
import io.mrkuhne.mezo.feature.train.service.MesocyclePlanService;
import io.mrkuhne.mezo.feature.train.service.MesocycleWeeksService;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.RestController;

/** The mezociklus life cycle (mezo-r36n9.288.28) — mappings come from {@link TrainMesoLifeApi}. */
@RestController
@RequiredArgsConstructor
public class MesoLifeController implements TrainMesoLifeApi {

    private final MesocyclePauseService pauseService;
    private final MesocycleDeleteService deleteService;
    private final MesocycleWeeksService weeksService;
    private final MesocyclePlanService planService;
    private final MesocycleDayRenameService renameService;
    private final CurrentUserId currentUserId;

    @Override
    public MesocycleResponse pauseMesocycle(UUID id) {
        return pauseService.pause(currentUserId.get(), id);
    }

    @Override
    public MesocycleResponse resumeMesocycle(UUID id) {
        return pauseService.resume(currentUserId.get(), id);
    }

    @Override
    public void deleteMesocycle(UUID id) {
        deleteService.delete(currentUserId.get(), id);
    }

    @Override
    public MesocycleResponse updateMesocycleWeeks(UUID id, UpdateMesocycleWeeksRequest request) {
        return weeksService.update(currentUserId.get(), id, request.getWeeks(), request.getLightWeek());
    }

    @Override
    public MesocycleResponse updateMesocyclePlan(UUID id, UpdateMesocyclePlanRequest request) {
        return planService.replace(currentUserId.get(), id, request);
    }

    @Override
    public MesocycleResponse renameMesocycleDay(UUID id, UUID dayId, RenameMesocycleDayRequest request) {
        return renameService.rename(currentUserId.get(), id, dayId, request.getType());
    }
}
