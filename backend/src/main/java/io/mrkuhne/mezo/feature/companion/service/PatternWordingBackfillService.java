package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * mezo-r36n9.403: the one-shot rewording of statistical (catalog-pair) patterns written before
 * {@link PatternWording} — "Alvásminőség ↔ másnapi edzés-RPE" titles and "… együttjárás a(z) …"
 * mechanisms. The nightly job rewords proposed/monitoring rows by itself, but confirmed and
 * rejected rows are frozen there, and a confirmed row's promoted fact still carries the old title
 * as its text. {@link #plan} is the dry-run; {@link #apply} rewrites exactly what it lists. The
 * row's stored r / n are reused — no statistics change, only the words. A fact is rewritten only
 * while its text still equals the row's old title (a fact the owner edited is left alone); the
 * mute state is never touched; each rewritten fact publishes {@link KnowledgeFactChangedEvent}.
 * Idempotent: an applied row already reads as its wording.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class PatternWordingBackfillService {

    /** One rewrite: {@code what} is {@code title}, {@code mechanism} or {@code fact}. */
    public record Change(UUID patternId, UUID factId, String what, String before, String after) {}

    private final PatternRepository patternRepository;
    private final KnowledgeFactRepository factRepository;
    private final CompanionProperties properties;
    private final ApplicationEventPublisher eventPublisher;

    @Transactional(readOnly = true)
    public List<Change> plan(UUID userId) {
        Map<String, CompanionProperties.PatternPair> catalog = properties.patterns().pairs().stream()
                .collect(Collectors.toMap(CompanionProperties.PatternPair::key, Function.identity(), (a, b) -> a));
        int lookback = properties.patterns().lookbackDays();
        List<Change> changes = new ArrayList<>();
        for (PatternEntity row : patternRepository.findByCreatedByAndDeletedFalseOrderByLastDetectedAtDesc(userId)) {
            CompanionProperties.PatternPair pair = catalog.get(row.getPairKey());
            if (!PatternEntity.KIND_STATISTICAL.equals(row.getKind()) || pair == null
                    || row.getR() == null || row.getN() == null) {
                continue;
            }
            double r = row.getR().doubleValue();
            String title = PatternWording.title(pair, r);
            String mechanism = PatternWording.mechanism(pair, r, row.getN(), lookback);
            if (!title.equals(row.getTitle())) {
                changes.add(new Change(row.getId(), null, "title", row.getTitle(), title));
            }
            if (!mechanism.equals(row.getMechanism())) {
                changes.add(new Change(row.getId(), null, "mechanism", row.getMechanism(), mechanism));
            }
            if (row.getPromotedFactId() != null) {
                factRepository.findByIdAndCreatedByAndDeletedFalse(row.getPromotedFactId(), userId)
                        .filter(fact -> fact.getFactText().equals(row.getTitle()))
                        .map(fact -> FactTextComposer.compose(row.getKind(), title, mechanism))
                        .filter(after -> !after.equals(row.getTitle()))
                        .ifPresent(after -> changes.add(
                                new Change(row.getId(), row.getPromotedFactId(), "fact", row.getTitle(), after)));
            }
        }
        return changes;
    }

    @Transactional
    public List<Change> apply(UUID userId) {
        List<Change> changes = plan(userId);
        for (Change change : changes) {
            if ("fact".equals(change.what())) {
                KnowledgeFactEntity fact = factRepository
                        .findByIdAndCreatedByAndDeletedFalse(change.factId(), userId).orElseThrow();
                fact.setFactText(change.after());
                factRepository.save(fact);
                eventPublisher.publishEvent(new KnowledgeFactChangedEvent(userId, fact.getId()));
                continue;
            }
            PatternEntity row = patternRepository.findByIdAndCreatedByAndDeletedFalse(change.patternId(), userId)
                    .orElseThrow();
            if ("title".equals(change.what())) {
                row.setTitle(change.after());
            } else {
                row.setMechanism(change.after());
            }
            patternRepository.save(row);
        }
        return changes;
    }
}
