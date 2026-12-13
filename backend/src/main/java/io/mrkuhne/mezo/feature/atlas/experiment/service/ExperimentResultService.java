package io.mrkuhne.mezo.feature.atlas.experiment.service;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.api.dto.AtlasComparisonSide;
import io.mrkuhne.mezo.api.dto.AtlasDelta;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasExperimentMetricResult;
import io.mrkuhne.mezo.api.dto.AtlasExperimentOverlap;
import io.mrkuhne.mezo.api.dto.AtlasExperimentResultPayload;
import io.mrkuhne.mezo.api.dto.AtlasResponse;
import io.mrkuhne.mezo.api.dto.AtlasUncertainty;
import io.mrkuhne.mezo.api.dto.AtlasValue;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlocks;
import io.mrkuhne.mezo.feature.atlas.core.block.StandardBlockPayloads;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceBag;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasBlockComposer;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasLanguage;
import io.mrkuhne.mezo.feature.atlas.core.stats.AtlasStats;
import io.mrkuhne.mezo.feature.atlas.core.stats.UncertaintyRules;
import io.mrkuhne.mezo.feature.atlas.experiment.ExperimentStats;
import io.mrkuhne.mezo.feature.atlas.experiment.MetricLabels;
import io.mrkuhne.mezo.feature.atlas.experiment.config.ExperimentProperties;
import io.mrkuhne.mezo.feature.atlas.experiment.entity.AtlasExperimentDayEntity;
import io.mrkuhne.mezo.feature.atlas.experiment.entity.AtlasExperimentEntity;
import io.mrkuhne.mezo.feature.atlas.experiment.entity.ExperimentMetricsJson;
import io.mrkuhne.mezo.feature.atlas.experiment.repository.AtlasExperimentDayRepository;
import io.mrkuhne.mezo.feature.companion.service.MetricDomain;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.train.service.RecoveryPeriodService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The result of an Atlas experiment, computed from the owner's own series on every read: per metric the days before
 * against the days during, Cliff's delta with its band, outliers (and whether trimming them flips the verdict),
 * adherence, confounders and the verdict decided by code. Nothing a model wrote is a number.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_EXPERIMENT_SWITCH, FeaturesConfiguration.COMPANION_SWITCH},
    havingValue = "true")
public class ExperimentResultService {

    /** One metric's comparison, ready to render. */
    public record MetricStats(MetricKey key, String label, boolean primary, LocalDate baselineFrom, LocalDate baselineTo,
                              LocalDate duringFrom, LocalDate duringTo, List<Double> baseline, List<Double> during,
                              double baselineCoverage, double duringCoverage, Double delta, String magnitude, int outliers) {
        public Double baselineMean() {
            return AtlasStats.mean(baseline).isPresent() ? AtlasStats.mean(baseline).getAsDouble() : null;
        }

        public Double duringMean() {
            return AtlasStats.mean(during).isPresent() ? AtlasStats.mean(during).getAsDouble() : null;
        }
    }

    /** Everything the DTOs of one experiment are built from. */
    public record Computed(AtlasExperimentEntity experiment, String language, String status, String verdict, int followedDays,
                           int passedDays, double adherence, List<MetricStats> metrics, AtlasUncertainty dataQuality,
                           List<String> confounders, List<AtlasExperimentOverlap> overlaps, boolean outlierFlip,
                           LocalDate baselineFrom, LocalDate baselineTo) {
        public MetricStats primary() {
            return metrics.stream().filter(MetricStats::primary).findFirst().orElse(metrics.getFirst());
        }
    }

    private final ExperimentProperties properties;
    private final ExperimentSeriesReader series;
    private final ExperimentCatalogService catalog;
    private final AtlasExperimentDayRepository days;
    private final RecoveryPeriodService recovery;
    private final UncertaintyRules uncertaintyRules;
    /** Lazy: the composer collects every resolver, and the experiment resolver uses this service. */
    private final ObjectProvider<AtlasBlockComposer> composer;
    private final OwnerToday ownerToday;
    private final AtlasLanguage language;

