package io.mrkuhne.mezo.feature.atlas.discovery.service;

import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.atlas.core.stats.AtlasStats;
import io.mrkuhne.mezo.feature.atlas.discovery.config.DiscoveryProperties;
import io.mrkuhne.mezo.feature.atlas.experiment.MetricLabels;
import io.mrkuhne.mezo.feature.atlas.experiment.service.ExperimentSeriesReader;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.TestPlanEnvelope;
import io.mrkuhne.mezo.feature.companion.reflection.service.EffectLinkCalculator;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.feature.companion.service.MetricValueKind;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.companion.service.PatternGate;
import io.mrkuhne.mezo.feature.companion.service.PearsonCorrelation;
import io.mrkuhne.mezo.feature.daymarker.entity.DayMarkerEntity;
import io.mrkuhne.mezo.feature.daymarker.repository.DayMarkerRepository;
import io.mrkuhne.mezo.feature.train.service.RecoveryPeriodService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.EnumMap;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.TreeMap;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The statistics of Discoveries 2.0, recomputed in Java from the owner's day series on every read (nothing a model wrote
 * is a number): the pair's association over the pattern's window, with the pattern engine's own gate and Pearson maths,
 * a Fisher-z interval, Cliff's delta for a yes/no first variable, the Benjamini-Hochberg correction across every pair
 * tested for the owner in the same window, and the confounder check by partial correlation.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_DISCOVERY_SWITCH, FeaturesConfiguration.COMPANION_SWITCH},
    havingValue = "true")
public class DiscoveryStatsService {

    static final Set<String> LISTED_STATUSES = Set.of(PatternEntity.STATUS_PROPOSED, PatternEntity.STATUS_MONITORING,
        PatternEntity.STATUS_CONFIRMED);

    /** One day on which both variables have a value (x on {@code day}, y read {@code lag} days later). */
    public record Aligned(LocalDate day, double x, double y) {
    }

    /** One third variable checked against the pair. */
    public record Confounder(String token, String label, double partial, boolean weakens, String note) {
    }

    /** The recomputed statistics of one pattern row. */
    public record Fit(PatternEntity pattern, MetricKey x, MetricKey y, int lag, LocalDate from, LocalDate to,
                      List<Aligned> points, int n, double coverage, double r, double p, String measure, double effect,
                      Double low, Double high, String magnitude, String direction, boolean survives, int testedTogether) {
        public int windowDays() {
            return (int) (java.time.temporal.ChronoUnit.DAYS.between(from, to) + 1);
        }
    }

    /** The pair's association on the days all three variables have a value, and the same with the third held constant. */
    private record Partial(double raw, double value) {
    }

    /** A computed fit and whether its effect is too small to list (it still counts in the correction family). */
    private record Computed(Fit fit, boolean tooSmall) {
    }

    private record Pair(PatternEntity pattern, MetricKey x, MetricKey y, TestPlanEnvelope plan) {
    }

    private final PatternRepository patterns;
    private final ExperimentSeriesReader series;
    private final DiscoveryProperties properties;
    private final OwnerToday ownerToday;
    private final RecoveryPeriodService recovery;
    private final DayMarkerRepository dayMarkers;
    private final AtlasDataUseService dataUse;

    /**
     * Every pattern row of the owner that can be examined (a test plan over two known metrics, not trivial, a data domain
     * Atlas may read) with its recomputed statistics, the live ones only, corrected for multiple comparisons together.
     */
    @Transactional(readOnly = true)
    public List<Fit> fitAll(UUID owner) {
        return fitAll(owner, (UUID) null);
    }

