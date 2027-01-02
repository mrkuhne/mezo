package io.mrkuhne.mezo.feature.lifelog;

import io.mrkuhne.mezo.feature.character.repository.CharacterClaimRepository;
import io.mrkuhne.mezo.feature.character.repository.CharacterObservationRepository;
import io.mrkuhne.mezo.feature.companion.reflection.entity.EffectLinkEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.TestPlanEnvelope;
import io.mrkuhne.mezo.feature.companion.flags.entity.FlagPayloadEnvelope;
import io.mrkuhne.mezo.feature.companion.flags.service.FlagKey;
import io.mrkuhne.mezo.feature.companion.reflection.repository.EffectLinkRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEntity;
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentEntity;
import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import io.mrkuhne.mezo.support.populator.BoopBriefPopulator;
import io.mrkuhne.mezo.support.populator.CharacterReplyPopulator;
import io.mrkuhne.mezo.support.populator.CompanionMessagePopulator;
import io.mrkuhne.mezo.support.populator.DayReviewPopulator;
import io.mrkuhne.mezo.support.populator.ExperimentPopulator;
import io.mrkuhne.mezo.support.populator.FlagLogPopulator;
import io.mrkuhne.mezo.support.populator.PatternPopulator;
import io.mrkuhne.mezo.support.populator.PredictionPopulator;
import io.mrkuhne.mezo.support.populator.WeeklyReviewPopulator;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.EnumMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Consumer;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.test.context.TestComponent;

/** One example of everything Atlas concludes or writes, and the words it has to be told with (mezo-r36n9.585). */
@TestComponent
@RequiredArgsConstructor
public class FindingSamples {

    private final PatternPopulator patterns;
    private final EffectLinkRepository effects;
    private final CharacterReplyPopulator character;
    private final CharacterClaimRepository claims;
    private final CharacterObservationRepository observations;
    private final FlagLogPopulator flags;
    private final ExperimentPopulator experiments;
    private final PredictionPopulator predictions;
    private final BoopBriefPopulator briefs;
    private final DayReviewPopulator dayReviews;
    private final WeeklyReviewPopulator weeklyReviews;
    private final CompanionMessagePopulator messages;

    /** What each example has to say, whoever reads it. */
    static Map<FindingType, String> words() {
        var words = new EnumMap<FindingType, String>(FindingType.class);
        words.put(FindingType.PATTERN, "Késői edzés után kevesebbet alszol");
        words.put(FindingType.HYPOTHESIS, "Több lépés után nyugodtabb az este (2 bejött, 1 nem)");
        words.put(FindingType.EFFECT, "Edzésnapok: magasabb energiaszint (8 nap)");
        words.put(FindingType.CLAIM, "Minden reggel edz.");
        words.put(FindingType.OBSERVATION, "A reggeli edzés gyakori.");
        words.put(FindingType.SIGNAL, "Alvásadósság: ");
        words.put(FindingType.EXPERIMENT, "Teszt kísérlet");
        words.put(FindingType.PREDICTION, "Teszt predikció");
        words.put(FindingType.DAY_BRIEF, "Ma könnyebb nap jön.");
        words.put(FindingType.DAY_REVIEW, "Szolid nap volt, tartsd a ritmust.");
        words.put(FindingType.WEEKLY_REVIEW, "Teszt heti elemzés.");
        words.put(FindingType.MESSAGE, "Jó reggelt, hosszú nap jön.");
        return words;
    }

    Map<FindingType, Consumer<UUID>> findings(LocalDate today) {
        var samples = new EnumMap<FindingType, Consumer<UUID>>(FindingType.class);
        samples.put(FindingType.PATTERN, o -> pattern(o, PatternEntity.STATUS_CONFIRMED));
        samples.put(FindingType.HYPOTHESIS, o -> hypothesis(o, PatternEntity.STATUS_MONITORING));
        samples.put(FindingType.EFFECT, o -> effect(o, EffectLinkEntity.SUBJECT_EVENT, "edzes"));
        samples.put(FindingType.CLAIM, o -> {
            var claim = character.claim(o);
            claim.setObservedFrom(today.minusDays(20));
            claims.saveAndFlush(claim);
        });
        samples.put(FindingType.OBSERVATION, o -> {
            var observation = character.observation(o);
            observation.setDay(today);
            observations.saveAndFlush(observation);
        });
        samples.put(FindingType.SIGNAL, o -> flags.raise(o, FlagKey.SLEEP_DEBT, FlagKey.SOURCE_SWEEP,
            FlagPayloadEnvelope.sleepDebt(new FlagPayloadEnvelope.SleepDebt(7.5, 7, 7, 5.0, 6.5, Map.of()))));
        samples.put(FindingType.EXPERIMENT, o -> experiments.active(o, "sleep_avg",
            PredictionEntity.DIRECTION_UP, today.minusDays(2), 7));
        samples.put(FindingType.PREDICTION, o -> predictions.prediction(o, today.minusDays(2), "sleep_avg",
            PredictionEntity.DIRECTION_UP, PredictionEntity.STATUS_PENDING));
        samples.put(FindingType.DAY_BRIEF, o -> briefs.createBrief(o, today, """
            {"brief":[{"text":"Ma könnyebb nap jön."}],"tonightTip":"Tedd le a telefont tízkor.",\
            "nextMealTip":"Kerüljön mellé zöldség."}""", "hash"));
        samples.put(FindingType.DAY_REVIEW, o -> dayReviews.dayReview(o, today.minusDays(1), "hash", Instant.now()));
        samples.put(FindingType.WEEKLY_REVIEW, o -> weeklyReviews.weeklyReview(o, today.minusDays(8)));
        samples.put(FindingType.MESSAGE, o -> messages.createMessage(o, today, CompanionMessageEntity.KIND_MORNING,
            "Reggel", List.of("Jó reggelt, hosszú nap jön.")));
        return samples;
    }

    PatternEntity pattern(UUID owner, String status) {
        var pattern = patterns.createPattern(owner, "pair-" + UUID.randomUUID(), "Késői edzés után kevesebbet alszol");
        pattern.setStatus(status);
        return patterns.save(pattern);
    }

    PatternEntity hypothesis(UUID owner, String status) {
        var pattern = patterns.reflection(owner, new TestPlanEnvelope("steps", "stress", 0,
            TestPlanEnvelope.DIRECTION_NEGATIVE, 8, 3, 30), status);
        pattern.setTitle("Több lépés után nyugodtabb az este");
        pattern.setEvidenceHits(2);
        pattern.setEvidenceMisses(1);
        return patterns.save(pattern);
    }

    EffectLinkEntity effect(UUID owner, String kind, String key) {
        var effect = new EffectLinkEntity();
        effect.setCreatedBy(owner);
        effect.setSubjectKind(kind);
        effect.setSubjectKey(key);
        effect.setMetric(EffectLinkEntity.METRIC_ENERGY);
        effect.setCliffsDelta(new BigDecimal("0.600"));
        effect.setMeanDiff(new BigDecimal("1.50"));
        effect.setSubjectDays(8);
        effect.setComplementDays(20);
        effect.setStrengthBand("eros");
        effect.setConfidenceTier("kozepes");
        effect.setWindowDays(60);
        effect.setComputedAt(Instant.now());
        return effects.saveAndFlush(effect);
    }
}
