package io.mrkuhne.mezo.feature.atlas.core.stats;

import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.OptionalDouble;
import java.util.stream.DoubleStream;

/**
 * Descriptive statistics shared by every Atlas capability. Pure functions, no Spring. Non-finite inputs (NaN,
 * infinite, null) are ignored. Pearson and Cliff's delta are NOT here: {@code PearsonCorrelation} and
 * {@code EffectLinkCalculator} in the companion slice are the one implementation of those.
 */
public final class AtlasStats {

    private AtlasStats() {
    }

    public static OptionalDouble mean(Collection<Double> v) {
        return finite(v).average();
    }

    public static OptionalDouble median(Collection<Double> v) {
        double[] a = sorted(v);
        if (a.length == 0) {
            return OptionalDouble.empty();
        }
        int mid = a.length / 2;
        return OptionalDouble.of(a.length % 2 == 1 ? a[mid] : (a[mid - 1] + a[mid]) / 2.0);
    }

    /** Sample standard deviation (n - 1); empty below two values. */
    public static OptionalDouble sampleSd(Collection<Double> v) {
        double[] a = finite(v).toArray();
        if (a.length < 2) {
            return OptionalDouble.empty();
        }
        double m = Arrays.stream(a).average().orElse(0);
        double sum = 0;
        for (double x : a) {
            sum += (x - m) * (x - m);
        }
        return OptionalDouble.of(Math.sqrt(sum / (a.length - 1)));
    }

    /** How many standard deviations {@code value} is from {@code mean}; empty when sd is 0, negative or not finite. */
    public static OptionalDouble zScore(double value, double mean, double sd) {
        if (!Double.isFinite(value) || !Double.isFinite(mean) || !Double.isFinite(sd) || sd <= 0) {
            return OptionalDouble.empty();
        }
        return OptionalDouble.of((value - mean) / sd);
    }

    /** Linear interpolation between the closest ranks (the common "R-7" definition); p in [0, 1], else empty. */
    public static OptionalDouble percentile(Collection<Double> v, double p) {
        if (!(p >= 0.0 && p <= 1.0)) {
            return OptionalDouble.empty();
        }
        double[] a = sorted(v);
        return a.length == 0 ? OptionalDouble.empty() : OptionalDouble.of(percentileOfSorted(a, p));
    }

    /** Share of the days {@code from..toInclusive} that have a finite value; 0 for an empty range. */
    public static double coverage(Map<LocalDate, Double> series, LocalDate from, LocalDate toInclusive) {
        long days = ChronoUnit.DAYS.between(from, toInclusive) + 1;
        if (days <= 0 || series == null) {
            return 0.0;
        }
        long with = series.entrySet().stream()
            .filter(e -> e.getKey() != null && !e.getKey().isBefore(from) && !e.getKey().isAfter(toInclusive))
            .filter(e -> isFinite(e.getValue()))
            .count();
        return (double) with / days;
    }

    /** The {@code windowDays} days before {@code asOfExclusive} (the as-of day itself is not part of its own baseline). */
    public static Baseline baseline(Map<LocalDate, Double> series, LocalDate asOfExclusive, int windowDays) {
        if (windowDays < 1 || series == null) {
            return new Baseline(OptionalDouble.empty(), OptionalDouble.empty(), 0, 0.0, asOfExclusive, asOfExclusive.minusDays(1));
        }
        LocalDate from = asOfExclusive.minusDays(windowDays);
        LocalDate to = asOfExclusive.minusDays(1);
        List<Double> values = new ArrayList<>();
        series.forEach((day, value) -> {
            if (day != null && !day.isBefore(from) && !day.isAfter(to) && isFinite(value)) {
                values.add(value);
            }
        });
        return new Baseline(mean(values), sampleSd(values), values.size(), coverage(series, from, to), from, to);
    }

    /** Least-squares slope in value units per day; empty below three points. */
    public static OptionalDouble slopePerDay(Map<LocalDate, Double> series) {
        if (series == null) {
            return OptionalDouble.empty();
        }
        List<Map.Entry<LocalDate, Double>> points = series.entrySet().stream()
            .filter(e -> e.getKey() != null && isFinite(e.getValue()))
            .toList();
        if (points.size() < 3) {
            return OptionalDouble.empty();
        }
        LocalDate origin = points.stream().map(Map.Entry::getKey).min(LocalDate::compareTo).orElseThrow();
        double[] x = points.stream().mapToDouble(e -> ChronoUnit.DAYS.between(origin, e.getKey())).toArray();
        double[] y = points.stream().mapToDouble(Map.Entry::getValue).toArray();
        double mx = Arrays.stream(x).average().orElse(0);
        double my = Arrays.stream(y).average().orElse(0);
        double sxx = 0;
        double sxy = 0;
        for (int i = 0; i < x.length; i++) {
            sxx += (x[i] - mx) * (x[i] - mx);
            sxy += (x[i] - mx) * (y[i] - my);
        }
        return sxx == 0 ? OptionalDouble.empty() : OptionalDouble.of(sxy / sxx);
    }

