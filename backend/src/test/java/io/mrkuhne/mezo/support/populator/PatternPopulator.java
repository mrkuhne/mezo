package io.mrkuhne.mezo.support.populator;

import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEvidenceEnvelope;
import io.mrkuhne.mezo.feature.companion.entity.TestPlanEnvelope;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.test.context.TestComponent;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

/** Test data factory for {@code pattern} rows (V3.1). */
@TestComponent
@RequiredArgsConstructor
public class PatternPopulator {

    private final PatternRepository patternRepository;

    /** The plain wording (mezo-r36n9.403) of the sleep-quality → RPE pair at r = -0.55, n = 12. */
    public static final String PLAIN_TITLE = "A jobb alvás után érezhetően könnyebbnek érződött az edzés.";
    public static final String PLAIN_MECHANISM =
            "A rosszabb alvás másnap nehezebbnek érződő edzést hozhat. 12 nap adatából, az elmúlt 60 napból.";

    /** Any valid statistical pattern (proposed, unique pair key). */
    public PatternEntity statistical(UUID createdBy) {
        return statistical(createdBy, "pair-" + UUID.randomUUID().toString().substring(0, 8),
                PatternEntity.STATUS_PROPOSED);
    }

    public PatternEntity statistical(UUID createdBy, String pairKey, String status) {
        PatternEntity entity = new PatternEntity();
        entity.setCreatedBy(createdBy);
        entity.setKind(PatternEntity.KIND_STATISTICAL);
        entity.setPairKey(pairKey);
        entity.setCategory("physiology");
        entity.setCategoryLabel("Fiziológia");
        entity.setTitle(PLAIN_TITLE);
        entity.setMechanism(PLAIN_MECHANISM);
        entity.setEvidence(new PatternEvidenceEnvelope(List.of("r=-0.55", "n=12 nap")));
        entity.setR(new BigDecimal("-0.5500"));
        entity.setN(12);
        entity.setP(new BigDecimal("0.064000"));
        entity.setStatus(status);
        return patternRepository.saveAndFlush(entity);
    }

    /** Proposed pattern with a caller-chosen pair key/title (W2.2 promotion tests) — status/r/n
     *  default to {@code statistical}'s and are mutated + re-{@link #save} by the caller. */
    public PatternEntity createPattern(UUID createdBy, String pairKey, String title) {
        PatternEntity entity = new PatternEntity();
        entity.setCreatedBy(createdBy);
        entity.setKind(PatternEntity.KIND_STATISTICAL);
        entity.setPairKey(pairKey);
        entity.setCategory("physiology");
        entity.setCategoryLabel("Fiziológia");
        entity.setTitle(title);
        entity.setMechanism(title);
        entity.setEvidence(new PatternEvidenceEnvelope(List.of("r=-0.55", "n=12 nap")));
        entity.setR(new BigDecimal("-0.5500"));
        entity.setN(12);
        entity.setP(new BigDecimal("0.064000"));
        entity.setStatus(PatternEntity.STATUS_PROPOSED);
        return patternRepository.saveAndFlush(entity);
    }

    /** Reflexió S2 (mezo-eq85.2): a self-proposed hypothesis row carrying a falsifiable test plan
     *  — the shape {@code HypothesisEvaluationService} evaluates every night. */
    public PatternEntity reflection(UUID createdBy, TestPlanEnvelope plan, String status) {
        String key = TestPlanEnvelope.key(plan);
        PatternEntity entity = new PatternEntity();
        entity.setCreatedBy(createdBy);
        entity.setKind(PatternEntity.KIND_REFLECTION);
        entity.setPairKey(key);
        entity.setHypothesisKey(key);
        entity.setCategory("trigger");
        entity.setCategoryLabel("Trigger");
        entity.setTitle("Teszt: " + plan.seriesA() + " → " + plan.seriesB());
        entity.setMechanism("Reflexió S2 teszt-terv.");
        entity.setEvidence(new PatternEvidenceEnvelope(List.of("teszt-terv")));
        entity.setTestPlan(plan);
        entity.setOrigin(PatternEntity.ORIGIN_NIGHTLY_REFLECTION);
        entity.setStatus(status);
        return patternRepository.saveAndFlush(entity);
    }

    /** S2 (mezo-d6ivw.2): a PLAN-LESS reflection-owned row — {@code kind=reflection} so
     *  {@code ReflectionReplyService}'s {@code isReflectionOwned} filter accepts it, but no
     *  {@link TestPlanEnvelope} to build a key from ({@link #reflection} would NPE on a null
     *  plan trying to key it). The user's confirm on a row like this is terminal — nothing
     *  left to measure. */
    public PatternEntity reflectionNoPlan(UUID createdBy, String status) {
        PatternEntity entity = new PatternEntity();
        entity.setCreatedBy(createdBy);
        entity.setKind(PatternEntity.KIND_REFLECTION);
        entity.setPairKey("reflection-no-plan-" + UUID.randomUUID());
        entity.setCategory("trigger");
        entity.setCategoryLabel("Trigger");
        entity.setTitle("Teszt: terv nélküli észrevétel");
        entity.setMechanism("Reflexió S2 teszt, terv nélkül.");
        entity.setEvidence(new PatternEvidenceEnvelope(List.of("teszt-terv-nelkul")));
        entity.setOrigin(PatternEntity.ORIGIN_NIGHTLY_REFLECTION);
        entity.setStatus(status);
        return patternRepository.saveAndFlush(entity);
    }

    /** Re-persists a caller-mutated pattern (W2.2: flip status/r/n after {@link #createPattern}). */
    public PatternEntity save(PatternEntity entity) {
        return patternRepository.saveAndFlush(entity);
    }
}
