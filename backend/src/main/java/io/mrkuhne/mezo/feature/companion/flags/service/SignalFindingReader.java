package io.mrkuhne.mezo.feature.companion.flags.service;

import io.mrkuhne.mezo.feature.companion.flags.entity.CompanionFlagLogEntity;
import io.mrkuhne.mezo.feature.companion.flags.repository.CompanionFlagLogRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.Certainty;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFinding;
import io.mrkuhne.mezo.feature.lifelog.port.FindingReader;
import io.mrkuhne.mezo.feature.lifelog.service.OwnerClock;
import java.time.Instant;
import java.time.LocalDate;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What the daily checks noticed (mezo-r36n9.585, spec §5.3): the newest of each, with the numbers it was raised on. */
@Service
@RequiredArgsConstructor
public class SignalFindingReader implements FindingReader {

    /** About the log and about his answers, not about him: a gap is never held against him (mezo-r36n9.574). */
    private static final Set<String> NOT_ABOUT_HIM = Set.of(FlagKey.LOGGING_GAP, FlagKey.IGNORED_NUDGE);

    private final CompanionFlagLogRepository flags;
    private final OwnerClock ownerClock;

    @Override
    public FindingType type() {
        return FindingType.SIGNAL;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFinding> read(UUID user, LocalDate from, LocalDate to) {
        Instant end = ownerClock.startOf(to.plusDays(1));
        Map<String, CompanionFlagLogEntity> newest = new LinkedHashMap<>();
        flags.findByCreatedByAndDeletedFalseAndCreatedAtGreaterThanEqualOrderByCreatedAtAsc(user, ownerClock.startOf(from))
            .stream().filter(flag -> flag.getCreatedAt().isBefore(end) && !NOT_ABOUT_HIM.contains(flag.getFlagKey()))
            .forEach(flag -> newest.put(flag.getFlagKey(), flag));
        return newest.values().stream().map(this::finding).toList();
    }

    private LifeFinding finding(CompanionFlagLogEntity flag) {
        LocalDate day = ownerClock.dayOf(flag.getCreatedAt());
        List<String> numbers = FlagFactRenderer.render(flag.getFlagKey(), flag.getPayload());
        String label = FlagCatalog.labelOf(flag.getFlagKey());
        return LifeFinding.of(FindingType.SIGNAL, flag.getId(),
            numbers.isEmpty() ? label : label + ": " + String.join("; ", numbers), "napi ellenőrzés", day, day,
            Certainty.COMPUTED);
    }
}
