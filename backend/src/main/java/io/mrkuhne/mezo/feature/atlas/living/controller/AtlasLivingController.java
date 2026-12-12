package io.mrkuhne.mezo.feature.atlas.living.controller;

import io.mrkuhne.mezo.api.controller.AtlasLivingApi;
import io.mrkuhne.mezo.api.dto.AtlasLivingNextEvent;
import io.mrkuhne.mezo.api.dto.AtlasLivingProgress;
import io.mrkuhne.mezo.api.dto.AtlasLivingState;
import io.mrkuhne.mezo.feature.atlas.living.service.LivingState;
import io.mrkuhne.mezo.feature.atlas.living.service.LivingStateService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.RestController;

/** GET /api/atlas/living-state (mezo-r36n9.420 W2) — mappings come from the generated {@link AtlasLivingApi}. */
@RestController
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_LIVING_SWITCH, havingValue = "true")
public class AtlasLivingController implements AtlasLivingApi {

    static final int SCHEMA_VERSION = 1;

    private final LivingStateService service;
    private final CurrentUserId currentUserId;

    @Override
    public AtlasLivingState getAtlasLivingState(LocalDate date) {
        return toDto(service.state(currentUserId.get(), date));
    }

    static AtlasLivingState toDto(LivingState s) {
        AtlasLivingNextEvent next = s.nextEvent() == null ? null : AtlasLivingNextEvent.builder()
            .kind(s.nextEvent().kind()).title(s.nextEvent().title()).startsAt(utc(s.nextEvent().startsAt()))
            .minutesUntil(s.nextEvent().minutesUntil()).build();
        return AtlasLivingState.builder()
            .schemaVersion(SCHEMA_VERSION).date(s.date()).timeOfDay(s.timeOfDay()).dayPhase(s.dayPhase())
            .recoveryState(s.recoveryState()).loadState(s.loadState()).energyState(s.energyState())
            .activityPhase(s.activityPhase()).attentionLevel(s.attentionLevel()).primaryContext(s.primaryContext())
            .visualMood(s.visualMood()).motionIntensity(s.motionIntensity())
            .progress(AtlasLivingProgress.builder().done(s.progress().done()).planned(s.progress().planned())
                .share(BigDecimal.valueOf(s.progress().share())).build())
            .nextEvent(next).confidence(BigDecimal.valueOf(s.confidence())).uncertainty(s.uncertainty())
            .evidenceRefs(new ArrayList<>(s.evidence())).updatedAt(utc(s.updatedAt())).validUntil(utc(s.validUntil()))
            .build();
    }

    static OffsetDateTime utc(Instant instant) {
        return OffsetDateTime.ofInstant(instant, ZoneOffset.UTC);
    }
}
