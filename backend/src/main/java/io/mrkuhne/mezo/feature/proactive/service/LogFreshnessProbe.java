package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.repository.FactChangeRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Instant;
import java.time.LocalDate;
import java.util.EnumSet;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * "Has anything been logged in [from, to] since {@code since}?" — the shared basis of every generated artifact's
 * {@code stale} flag (mezo-hqfi.1). It asks the change log of the database, so an edit and a deletion count as a new
 * log does, of any kind and any age (mezo-r36n9.585, mezo-hszs).
 *
 * <p>Best-effort: false on ANY probe failure. Staleness is a hint, never a reason to fail a read.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.PROACTIVE_SWITCH},
        havingValue = "true")
public class LogFreshnessProbe {

    /**
     * Not what he logs: the watch and the calendar send theirs by themselves, a plan and its adjusting are not days, and
     * the app makes the rows of the day's habits and needs when a page is opened and finds the people in an entry later.
     */
    private static final List<String> LOGGED = EnumSet.complementOf(EnumSet.of(FactType.DAILY_METRIC,
            FactType.WATCH_WORKOUT, FactType.CALENDAR_EVENT, FactType.PLANNED_SESSION, FactType.DAY_ADJUSTMENT,
            FactType.HABIT, FactType.NEEDS, FactType.MENTION)).stream()
            .map(FactType::name).toList();

    private final FactChangeRepository changes;

    public boolean anyLoggedAfter(UUID userId, LocalDate from, LocalDate to, Instant since) {
        try {
            return changes.changedAfter(userId, from, to, LOGGED, since);
        } catch (Exception e) {
            log.warn("Log freshness probe failed for {} [{}..{}]: {}", userId, from, to, e.getMessage());
            return false;
        }
    }
}