    /** The values outside Tukey's fences (1.5 x IQR), in their original order; empty below five values. */
    public static List<Double> outliers(Collection<Double> v) {
        if (v == null) {
            return List.of();
        }
        List<Double> values = v.stream().filter(AtlasStats::isFinite).toList();
        if (values.size() < 5) {
            return List.of();
        }
        double[] a = sorted(values);
        double q1 = percentileOfSorted(a, 0.25);
        double q3 = percentileOfSorted(a, 0.75);
        double iqr = q3 - q1;
        double low = q1 - 1.5 * iqr;
        double high = q3 + 1.5 * iqr;
        return values.stream().filter(x -> x < low || x > high).toList();
    }

    /** Correlation of x and y with z held fixed; empty when an input is outside [-1, 1] or the result is undefined. */
    public static OptionalDouble partialCorrelation(double rxy, double rxz, double ryz) {
        if (!inUnit(rxy) || !inUnit(rxz) || !inUnit(ryz)) {
            return OptionalDouble.empty();
        }
        double denominator = Math.sqrt((1 - rxz * rxz) * (1 - ryz * ryz));
        if (!(denominator > 0)) {
            return OptionalDouble.empty();
        }
        double r = (rxy - rxz * ryz) / denominator;
        return Double.isFinite(r) ? OptionalDouble.of(Math.max(-1.0, Math.min(1.0, r))) : OptionalDouble.empty();
    }

    /**
     * Confidence interval of a correlation through Fisher's z. {@code level} in (0, 1), for example 0.95. Empty below
     * n = 4, for |r| of 1 or more, or an unusable level. Returns {@code [low, high]}.
     */
    public static Optional<double[]> correlationInterval(double r, int n, double level) {
        if (n < 4 || !(Math.abs(r) < 1.0) || !(level > 0.0 && level < 1.0)) {
            return Optional.empty();
        }
        double z = 0.5 * Math.log((1 + r) / (1 - r));
        double se = 1.0 / Math.sqrt(n - 3.0);
        double crit = inverseNormalCdf((1 + level) / 2.0);
        return Optional.of(new double[] {Math.tanh(z - crit * se), Math.tanh(z + crit * se)});
    }

    /**
     * Benjamini-Hochberg: which hypotheses stay significant at false-discovery rate {@code q}. The result lines up
     * with the input; a non-finite p-value is never significant and does not count towards the number of tests.
     */
    public static boolean[] benjaminiHochberg(double[] pValues, double q) {
        boolean[] significant = new boolean[pValues.length];
        Integer[] order = java.util.stream.IntStream.range(0, pValues.length)
            .filter(i -> Double.isFinite(pValues[i])).boxed().toArray(Integer[]::new);
        Arrays.sort(order, (i, j) -> Double.compare(pValues[i], pValues[j]));
        int m = order.length;
        int cut = -1;
        for (int rank = 1; rank <= m; rank++) {
            if (pValues[order[rank - 1]] <= (double) rank / m * q) {
                cut = rank;
            }
        }
        for (int rank = 1; rank <= cut; rank++) {
            significant[order[rank - 1]] = true;
        }
        return significant;
    }

