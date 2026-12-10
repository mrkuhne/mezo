package io.mrkuhne.mezo.feature.auth.controller;

import io.mrkuhne.mezo.api.controller.LearningPauseApi;
import io.mrkuhne.mezo.api.dto.LearningPauseRequest;
import io.mrkuhne.mezo.api.dto.LearningPauseResponse;
import io.mrkuhne.mezo.feature.auth.service.CurrentUser;
import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import java.time.ZoneOffset;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.RestController;

/** "Most ne tanulj" (mezo-rrjxe). Ungated like its service: the switch must stay reachable. */
@RestController
@RequiredArgsConstructor
public class LearningPauseController implements LearningPauseApi {

    private final CurrentUser currentUser;
    private final LearningPauseService service;

    @Override
    public LearningPauseResponse getLearningPause() {
        return toResponse(service.current(currentUser.id()));
    }

    @Override
    public LearningPauseResponse startLearningPause(LearningPauseRequest request) {
        return toResponse(service.start(currentUser.id(), request.getDuration()));
    }

    @Override
    public LearningPauseResponse endLearningPause() {
        return toResponse(service.end(currentUser.id()));
    }

    private static LearningPauseResponse toResponse(LearningPauseService.Status s) {
        return new LearningPauseResponse()
                .paused(s.paused())
                .startedAt(s.startedAt() == null ? null : s.startedAt().atOffset(ZoneOffset.UTC))
                .plannedEndAt(s.plannedEndAt() == null ? null : s.plannedEndAt().atOffset(ZoneOffset.UTC))
                .duration(s.duration() == null ? null : LearningPauseResponse.DurationEnum.fromValue(s.duration()));
    }
}