    @Transactional(readOnly = true)
    public Computed compute(UUID owner, AtlasExperimentEntity e) {
        String lang = language.of(owner);
        LocalDate today = ownerToday.today();
        boolean aborted = e.is(AtlasExperimentEntity.STATUS_ABORTED);
        boolean running = e.is(AtlasExperimentEntity.STATUS_RUNNING) && !today.isAfter(e.to());
        String status = aborted ? "aborted" : running ? "running" : "completed";

        LocalDate duringFrom = e.from();
        LocalDate lastDay = aborted && e.getAbortedOn() != null ? min(e.getAbortedOn(), e.to()) : e.to();
        LocalDate duringTo = running ? min(today.minusDays(1), lastDay) : lastDay;
        LocalDate baselineFrom = e.from().minusDays(e.getBaselineDays());
        LocalDate baselineTo = e.from().minusDays(1);

        List<AtlasExperimentDayEntity> answered = days.findByExperimentIdAndCreatedByAndDeletedFalseOrderByDay(e.getId(), owner);
        LocalDate passedTo = running ? min(today, e.to()) : lastDay;
        int passed = (int) Math.max(0, java.time.temporal.ChronoUnit.DAYS.between(e.from(), passedTo) + 1);
        int followed = (int) answered.stream().filter(d -> d.isFollowed() && !d.getDay().isBefore(e.from())
            && !d.getDay().isAfter(passedTo)).count();
        double adherence = passed == 0 ? 0.0 : (double) followed / passed;

        List<MetricStats> stats = new ArrayList<>();
        String primaryKey = e.getMetrics().primary();
        for (ExperimentMetricsJson.Item item : e.getMetrics().itemsOrEmpty()) {
            MetricKey key = MetricLabels.parse(item.metric()).orElse(null);
            if (key == null) {
                continue;
            }
            stats.add(metricStats(owner, key, item.metric().equals(primaryKey), lang, baselineFrom, baselineTo, duringFrom, duringTo));
        }
        MetricStats primary = stats.stream().filter(MetricStats::primary).findFirst().orElse(stats.getFirst());

        ExperimentProperties p = properties;
        Double meanDiff = primary.baselineMean() == null || primary.duringMean() == null ? null
            : primary.duringMean() - primary.baselineMean();
        String verdict = ExperimentStats.verdict(running, aborted, adherence, primary.baseline().size(), primary.during().size(),
            primary.delta(), meanDiff, e.getExpectedDirection(), p.minSideDays(), p.minAdherence(), p.negligibleDelta(),
            AtlasStats.mannWhitneyP(primary.during(), primary.baseline()), p.alpha());

        // the same rules without the outliers: a verdict that flips is flagged, never silently decided either way
        List<Double> baseTrim = ExperimentStats.withoutOutliers(primary.baseline());
        List<Double> duringTrim = ExperimentStats.withoutOutliers(primary.during());
        Double trimDelta = ExperimentStats.cliffsDelta(duringTrim, baseTrim);
        Double trimMeanDiff = mean(duringTrim) == null || mean(baseTrim) == null ? null : mean(duringTrim) - mean(baseTrim);
        String trimmedVerdict = ExperimentStats.verdict(running, aborted, adherence, baseTrim.size(), duringTrim.size(),
            trimDelta, trimMeanDiff, e.getExpectedDirection(), p.minSideDays(), p.minAdherence(), p.negligibleDelta(),
            AtlasStats.mannWhitneyP(duringTrim, baseTrim), p.alpha());
        boolean flip = !running && !aborted && !verdict.equals(trimmedVerdict)
            && (primary.outliers() > 0);

        List<String> wireKeys = e.getMetrics().itemsOrEmpty().stream().map(ExperimentMetricsJson.Item::metric).toList();
        List<AtlasExperimentOverlap> overlaps = catalog.sharingWithin(owner, wireKeys, e.from(), e.to(), e.getId());
        List<String> confounders = confounders(owner, e, lang, primary, duringFrom, duringTo, baselineFrom, baselineTo, overlaps);

        List<String> reasons = new ArrayList<>();
        if (ExperimentStats.NOT_FOLLOWED.equals(verdict)) {
            reasons.add("not_followed");
        }
        if (!overlaps.isEmpty()) {
            reasons.add("overlapping");
        }
        if (!confounders.isEmpty()) {
            reasons.add("confounded");
        }
        if (flip) {
            reasons.add("outliers");
        }
        if (selfReported(primary.key())) {
            reasons.add("self_reported");
        }
        int sample = Math.min(primary.baseline().size(), primary.during().size());
        double coverage = Math.min(primary.baselineCoverage(), primary.duringCoverage());
        AtlasUncertainty quality = uncertaintyRules.of(sample, coverage, reasons.toArray(String[]::new));
        quality.setNote(qualityNote(quality, verdict, lang));

        return new Computed(e, lang, status, verdict, followed, passed, adherence, stats, quality, confounders,
            overlaps, flip, baselineFrom, baselineTo);
    }

