package io.mrkuhne.mezo.feature.lifelog.service;

import io.mrkuhne.mezo.feature.lifelog.entity.FactChangeEntity;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.FactChangeListener;
import io.mrkuhne.mezo.feature.lifelog.port.FactsChangedEvent;
import io.mrkuhne.mezo.feature.lifelog.repository.FactChangeRepository;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.util.Arrays;
import java.util.Comparator;
import java.util.EnumSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

/**
 * Takes what the database noted since the last look and tells every {@link FactChangeListener}, one call per owner
 * (mezo-r36n9.585). A listener that fails is logged and the others still hear it; the entries are ticked off last, so
 * a restart in the middle tells them again instead of losing them.
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class FactChangeDispatcher {

    private static final Duration KEEP_EVERY_ENTRY = Duration.ofDays(30);

    private final FactChangeRepository changes;
    private final List<FactChangeListener> listeners;

    /** One look; returns how many entries it told about. */
    public int dispatch() {
        List<FactChangeEntity> noted = changes.findTop1000ByProcessedAtIsNullOrderById();
        if (noted.isEmpty()) {
            return 0;
        }
        Map<UUID, List<FactChangeEntity>> byOwner = noted.stream().collect(
            Collectors.groupingBy(FactChangeEntity::getCreatedBy, LinkedHashMap::new, Collectors.toList()));
        byOwner.forEach((owner, entries) -> tell(event(owner, entries)));
        changes.markProcessed(noted.stream().map(FactChangeEntity::getId).toList(), Instant.now());
        return noted.size();
    }

    /** Older than a month only the newest entry of a day and type stays: that is all "changed since" needs. */
    public int compact() {
        return changes.compactBefore(Instant.now().minus(KEEP_EVERY_ENTRY));
    }

    private void tell(FactsChangedEvent event) {
        for (FactChangeListener listener : listeners) {
            try {
                listener.onFactsChanged(event);
            } catch (RuntimeException e) {
                log.error("{} failed on a change of {} {}", listener.getClass().getSimpleName(), event.types(),
                    event.standing(), e);
            }
        }
    }

    /** A kind this version does not know (an older server after a newer one) must not hold back everything after it. */
    private static <E extends Enum<E>> Optional<E> known(Class<E> kind, String name) {
        Optional<E> found = Arrays.stream(kind.getEnumConstants()).filter(type -> type.name().equals(name)).findFirst();
        if (found.isEmpty()) {
            log.warn("A change of the unknown kind {} was skipped", name);
        }
        return found;
    }

    private static FactsChangedEvent event(UUID owner, List<FactChangeEntity> entries) {
        Set<FactType> types = EnumSet.noneOf(FactType.class);
        Set<StandingType> standing = EnumSet.noneOf(StandingType.class);
        for (FactChangeEntity entry : entries) {
            String type = entry.getFactType();
            if (type.startsWith(FactChangeEntity.STANDING_PREFIX)) {
                known(StandingType.class, type.substring(FactChangeEntity.STANDING_PREFIX.length())).ifPresent(standing::add);
            } else {
                known(FactType.class, type).ifPresent(types::add);
            }
        }
        List<FactChangeEntity> dated = entries.stream().filter(e -> e.getDayFrom() != null).toList();
        LocalDate from = dated.stream().map(FactChangeEntity::getDayFrom).min(Comparator.naturalOrder()).orElse(null);
        boolean open = dated.stream().anyMatch(e -> e.getDayTo() == null);
        LocalDate to = open ? null
            : dated.stream().map(FactChangeEntity::getDayTo).filter(Objects::nonNull).max(Comparator.naturalOrder())
                .orElse(null);
        return new FactsChangedEvent(owner, from, to, dated.size() < entries.size(), types, standing);
    }
}