    /**
     * As {@link #fitAll(UUID)}, and also the row {@code alsoPattern} even when its status is not listed (the verdict answer
     * needs a row it just rejected). The correction family is the listed statuses; the extra row, when it is not in that
     * family, is corrected together with it so its flag is read against the same family.
     */
    @Transactional(readOnly = true)
    public List<Fit> fitAll(UUID owner, UUID alsoPattern) {
        List<Pair> pairs = new ArrayList<>();
        for (PatternEntity p : patterns.findByCreatedByAndDeletedFalseOrderByLastDetectedAtDesc(owner)) {
            if (pairs.size() >= properties.maxScanned()) {
                break;
            }
            pair(owner, p, alsoPattern).ifPresent(pairs::add);
        }
        LocalDate to = ownerToday.today().minusDays(1);
        Map<MetricKey, Map<LocalDate, Double>> cache = new EnumMap<>(MetricKey.class);
        int maxLag = pairs.stream().mapToInt(pr -> pr.plan().lagDays()).max().orElse(0);
        int maxWindow = pairs.stream().mapToInt(pr -> pr.plan().windowDays()).max().orElse(60);
        LocalDate widest = to.minusDays(maxWindow - 1L);
        List<Computed> raw = new ArrayList<>();
        for (Pair pr : pairs) {
            LocalDate from = to.minusDays(pr.plan().windowDays() - 1L);
            // x is read up to yesterday; y up to yesterday too (today is an incomplete day), so a lagged pair loses its last days
            Map<LocalDate, Double> xs = window(cache(owner, cache, pr.x(), widest, to), from, to);
            Map<LocalDate, Double> ys = window(cache(owner, cache, pr.y(), widest, to),
                from.plusDays(pr.plan().lagDays()), to);
            fit(pr, from, to, xs, ys).ifPresent(raw::add);
        }
        if (raw.isEmpty()) {
            return List.of();
        }
        // every pair with a computable p takes part in the correction, also the ones too small to list
        double[] ps = raw.stream().mapToDouble(c -> c.fit().p()).toArray();
        boolean[] survive = AtlasStats.benjaminiHochberg(ps, properties.fdrQ());
        List<Fit> out = new ArrayList<>();
        for (int i = 0; i < raw.size(); i++) {
            if (raw.get(i).tooSmall()) {
                continue;
            }
            Fit f = raw.get(i).fit();
            out.add(new Fit(f.pattern(), f.x(), f.y(), f.lag(), f.from(), f.to(), f.points(), f.n(), f.coverage(), f.r(),
                f.p(), f.measure(), f.effect(), f.low(), f.high(), f.magnitude(), f.direction(), survive[i], raw.size()));
        }
        return out;
    }

    /** Third variables that might explain the pair, each checked by partial correlation over the days all three have a value. */
    @Transactional(readOnly = true)
    public List<Confounder> confounders(UUID owner, Fit fit, String lang) {
        Map<LocalDate, Double> xs = new LinkedHashMap<>();
        Map<LocalDate, Double> ys = new LinkedHashMap<>();
        for (Aligned a : fit.points()) {
            xs.put(a.day(), a.x());
            ys.put(a.day(), a.y());
        }
        List<Confounder> out = new ArrayList<>();
        Set<String> seen = new LinkedHashSet<>();
        for (String token : properties.confounders().getOrDefault(domainName(fit), List.of())) {
            if (!seen.add(token)) {
                continue;
            }
            Optional<Map<LocalDate, Double>> z = confounderSeries(owner, token, fit);
            if (z.isEmpty()) {
                continue;
            }
            partial(xs, ys, z.get()).ifPresent(partial -> {
                boolean weakens = weakens(partial.raw(), partial.value());
                String label = label(token, lang);
                out.add(new Confounder(token, label, partial.value(), weakens,
                    io.mrkuhne.mezo.feature.atlas.discovery.DiscoveryTexts.confounderNote(label, weakens, partial.value(), partial.raw(), lang)));
            });
        }
        out.sort((a, b) -> Boolean.compare(b.weakens(), a.weakens()));
        return out.size() > 5 ? out.subList(0, 5) : out;
    }

    /** Does the pair look different in the two halves of the window (a sign flip or a big shift)? */
    public boolean recentChange(Fit fit) {
        List<Aligned> pts = new TreeMap<LocalDate, Aligned>(fit.points().stream()
            .collect(java.util.stream.Collectors.toMap(Aligned::day, a -> a, (a, b) -> a))).values().stream().toList();
        int half = pts.size() / 2;
        if (half < 5) {
            return false;
        }
        Optional<PearsonCorrelation.Result> first = correlate(pts.subList(0, half));
        Optional<PearsonCorrelation.Result> second = correlate(pts.subList(half, pts.size()));
        if (first.isEmpty() || second.isEmpty()) {
            return false;
        }
        double r1 = first.get().r();
        double r2 = second.get().r();
        return (Math.signum(r1) != Math.signum(r2) && Math.abs(r1) > 0.2 && Math.abs(r2) > 0.2) || Math.abs(r1 - r2) > 0.5;
    }

    // -------------------------------------------------------------------------------------------------------------

    private Optional<Pair> pair(UUID owner, PatternEntity p, UUID alsoPattern) {
        boolean extra = alsoPattern != null && alsoPattern.equals(p.getId());
        if (!(extra || LISTED_STATUSES.contains(p.getStatus())) || p.isForgotten() || p.isDrift() || p.getTestPlan() == null) {
            return Optional.empty();
        }
        TestPlanEnvelope plan = p.getTestPlan();
        if (TestPlanEnvelope.isTrivial(plan) || trivialConfigured(plan)) {
            return Optional.empty();
        }
        Optional<MetricKey> x = MetricLabels.parse(plan.seriesA());
        Optional<MetricKey> y = MetricLabels.parse(plan.seriesB());
        if (x.isEmpty() || y.isEmpty() || !series.allowed(owner, x.get()) || !series.allowed(owner, y.get())) {
            return Optional.empty();
        }
        return Optional.of(new Pair(p, x.get(), y.get(), plan));
    }