    /**
     * Two-sided Mann-Whitney U p-value of two samples (normal approximation with tie and continuity corrections).
     * Non-finite values are ignored. Returns 1.0 when a side is empty or the variance is 0 (all values tied).
     */
    public static double mannWhitneyP(Collection<Double> a, Collection<Double> b) {
        double[] x = finite(a).toArray();
        double[] y = finite(b).toArray();
        int n1 = x.length;
        int n2 = y.length;
        if (n1 == 0 || n2 == 0) {
            return 1.0;
        }
        int n = n1 + n2;
        double[][] all = new double[n][];
        for (int i = 0; i < n1; i++) {
            all[i] = new double[] {x[i], 0};
        }
        for (int i = 0; i < n2; i++) {
            all[n1 + i] = new double[] {y[i], 1};
        }
        Arrays.sort(all, (p, q) -> Double.compare(p[0], q[0]));
        double rankSumX = 0;
        double tieTerm = 0;
        int i = 0;
        while (i < n) {
            int j = i;
            while (j + 1 < n && all[j + 1][0] == all[i][0]) {
                j++;
            }
            double rank = (i + j) / 2.0 + 1.0;
            for (int k = i; k <= j; k++) {
                if (all[k][1] == 0) {
                    rankSumX += rank;
                }
            }
            double t = j - i + 1;
            tieTerm += t * t * t - t;
            i = j + 1;
        }
        double u = rankSumX - n1 * (n1 + 1) / 2.0;
        double mean = n1 * (double) n2 / 2.0;
        double variance = n1 * (double) n2 / 12.0 * ((n + 1.0) - tieTerm / ((double) n * (n - 1.0)));
        if (!(variance > 0)) {
            return 1.0;
        }
        double z = Math.max(0.0, Math.abs(u - mean) - 0.5) / Math.sqrt(variance);
        return Math.min(1.0, Math.max(0.0, 2.0 * (1.0 - normalCdf(z))));
    }

    /** Standard normal CDF through the Numerical Recipes complementary error function (fractional error below 1.2e-7). */
    static double normalCdf(double z) {
        double x = Math.abs(z) / Math.sqrt(2.0);
        double t = 1.0 / (1.0 + 0.5 * x);
        double erfc = t * Math.exp(-x * x - 1.26551223 + t * (1.00002368 + t * (0.37409196 + t * (0.09678418
            + t * (-0.18628806 + t * (0.27886807 + t * (-1.13520398 + t * (1.48851587
            + t * (-0.82215223 + t * 0.17087277)))))))));
        double upper = 0.5 * erfc;
        return z >= 0 ? 1.0 - upper : upper;
    }

    // ---- helpers ----------------------------------------------------------------------------------------------

    private static boolean isFinite(Double d) {
        return d != null && Double.isFinite(d);
    }

    private static boolean inUnit(double r) {
        return Double.isFinite(r) && r >= -1.0 && r <= 1.0;
    }

    private static DoubleStream finite(Collection<Double> v) {
        return v == null ? DoubleStream.empty()
            : v.stream().filter(Objects::nonNull).mapToDouble(Double::doubleValue).filter(Double::isFinite);
    }

    private static double[] sorted(Collection<Double> v) {
        return finite(v).sorted().toArray();
    }

    private static double percentileOfSorted(double[] a, double p) {
        double h = (a.length - 1) * p;
        int lo = (int) Math.floor(h);
        int hi = (int) Math.ceil(h);
        return a[lo] + (h - lo) * (a[hi] - a[lo]);
    }

    /** Peter Acklam's rational approximation of the standard normal quantile (relative error below 1.2e-9). */
    static double inverseNormalCdf(double p) {
        double[] a = {-3.969683028665376e+01, 2.209460984245205e+02, -2.759285104469687e+02,
            1.383577518672690e+02, -3.066479806614716e+01, 2.506628277459239e+00};
        double[] b = {-5.447609879822406e+01, 1.615858368580409e+02, -1.556989798598866e+02,
            6.680131188771972e+01, -1.328068155288572e+01};
        double[] c = {-7.784894002430293e-03, -3.223964580411365e-01, -2.400758277161838e+00,
            -2.549732539343734e+00, 4.374664141464968e+00, 2.938163982698783e+00};
        double[] d = {7.784695709041462e-03, 3.224671290700398e-01, 2.445134137142996e+00, 3.754408661907416e+00};
        double low = 0.02425;
        if (p < low) {
            double q = Math.sqrt(-2 * Math.log(p));
            return (((((c[0] * q + c[1]) * q + c[2]) * q + c[3]) * q + c[4]) * q + c[5])
                / ((((d[0] * q + d[1]) * q + d[2]) * q + d[3]) * q + 1);
        }
        if (p > 1 - low) {
            double q = Math.sqrt(-2 * Math.log(1 - p));
            return -(((((c[0] * q + c[1]) * q + c[2]) * q + c[3]) * q + c[4]) * q + c[5])
                / ((((d[0] * q + d[1]) * q + d[2]) * q + d[3]) * q + 1);
        }
        double q = p - 0.5;
        double r = q * q;
        return (((((a[0] * r + a[1]) * r + a[2]) * r + a[3]) * r + a[4]) * r + a[5]) * q
            / (((((b[0] * r + b[1]) * r + b[2]) * r + b[3]) * r + b[4]) * r + 1);
    }
}
