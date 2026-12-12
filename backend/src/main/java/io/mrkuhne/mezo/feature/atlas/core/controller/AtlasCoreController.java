package io.mrkuhne.mezo.feature.atlas.core.controller;

import io.mrkuhne.mezo.api.controller.AtlasCoreApi;
import io.mrkuhne.mezo.api.dto.AtlasEvent;
import io.mrkuhne.mezo.api.dto.AtlasEventPage;
import io.mrkuhne.mezo.api.dto.AtlasInferenceCounter;
import io.mrkuhne.mezo.api.dto.AtlasInferenceStatsView;
import io.mrkuhne.mezo.feature.atlas.core.entity.AtlasEventEntity;
import io.mrkuhne.mezo.feature.atlas.core.inference.AtlasInferenceStats;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.auth.service.CurrentUser;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.RestController;

/** /api/atlas/events and /api/atlas/inference-stats (mezo-r36n9.420) — mappings come from the generated {@link AtlasCoreApi}. */
@RestController
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_CORE_SWITCH, havingValue = "true")
public class AtlasCoreController implements AtlasCoreApi {

    private final AtlasEventService events;
    private final AtlasInferenceStats inferenceStats;
    private final CurrentUserId currentUserId;
    private final CurrentUser currentUser;

    @Override
    public AtlasEventPage listAtlasEvents(OffsetDateTime after, Integer limit) {
        List<AtlasEventEntity> page = events.since(currentUserId.get(), after == null ? null : after.toInstant(),
            limit == null ? 50 : limit);
        List<AtlasEvent> dtos = page.stream().map(AtlasCoreController::toDto).toList();
        return AtlasEventPage.builder()
            .events(new ArrayList<>(dtos))
            .nextAfter(page.isEmpty() ? null : utc(page.get(page.size() - 1).getOccurredAt()))
            .build();
    }

    @Override
    public void markAtlasEventSeen(UUID eventId) {
        events.markSeen(currentUserId.get(), eventId);
    }

    @Override
    public AtlasInferenceStatsView getAtlasInferenceStats() {
        currentUser.requireOwner();
        List<AtlasInferenceCounter> counters = new ArrayList<>();
        inferenceStats.snapshot().forEach((taskClass, c) -> counters.add(AtlasInferenceCounter.builder()
            .taskClass(taskClass.name()).valid(c.valid()).repaired(c.repaired()).invalid(c.invalid())
            .unavailable(c.unavailable()).build()));
        return AtlasInferenceStatsView.builder().counters(counters).repairLaps(inferenceStats.repairLaps()).build();
    }

    private static AtlasEvent toDto(AtlasEventEntity e) {
        return AtlasEvent.builder()
            .id(e.getId()).type(e.getType()).objectKind(e.getObjectKind()).objectId(e.getObjectId())
            .occurredAt(utc(e.getOccurredAt()))
            .payload(e.getPayload() == null ? null : new java.util.HashMap<>(e.getPayload()))
            .seenAt(e.getSeenAt() == null ? null : utc(e.getSeenAt()))
            .build();
    }

    private static OffsetDateTime utc(java.time.Instant instant) {
        return OffsetDateTime.ofInstant(instant, ZoneOffset.UTC);
    }
}
