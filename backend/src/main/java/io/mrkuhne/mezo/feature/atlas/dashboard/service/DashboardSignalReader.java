package io.mrkuhne.mezo.feature.atlas.dashboard.service;

import io.mrkuhne.mezo.feature.atlas.core.entity.AtlasEventEntity;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.atlas.dashboard.config.DashboardProperties;
import io.mrkuhne.mezo.feature.ritual.entity.RitualDayEntity;
import io.mrkuhne.mezo.feature.ritual.repository.RitualDayRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.util.Comparator;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/** Reads the signals the dashboard rules need beyond the living state: unseen events and the day-close streak. */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_LIVING_SWITCH, FeaturesConfiguration.ATLAS_DASHBOARD_SWITCH},
    havingValue = "true")
public class DashboardSignalReader {

    private static final Set<String> EVENT_TYPES = Set.of(AtlasEventService.DISCOVERY_NEW,
        AtlasEventService.EXPERIMENT_CLOSED, AtlasEventService.REVIEW_READY);

    private final AtlasEventService events;
    private final AtlasDataUseService dataUse;
    private final RitualDayRepository ritualDays;
    private final DashboardProperties properties;

    /** Signals of today at {@code now}; the routine streak needs the "habits" domain to be allowed. */
    public DashboardSignals read(UUID owner, LocalDate today, Instant now) {
        Instant from = now.minus(Duration.ofDays(properties.events().windowDays()));
        List<DashboardSignals.Hit> unseen = events.recent(owner, EVENT_TYPES, from, now.plusSeconds(1)).stream()
            .filter(e -> e.getSeenAt() == null)
            .sorted(Comparator.comparing(AtlasEventEntity::getOccurredAt).reversed())
            .map(e -> new DashboardSignals.Hit(e.getId(), e.getType(), e.getObjectId(), e.getOccurredAt()))
            .toList();
        int streak = 0;
        LocalDate streakFrom = null;
        if (dataUse.allowed(owner, "habits")) {
            int max = properties.routine().streakMilestones().stream().mapToInt(Integer::intValue).max().orElse(0);
            Set<LocalDate> closed = ritualDays.findByCreatedByAndRitualDateBetweenAndClosedAtIsNotNull(
                    owner, today.minusDays(max + 1L), today).stream()
                .map(RitualDayEntity::getRitualDate).collect(Collectors.toSet());
            LocalDate cursor = closed.contains(today) ? today : today.minusDays(1);
            while (closed.contains(cursor)) {
                streak++;
                streakFrom = cursor;
                cursor = cursor.minusDays(1);
            }
        }
        return new DashboardSignals(unseen, streak, streakFrom);
    }
}
