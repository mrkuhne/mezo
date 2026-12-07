package io.mrkuhne.mezo.feature.daymarker.controller;

import io.mrkuhne.mezo.api.controller.DayMarkerApi;
import io.mrkuhne.mezo.api.dto.DayMarkerList;
import io.mrkuhne.mezo.api.dto.DayMarkerResponse;
import io.mrkuhne.mezo.api.dto.SetDayMarkerRequest;
import io.mrkuhne.mezo.feature.daymarker.service.DayMarkerService;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.time.LocalDate;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.RestController;

/** /api/day-markers surface (mezo-r36n9.288.5) — mappings come from the generated {@link DayMarkerApi}. */
@RestController
@RequiredArgsConstructor
public class DayMarkerController implements DayMarkerApi {

    private final DayMarkerService service;
    private final CurrentUserId currentUserId;

    @Override
    public DayMarkerList listDayMarkers(LocalDate from, LocalDate to) {
        return service.list(currentUserId.get(), from, to);
    }

    @Override
    public DayMarkerResponse setDayMarker(LocalDate date, String kind, SetDayMarkerRequest setDayMarkerRequest) {
        return service.set(currentUserId.get(), date, kind, setDayMarkerRequest);
    }
}