    private boolean trivialConfigured(TestPlanEnvelope plan) {
        String a = plan.seriesA().trim().toLowerCase(Locale.ROOT);
        String b = plan.seriesB().trim().toLowerCase(Locale.ROOT);
        return properties.trivialPairs().stream().anyMatch(t -> {
            String[] parts = t.split("\\|");
            return parts.length == 2 && ((parts[0].equals(a) && parts[1].equals(b)) || (parts[0].equals(b) && parts[1].equals(a)));
        });
    }

    private Map<LocalDate, Double> cache(UUID owner, Map<MetricKey, Map<LocalDate, Double>> cache, MetricKey key,
                                         LocalDate from, LocalDate to) {
        return cache.computeIfAbsent(key, k -> series.series(owner, k, from, to));
    }

    private static Map<LocalDate, Double> window(Map<LocalDate, Double> source, LocalDate from, LocalDate to) {
        return PatternGate.window(source, from, to);
    }

    private Optional<Computed> fit(Pair pr, LocalDate from, LocalDate to, Map<LocalDate, Double> xs, Map<LocalDate, Double> ys) {
        TestPlanEnvelope plan = pr.plan();
        PatternGate.Outcome outcome = PatternGate.evaluate(xs, ys, plan.lagDays(), plan.minN(), plan.minGroupN(),
            pr.x().valueKind());
        if (outcome.verdict() != PatternGate.Verdict.LIVE) {
            return Optional.empty();
        }
        List<Aligned> points = new ArrayList<>();
        new TreeMap<>(xs).forEach((day, x) -> {
            Double y = ys.get(day.plusDays(plan.lagDays()));
            if (y != null) {
                points.add(new Aligned(day, x, y));
            }
        });
        PearsonCorrelation.Result result = outcome.result();
        int windowDays = (int) (java.time.temporal.ChronoUnit.DAYS.between(from, to) + 1);
        double coverage = Math.min(1.0, (double) points.size() / windowDays);

        String measure = "pearson_r";
        double effect = result.r();
        Double low = null;
        Double high = null;
        String magnitude = pearsonMagnitude(result.r());
        if (pr.x().valueKind() == MetricValueKind.BINARY) {
            Set<LocalDate> subject = new LinkedHashSet<>();
            Map<LocalDate, Double> yByDay = new LinkedHashMap<>();
            points.forEach(a -> {
                yByDay.put(a.day(), a.y());
                if (a.x() == 1.0) {
                    subject.add(a.day());
                }
            });
            Optional<EffectLinkCalculator.Effect> cliff = EffectLinkCalculator.compute(subject, yByDay);
            if (cliff.isPresent()) {
                measure = "cliffs_delta";
                effect = cliff.get().cliffsDelta();
                magnitude = cliffMagnitude(effect);
            }
        }
        if ("pearson_r".equals(measure)) {
            Optional<double[]> interval = AtlasStats.correlationInterval(result.r(), result.n(), properties.intervalLevel());
            if (interval.isPresent()) {
                low = interval.get()[0];
                high = interval.get()[1];
            }
        }
        boolean tooSmall = Math.abs(effect) < properties.minAbsEffect();
        String direction = Math.abs(effect) < 1e-9 ? "none" : effect > 0 ? "positive" : "negative";
        return Optional.of(new Computed(new Fit(pr.pattern(), pr.x(), pr.y(), plan.lagDays(), from, to, points, points.size(),
            coverage, result.r(), result.p(), measure, effect, low, high, magnitude, direction, false, 0), tooSmall));
    }

    private String pearsonMagnitude(double r) {
        double a = Math.abs(r);
        DiscoveryProperties.Magnitude m = properties.magnitude();
        return a < m.negligible() ? "negligible" : a < m.small() ? "small" : a < m.medium() ? "medium" : "large";
    }

    private static String cliffMagnitude(double delta) {
        double a = Math.abs(delta);
        return a < EffectLinkCalculator.NEGLIGIBLE ? "negligible" : a < EffectLinkCalculator.SMALL ? "small"
            : a < EffectLinkCalculator.MEDIUM ? "medium" : "large";
    }

    private String domainName(Fit fit) {
        String name = fit.x().domain().name().toLowerCase(Locale.ROOT);
        return properties.confounders().containsKey(name) ? name : "other";
    }