    /** The typed payload of the {@code experiment_result} block. */
    public AtlasExperimentResultPayload payload(Computed c) {
        AtlasExperimentEntity e = c.experiment();
        List<AtlasExperimentMetricResult> metrics = new ArrayList<>();
        for (MetricStats m : c.metrics()) {
            metrics.add(metricResult(m, c.language(), e.getExpectedDirection()));
        }
        return AtlasExperimentResultPayload.builder()
            .experimentId(e.getId())
            .title(cut(e.getTitle(), 120))
            .hypothesis(cut(e.getHypothesis(), 400))
            .from(e.from())
            .to(e.to())
            .verdict(c.verdict())
            .adherence(BigDecimal.valueOf(Math.min(1.0, c.adherence())).setScale(2, RoundingMode.HALF_UP))
            .metrics(metrics.stream().limit(6).collect(java.util.stream.Collectors.toCollection(ArrayList::new)))
            .confounders(new ArrayList<>(c.confounders().stream().map(s -> cut(s, 160)).toList()))
            .decision(e.getDecision() == null ? "none" : e.getDecision())
            .build();
    }

    /** The typed answer: one {@code experiment_result} block with its evidence and uncertainty, validated by the composer. */
    public AtlasResponse view(Computed c) {
        EvidenceBag bag = new EvidenceBag();
        AtlasExperimentEntity e = c.experiment();
        bag.add(EvidenceRefs.experiment(e.getId(), cut(e.getTitle(), 200)));
        if (e.getSourcePatternId() != null) {
            bag.add(EvidenceRefs.pattern(e.getSourcePatternId(), "en".equals(c.language()) ? "The discovery it tests" : "A vizsgált felfedezés"));
        }
        LocalDate to = c.metrics().isEmpty() || c.metrics().getFirst().duringTo().isBefore(e.from()) ? e.to() : c.metrics().getFirst().duringTo();
        for (MetricStats m : c.metrics()) {
            bag.add(EvidenceRefs.metric(m.key(), c.baselineFrom(), to, m.label()));
        }
        AtlasBlock block = AtlasBlocks.of(StandardBlockPayloads.EXPERIMENT_RESULT, cut(e.getTitle(), 120), fallback(c),
            payload(c), bag.all(), c.dataQuality());
        return composer.getObject().wrap(List.of(block), bag.all());
    }

    /** A short sentence for a model or a caller that cannot render the block. */
    public String digest(Computed c) {
        return c.experiment().getTitle() + ": " + c.verdict() + ", " + Math.round(c.adherence() * 100) + " %";
    }

    private MetricStats metricStats(UUID owner, MetricKey key, boolean primary, String lang, LocalDate baselineFrom,
                                    LocalDate baselineTo, LocalDate duringFrom, LocalDate duringTo) {
        Map<LocalDate, Double> base = series.series(owner, key, baselineFrom, baselineTo);
        Map<LocalDate, Double> dur = duringTo.isBefore(duringFrom) ? Map.of() : series.series(owner, key, duringFrom, duringTo);
        List<Double> baseValues = new ArrayList<>(base.values());
        List<Double> duringValues = new ArrayList<>(dur.values());
        Double delta = ExperimentStats.cliffsDelta(duringValues, baseValues);
        int outliers = AtlasStats.outliers(baseValues).size() + AtlasStats.outliers(duringValues).size();
        int duringDays = (int) Math.max(1, java.time.temporal.ChronoUnit.DAYS.between(duringFrom, duringTo) + 1);
        int baselineDays = (int) (java.time.temporal.ChronoUnit.DAYS.between(baselineFrom, baselineTo) + 1);
        return new MetricStats(key, MetricLabels.of(key, lang), primary, baselineFrom, baselineTo, duringFrom, duringTo,
            baseValues, duringValues, Math.min(1.0, (double) baseValues.size() / baselineDays),
            Math.min(1.0, (double) duringValues.size() / duringDays), delta,
            ExperimentStats.magnitude(delta, properties.negligibleDelta()), outliers);
    }

