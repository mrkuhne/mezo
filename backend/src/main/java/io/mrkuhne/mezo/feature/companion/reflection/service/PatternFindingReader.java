package io.mrkuhne.mezo.feature.companion.reflection.service;

import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.lifelog.fact.Certainty;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFinding;
import io.mrkuhne.mezo.feature.lifelog.port.FindingReader;
import java.time.LocalDate;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What he said yes to, or what the numbers confirmed (mezo-r36n9.585, spec §5.3). */
@Service
@RequiredArgsConstructor
public class PatternFindingReader implements FindingReader {

    private static final Set<String> KINDS =
        Set.of(PatternEntity.KIND_STATISTICAL, PatternEntity.KIND_AI_HYPOTHESIS, PatternEntity.KIND_REFLECTION);

    private final PatternFindings patterns;

    @Override
    public FindingType type() {
        return FindingType.PATTERN;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFinding> read(UUID user, LocalDate from, LocalDate to) {
        return patterns.read(user, from, to, Set.of(PatternEntity.STATUS_CONFIRMED), KINDS, FindingType.PATTERN,
            Certainty.CONFIRMED, PatternEntity::getTitle).toList();
    }
}
