package io.mrkuhne.mezo.feature.character.service.szakertok;

import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import io.mrkuhne.mezo.feature.proactive.repository.PredictionRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * Each expert's prediction record (Szakértők, mezo-r36n9.362 S3): resolved predictions only — {@code validated} is a
 * hit, {@code missed} a miss, {@code expired} and {@code pending} do not exist here (missing data is never a miss). The
 * percentage appears only from {@value #MIN_FOR_PERCENT} resolved predictions; before that it would be noise.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.CHARACTER_SWITCH, havingValue = "true")
public class SzakertokRecordService {

    /** The percentage is shown only from this many resolved predictions. */
    static final int MIN_FOR_PERCENT = 10;
    /** The page shows this many recent outcomes per expert; the Ma card takes the last {@link #CARD_RECENT}. */
    static final int PAGE_RECENT = 10;
    static final int CARD_RECENT = 5;

    private final PredictionRepository predictions;

    /** One expert's record. {@code recent} is oldest → newest, at most {@value #PAGE_RECENT}; {@code true} = hit. */
    public record ExpertRecord(String expertKey, int total, int hits, Integer percent, List<Boolean> recent) {

        /** The last {@value #CARD_RECENT} outcomes — what the Ma card shows. */
        public List<Boolean> lastFive() {
            return recent.subList(Math.max(0, recent.size() - CARD_RECENT), recent.size());
        }
    }

    /** Boop's own key: the weekly stream (expert_key NULL in the database) is shown under it (mezo-r36n9.457). */
    public static final String BOOP = "boop";

    /** Boop first (from its resolved number-based weekly predictions), then the experts with a resolved one, in the council's order. */
    public List<ExpertRecord> records(UUID owner) {
        List<ExpertRecord> out = new ArrayList<>();
        List<Boolean> weekly = weeklyResolved(owner).stream()
                .map(p -> PredictionEntity.STATUS_VALIDATED.equals(p.getStatus())).toList();
        if (!weekly.isEmpty()) {
            out.add(build(BOOP, weekly));
        }
        out.addAll(expertRecords(owner));
        return out;
    }

    /**
     * Boop's resolved (validated | missed) number-based weekly predictions, oldest resolution first — the legacy
     * direction-only rows and the expired ones never count (mezo-r36n9.457).
     */
    public List<PredictionEntity> weeklyResolved(UUID owner) {
        List<PredictionEntity> newestFirst = new ArrayList<>(predictions
                .findByCreatedByAndExpertKeyIsNullAndTargetValueIsNotNullAndStatusInOrderByResolvedAtDesc(owner,
                        List.of(PredictionEntity.STATUS_VALIDATED, PredictionEntity.STATUS_MISSED)));
        java.util.Collections.reverse(newestFirst);
        return newestFirst;
    }

    private List<ExpertRecord> expertRecords(UUID owner) {
        Map<String, List<Boolean>> outcomes = new LinkedHashMap<>();
        for (PredictionEntity p : resolved(owner)) {
            outcomes.computeIfAbsent(p.getExpertKey(), k -> new ArrayList<>())
                    .add(PredictionEntity.STATUS_VALIDATED.equals(p.getStatus()));
        }
        List<ExpertRecord> out = new ArrayList<>();
        for (String expert : SzakertokCatalog.SHOWN) {
            List<Boolean> all = outcomes.get(expert);
            if (all != null) {
                out.add(build(expert, all));
            }
        }
        return out;
    }

    /** One expert's record, empty-shaped (0/0) when nothing resolved yet. */
    public ExpertRecord recordOf(UUID owner, String expertKey) {
        if (BOOP.equals(expertKey)) {
            return build(BOOP, weeklyResolved(owner).stream()
                    .map(p -> PredictionEntity.STATUS_VALIDATED.equals(p.getStatus())).toList());
        }
        return build(expertKey, resolved(owner).stream().filter(p -> expertKey.equals(p.getExpertKey()))
                .map(p -> PredictionEntity.STATUS_VALIDATED.equals(p.getStatus())).toList());
    }

    /** Resolved (validated | missed) expert predictions, oldest resolution first. */
    public List<PredictionEntity> resolved(UUID owner) {
        return predictions.findByCreatedByAndExpertKeyIsNotNullAndStatusInOrderByResolvedAtAsc(owner,
                List.of(PredictionEntity.STATUS_VALIDATED, PredictionEntity.STATUS_MISSED));
    }

    private static ExpertRecord build(String expert, List<Boolean> all) {
        int hits = (int) all.stream().filter(b -> b).count();
        Integer percent = all.size() >= MIN_FOR_PERCENT ? (int) Math.round(hits * 100.0 / all.size()) : null;
        return new ExpertRecord(expert, all.size(), hits, percent, List.copyOf(all.subList(Math.max(0, all.size() - PAGE_RECENT), all.size())));
    }
}