    private AtlasExperimentMetricResult metricResult(MetricStats m, String lang, String expectedDirection) {
        boolean en = "en".equals(lang);
        Double bm = m.baselineMean();
        Double dm = m.duringMean();
        AtlasDelta difference = null;
        if (bm != null && dm != null) {
            double diff = dm - bm;
            Double percent = bm == 0.0 ? null : diff / Math.abs(bm) * 100.0;
            difference = AtlasDelta.builder()
                .value(decimal(diff))
                .percent(percent == null ? null : decimal(percent))
                .formatted(signed(diff, lang) + (percent == null ? "" : " (" + signed(percent, lang) + " %)"))
                .direction(Math.abs(diff) < 1e-9 ? "flat" : diff > 0 ? "up" : "down")
                .comparedTo(en ? "the days before" : "az előtte lévő napok").build();
        }
        return AtlasExperimentMetricResult.builder()
            .metric(m.key().wireKey())
            .label(m.label())
            .baseline(side(en ? "Before" : "Előtte", m.baselineFrom(), m.baselineTo(), bm, m.baseline().size(), lang))
            .during(side(en ? "During" : "Alatta", m.duringFrom(), m.duringTo().isBefore(m.duringFrom()) ? m.duringFrom() : m.duringTo(),
                dm, m.during().size(), lang))
            .difference(difference)
            .effectSize(m.delta() == null ? null : decimal(m.delta()))
            .magnitude(m.magnitude())
            .outliers(m.outliers())
            .build();
    }

    private static AtlasComparisonSide side(String label, LocalDate from, LocalDate to, Double mean, int n, String lang) {
        return AtlasComparisonSide.builder().label(label).from(from).to(to)
            .value(AtlasValue.builder().value(mean == null ? null : decimal(mean)).formatted(mean == null ? "-" : plain(mean, lang)).build())
            .sampleSize(n).build();
    }

    private List<String> confounders(UUID owner, AtlasExperimentEntity e, String lang, MetricStats primary, LocalDate duringFrom,
                                     LocalDate duringTo, LocalDate baselineFrom, LocalDate baselineTo,
                                     List<AtlasExperimentOverlap> overlaps) {
        boolean en = "en".equals(lang);
        List<String> out = new ArrayList<>();
        int recoveryDays = recovery.protectedDates(owner, baselineFrom, duringTo.isBefore(duringFrom) ? duringFrom : duringTo).size();
        if (recoveryDays > 0) {
            out.add(en ? recoveryDays + " recovery-period days fall in the compared period."
                : recoveryDays + " kímélő nap esik az összehasonlított időszakba.");
        }
        for (AtlasExperimentOverlap o : overlaps.stream().limit(3).toList()) {
            out.add(en ? "Another experiment watched the same thing at the same time: " + o.getTitle()
                : "Egy másik kísérlet is ugyanezt figyelte egy időben: " + o.getTitle());
        }
        if (primary.key() != MetricKey.COMBINED_LOAD_MIN && primary.key().domain() != MetricDomain.TRAIN) {
            List<Double> loadBase = new ArrayList<>(series.series(owner, MetricKey.COMBINED_LOAD_MIN, baselineFrom, baselineTo).values());
            List<Double> loadDuring = duringTo.isBefore(duringFrom) ? List.of()
                : new ArrayList<>(series.series(owner, MetricKey.COMBINED_LOAD_MIN, duringFrom, duringTo).values());
            Double b = mean(loadBase);
            Double d = mean(loadDuring);
            if (b != null && d != null && b > 0 && loadBase.size() >= 3 && loadDuring.size() >= 3
                && Math.abs(d - b) / b > properties.loadChangeShare()) {
                long pct = Math.round((d - b) / b * 100.0);
                out.add(en ? "Your training load changed by " + signedInt(pct) + " % between the two periods."
                    : "Az edzésterhelésed " + signedInt(pct) + " %-kal változott a két időszak között.");
            }
        }
        return out;
    }

