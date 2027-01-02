package io.mrkuhne.mezo.feature.companion.reflection.service;

import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.lifelog.fact.Certainty;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFinding;
import io.mrkuhne.mezo.feature.lifelog.port.FindingReader;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** What Atlas suspects and watches (mezo-r36n9.585, spec §5.3), with how often it came in so far. */
@Service
@RequiredArgsConstructor
public class HypothesisFindingReader implements FindingReader {

    private static final Set<String> OPEN = Set.of(PatternEntity.STATUS_PROPOSED, PatternEntity.STATUS_MONITORING);
    /** A bare correlation nobody has looked at yet is not a suspicion. */
    private static final Set<String> KINDS = Set.of(PatternEntity.KIND_AI_HYPOTHESIS, PatternEntity.KIND_REFLECTION);

    private final PatternFindings patterns;

    @Override
    public FindingType type() {
        return FindingType.HYPOTHESIS;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFinding> read(UUID user, LocalDate from, LocalDate to) {
        return patterns.read(user, from, to, OPEN, KINDS, FindingType.HYPOTHESIS, Certainty.OPEN,
            row -> row.getTitle() + " (" + row.getEvidenceHits() + " bejött, " + row.getEvidenceMisses() + " nem"
                + belief(row.getBelief()) + ")").toList();
    }

    /** Left out rather than guessed: what was not weighed yet has no number. */
    private static String belief(BigDecimal belief) {
        return belief == null ? "" : "; bizonyosság " + belief.movePointRight(2)
            .setScale(0, RoundingMode.HALF_UP).toPlainString() + "%";
    }
}