    private Optional<Map<LocalDate, Double>> confounderSeries(UUID owner, String token, Fit fit) {
        switch (token) {
            case "recovery_days": {
                if (!dataUse.allowed(owner, "recovery")) {
                    return Optional.empty();
                }
                Set<LocalDate> protectedDays = recovery.protectedDates(owner, fit.from(), fit.to());
                return protectedDays.isEmpty() ? Optional.empty() : Optional.of(binary(fit, protectedDays));
            }
            case "alcohol_days":
            case "caffeine_days": {
                if (!dataUse.allowed(owner, "nutrition")) {
                    return Optional.empty();
                }
                String kind = token.startsWith("alcohol") ? "ALCOHOL" : "CAFFEINE";
                List<DayMarkerEntity> rows = dayMarkers
                    .findByCreatedByAndMarkerDateBetweenAndDeletedFalseOrderByMarkerDateAscKindAsc(owner, fit.from(), fit.to());
                Set<LocalDate> marked = new LinkedHashSet<>();
                boolean any = false;
                for (DayMarkerEntity m : rows) {
                    if (kind.equals(m.getKind())) {
                        any = true;
                        if (m.getCount() != null && m.getCount() > 0) {
                            marked.add(m.getMarkerDate());
                        }
                    }
                }
                return any ? Optional.of(binary(fit, marked)) : Optional.empty();
            }
            default: {
                Optional<MetricKey> key = MetricLabels.parse(token);
                if (key.isEmpty() || key.get() == fit.x() || key.get() == fit.y() || !series.allowed(owner, key.get())) {
                    return Optional.empty();
                }
                Map<LocalDate, Double> z = series.series(owner, key.get(), fit.from(), fit.to());
                return z.isEmpty() ? Optional.empty() : Optional.of(z);
            }
        }
    }

    private static Map<LocalDate, Double> binary(Fit fit, Set<LocalDate> marked) {
        Map<LocalDate, Double> out = new LinkedHashMap<>();
        for (LocalDate d = fit.from(); !d.isAfter(fit.to()); d = d.plusDays(1)) {
            out.put(d, marked.contains(d) ? 1.0 : 0.0);
        }
        return out;
    }

    private Optional<Partial> partial(Map<LocalDate, Double> xs, Map<LocalDate, Double> ys, Map<LocalDate, Double> zs) {
        List<double[]> triples = new ArrayList<>();
        xs.forEach((day, x) -> {
            Double y = ys.get(day);
            Double z = zs.get(day);
            if (y != null && z != null) {
                triples.add(new double[] {x, y, z});
            }
        });
        if (triples.size() < 8) {
            return Optional.empty();
        }
        double[] x = triples.stream().mapToDouble(t -> t[0]).toArray();
        double[] y = triples.stream().mapToDouble(t -> t[1]).toArray();
        double[] z = triples.stream().mapToDouble(t -> t[2]).toArray();
        Optional<PearsonCorrelation.Result> rxy = PearsonCorrelation.correlate(x, y);
        Optional<PearsonCorrelation.Result> rxz = PearsonCorrelation.correlate(x, z);
        Optional<PearsonCorrelation.Result> ryz = PearsonCorrelation.correlate(y, z);
        if (rxy.isEmpty() || rxz.isEmpty() || ryz.isEmpty()) {
            return Optional.empty();
        }
        // the raw association on the same days, so the comparison is like for like
        double raw = rxy.get().r();
        java.util.OptionalDouble partial = AtlasStats.partialCorrelation(raw, rxz.get().r(), ryz.get().r());
        return partial.isPresent() ? Optional.of(new Partial(raw, partial.getAsDouble())) : Optional.empty();
    }

    /** The association shrank by more than the configured share of itself, or changed sign. */
    boolean weakens(double rawR, double partial) {
        if (Math.abs(rawR) < 1e-9) {
            return false;
        }
        boolean flipped = Math.signum(partial) != Math.signum(rawR) && Math.abs(partial) > 0.05;
        return flipped || Math.abs(partial) < Math.abs(rawR) * (1.0 - properties.weakenShare());
    }

    private static Optional<PearsonCorrelation.Result> correlate(List<Aligned> pts) {
        return PearsonCorrelation.correlate(pts.stream().mapToDouble(Aligned::x).toArray(),
            pts.stream().mapToDouble(Aligned::y).toArray());
    }

    private String label(String token, String lang) {
        return MetricLabels.parse(token).map(k -> MetricLabels.of(k, lang))
            .orElseGet(() -> io.mrkuhne.mezo.feature.atlas.discovery.DiscoveryTexts.marker(token, lang));
    }
}