    private static boolean selfReported(MetricKey key) {
        String name = key.name();
        return name.startsWith("CHECKIN_") || name.startsWith("TEXT_") || key == MetricKey.SLEEP_QUALITY
            || key == MetricKey.MEAL_SCORE || key == MetricKey.GYM_WORKLOAD || key == MetricKey.GYM_JOINT_PAIN
            || key == MetricKey.TRAINING_RPE;
    }

    private static String qualityNote(AtlasUncertainty quality, String verdict, String lang) {
        boolean en = "en".equals(lang);
        if (ExperimentStats.RUNNING.equals(verdict)) {
            return en ? "Still running: this is the picture so far, not a result." : "Még fut: ez az eddigi kép, nem végeredmény.";
        }
        if (ExperimentStats.INSUFFICIENT_DATA.equals(verdict) || "insufficient".equals(quality.getLevel())) {
            return en ? "Too few days with data to say anything." : "Túl kevés a nap adattal ahhoz, hogy bármit mondjunk.";
        }
        if ("high".equals(quality.getLevel())) {
            return en ? "Thin or patchy data: read this as a hint only." : "Kevés vagy hiányos adat: csak jelzésnek érdemes venni.";
        }
        if (ExperimentStats.NOT_FOLLOWED.equals(verdict)) {
            return en ? "The protocol was followed on too few days to judge." : "A protokollt túl kevés napon tartottad, így nem ítélhető meg.";
        }
        return en ? "One personal experiment: it shows what happened to you, not a rule." : "Egyetlen személyes kísérlet: azt mutatja, mi történt veled, nem szabályt.";
    }

    private String fallback(Computed c) {
        boolean en = "en".equals(c.language());
        String verdict = verdictWord(c.verdict(), en);
        StringBuilder sb = new StringBuilder(en ? "Experiment: " : "Kísérlet: ").append(cut(c.experiment().getTitle(), 120))
            .append(". ").append(en ? "Result: " : "Eredmény: ").append(verdict).append('.');
        for (MetricStats m : c.metrics().stream().limit(3).toList()) {
            if (m.baselineMean() != null && m.duringMean() != null) {
                sb.append(' ').append(m.label()).append(": ").append(plain(m.baselineMean(), c.language())).append(" -> ")
                    .append(plain(m.duringMean(), c.language())).append('.');
            }
        }
        return cut(sb.toString(), 1150);
    }

    static String verdictWord(String verdict, boolean en) {
        return switch (verdict) {
            case "running" -> en ? "still running" : "még fut";
            case "supported" -> en ? "the data goes with the hypothesis" : "az adat egybevág a feltevéssel";
            case "not_supported" -> en ? "the data goes against the hypothesis" : "az adat ellentmond a feltevésnek";
            case "no_change" -> en ? "no clear change" : "nincs érdemi változás";
            case "insufficient_data" -> en ? "too little data" : "túl kevés adat";
            case "not_followed" -> en ? "the protocol was not followed enough" : "a protokollt nem tartottad eléggé";
            case "aborted" -> en ? "stopped early" : "idő előtt leállítva";
            default -> en ? "no clear answer" : "nincs egyértelmű válasz";
        };
    }

    private static Double mean(List<Double> values) {
        return AtlasStats.mean(values).isPresent() ? AtlasStats.mean(values).getAsDouble() : null;
    }

    private static LocalDate min(LocalDate a, LocalDate b) {
        return a.isBefore(b) ? a : b;
    }

    private static BigDecimal decimal(double v) {
        return BigDecimal.valueOf(v).setScale(3, RoundingMode.HALF_UP);
    }

    static String plain(double v, String lang) {
        Locale locale = "en".equals(lang) ? Locale.ENGLISH : Locale.forLanguageTag("hu");
        return String.format(locale, Math.abs(v) >= 100 ? "%.0f" : "%.1f", v);
    }

    static String signed(double v, String lang) {
        return (v > 0 ? "+" : "") + plain(v, lang);
    }

    private static String signedInt(long v) {
        return (v > 0 ? "+" : "") + v;
    }

    private static String cut(String s, int max) {
        return s == null ? "" : s.length() <= max ? s : s.substring(0, max - 1) + "…";
    }
}
