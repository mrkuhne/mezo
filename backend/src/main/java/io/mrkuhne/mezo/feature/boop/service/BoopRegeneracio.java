package io.mrkuhne.mezo.feature.boop.service;

import io.mrkuhne.mezo.feature.boop.service.BoopDay.Kimelo;
import io.mrkuhne.mezo.feature.boop.service.BoopDay.Morning;
import io.mrkuhne.mezo.feature.boop.service.BoopDay.RegenInputs;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.stream.Stream;

/**
 * Regeneráció v2 (mezo-r36n9.288.21) — pure, no Spring; spec
 * {@code docs/superpowers/specs/2026-12-12-boop-regeneracio-design.md} §6. The score is built from the signals that
 * really arrived: a missing one is left out and the others carry its weight, never a stand-in value. 70 is "an ordinary
 * good day", and {@code 70 + Σ points} is always the score, so the page reads as a sum.
 */
public class BoopRegeneracio {

    /** {@code OK}: last night or today's pulse is in it; {@code ESTIMATE}: neither; {@code NODATA}: no score. */
    public enum State { OK, ESTIMATE, NODATA }

    public enum Status { USED, MISSING, LEARNING }

    /** {@code points} is null when the signal took no part; {@code detail} is a short Hungarian fact, never null. */
    public record Contributor(String key, String label, Integer points, String detail, Status status) {}

    /** Last night and the six before it, the known ones; null when none is (or there is no sleep goal). */
    public static Integer sleepWeekAverage(BoopDay d) {
        var nights = java.util.stream.IntStream.concat(
            d.sleep() == null ? java.util.stream.IntStream.empty() : java.util.stream.IntStream.of(d.sleep().totalMin()),
            d.regen().previousNights().stream().mapToInt(Integer::intValue)).filter(m -> m > 0).average();
        return nights.isEmpty() ? null : (int) Math.round(nights.getAsDouble());
    }

    /** {@code usedSignals} of {@link #POSSIBLE_SIGNALS} (kímélő is a cap, not a signal); {@code pulzus} 0-100. */
    public record Result(Integer score, State state, int usedSignals, List<Contributor> contributors, String warning,
                         Integer pulzus) {}

    public static final int POSSIBLE_SIGNALS = 4;
    static final int REFERENCE = 70;
    static final int MIN_PULSE_READINGS = 7;

    private static final double WEIGHT_ALVAS = 45;
    private static final double WEIGHT_PULZUS = 35;
    private static final double WEIGHT_TERHELES = 20;
    private static final double LAST_NIGHT_SHARE = 0.7;
    private static final int MIN_PREVIOUS_NIGHTS = 2;
    private static final double MIN_PULSE_SD = 2;
    private static final int CHECKIN_MAX = 10;
    private static final int CAP_BETEG = 45;
    private static final int CAP_EGYEB = 65;

    static final String WARNING = "Több jel egyszerre tér el a szokásostól. Ma inkább vegyél vissza, és figyeld, "
        + "hogyan érzed magad.";

    /** One weighted signal while the sum is made; {@code sub} null = took no part. */
    private record Signal(String key, String label, double weight, Double sub, String detail, Status missing) {}

    public Result compute(BoopDay d, Integer yesterdayLoadPercent) {
        RegenInputs in = d.regen();
        Double z = pulseZ(d.restingHr(), in.restingHistory());
        Double night = lastNight(d);
        Signal alvas = alvas(d, night);
        Signal pulzus = pulzus(d.restingHr(), in.restingHistory(), z, in.nightPulse());
        Signal terheles = terheles(yesterdayLoadPercent);
        List<Signal> signals = List.of(alvas, pulzus, terheles);
        Integer pulseScore = pulzus.sub() == null ? null : (int) Math.round(pulzus.sub());
        Integer checkin = checkinPoints(in.morning());

        if (alvas.sub() == null && pulzus.sub() == null) {
            return new Result(null, State.NODATA, 0, nodata(signals, in), null, null);
        }

        // base over what is present, then the short-night ceiling: what it takes away belongs to the sleep row
        double weights = signals.stream().filter(s -> s.sub() != null).mapToDouble(Signal::weight).sum();
        double base = signals.stream().filter(s -> s.sub() != null)
            .mapToDouble(s -> s.weight() * s.sub()).sum() / weights;
        double ceilingLoss = night == null ? 0 : Math.max(0, base - shortNightCeiling(night));
        int[] points = new int[signals.size()];
        for (int i = 0; i < points.length; i++) {
            Signal s = signals.get(i);
            double exact = s.sub() == null ? 0 : s.weight() / weights * (s.sub() - REFERENCE);
            points[i] = (int) Math.round(s == alvas ? exact - ceilingLoss : exact);
        }

        int before = (int) Math.round(base - ceilingLoss + (checkin == null ? 0 : checkin));
        int kimelo = in.kimelo() == null ? 0 : Math.min(0, cap(in.kimelo()) - before);
        int score = Math.clamp(before + kimelo, 0, 100);

        // rounding and clamping remainder: to the largest base signal, so the check-in keeps its promised ±10
        int sum = REFERENCE + points[0] + points[1] + points[2] + (checkin == null ? 0 : checkin) + kimelo;
        points[largest(signals, points)] += score - sum;

        List<Contributor> rows = new ArrayList<>();
        for (int i = 0; i < points.length; i++) {
            Signal s = signals.get(i);
            rows.add(new Contributor(s.key(), s.label(), s.sub() == null ? null : points[i], s.detail(),
                s.sub() == null ? s.missing() : Status.USED));
        }
        rows.add(checkinRow(in.morning(), checkin));
        if (in.kimelo() != null) {
            rows.add(new Contributor("kimelo", "Kímélő mód", kimelo,
                kimelo == 0 ? "Nem változtatott a pontszámon" : "Legfeljebb " + cap(in.kimelo()) + " lehet, amíg tart",
                Status.USED));
        }
        int used = (int) rows.stream().filter(r -> r.status() == Status.USED && !"kimelo".equals(r.key())).count();
        boolean fresh = night != null || pulzus.sub() != null;
        boolean warn = z != null && z <= -1.5
            && ((checkin != null && checkin <= -5) || (night != null && night < 0.7));
        return new Result(score, fresh ? State.OK : State.ESTIMATE, used, List.copyOf(rows), warn ? WARNING : null,
            pulseScore);
    }

    // ------------------------------------------------------------------ signals

    /** Last night / target; null when either is unknown (a 0-minute night is an empty record, not a night). */
    private static Double lastNight(BoopDay d) {
        return d.sleep() == null || d.sleep().totalMin() <= 0 || d.sleepTargetMin() <= 0 ? null
            : d.sleep().totalMin() / (double) d.sleepTargetMin();
    }

    private static Signal alvas(BoopDay d, Double night) {
        int target = d.sleepTargetMin();
        List<Integer> previous = d.regen().previousNights().stream().filter(m -> m > 0).toList();
        Double sub = null;
        String detail;
        if (target <= 0) {
            detail = "Nincs beállított alváscélod";
        } else if (night == null && previous.size() < MIN_PREVIOUS_NIGHTS) {
            detail = "Az elmúlt hétről túl kevés éjszakát látok";
        } else if (previous.isEmpty()) {
            sub = nightScore(night);
            detail = "Tegnap " + duration(d.sleep().totalMin()) + ", az előző napokról nincs adat";
        } else {
            double week = previous.stream().mapToDouble(m -> nightScore(m / (double) target)).average().orElseThrow();
            String average = duration(Math.round(
                previous.stream().mapToInt(Integer::intValue).average().orElseThrow()));
            sub = night == null ? week : LAST_NIGHT_SHARE * nightScore(night) + (1 - LAST_NIGHT_SHARE) * week;
            detail = night == null ? "A tegnapi éjszaka hiányzik, az előző napok átlaga " + average
                : "Tegnap " + duration(d.sleep().totalMin()) + ", az előző napok átlaga " + average;
        }
        return new Signal("alvas", "Alvás", WEIGHT_ALVAS, sub, detail, Status.MISSING);
    }

    /** 80 % of the target = 70, the whole target (or more) = 100. */
    private static double nightScore(double ratio) {
        return Math.clamp(100 - 150 * (1 - Math.min(1, ratio)), 0, 100);
    }

    /** 49 at half of the target or less, in a straight line to 100 at three quarters. */
    private static double shortNightCeiling(double ratio) {
        double exact = 49 + 51 * Math.clamp((ratio - 0.5) / 0.25, 0, 1);
        return Math.ceil(exact - 0.5);
    }

    /** How many (floored) standard deviations today's resting pulse is BELOW the usual; null when not comparable. */
    private static Double pulseZ(Integer today, List<Integer> history) {
        if (today == null || history.size() < MIN_PULSE_READINGS) {
            return null;
        }
        double mean = history.stream().mapToInt(Integer::intValue).average().orElseThrow();
        double variance = history.stream().mapToDouble(v -> (v - mean) * (v - mean)).average().orElseThrow();
        return (mean - today) / Math.max(MIN_PULSE_SD, Math.sqrt(variance));
    }

    /**
     * What the pulse signal still waits for (mezo-r36n9.526): earlier readings of the kind in use, of the
     * {@value #MIN_PULSE_READINGS} a usual value needs. Null once it has them.
     */
    public static io.mrkuhne.mezo.common.wait.Waiting pulseWait(BoopDay d) {
        BoopDay.RegenInputs in = d.regen();
        return io.mrkuhne.mezo.common.wait.Waiting.whileShort(io.mrkuhne.mezo.common.wait.Waiting.count(
            in.restingHistory().size(), MIN_PULSE_READINGS,
            in.nightPulse() ? io.mrkuhne.mezo.common.wait.Waiting.Unit.NIGHT : io.mrkuhne.mezo.common.wait.Waiting.Unit.DAY));
    }

    private static Signal pulzus(Integer today, List<Integer> history, Double z, boolean night) {
        Double sub = z == null ? null : Math.clamp(REFERENCE + 18 * z, 0, 100);
        String detail;
        if (today == null) {
            detail = night ? "Az éjszakáról még nem jött pulzus" : "Ma még nem jött pulzus az órádról";
        } else if (z == null) {
            detail = "Még tanulom a szokásosat (" + history.size() + "/" + MIN_PULSE_READINGS
                + (night ? " éjszaka)" : " nap)");
        } else if (Math.abs(z) < 0.25) {
            detail = "A szokásos körül";
        } else {
            String much = Math.abs(z) >= 1.5 ? "Jóval " : Math.abs(z) < 1 ? "Kicsit " : "";
            String text = much + (z > 0 ? "nyugodtabb" : "magasabb") + " a szokásosnál";
            detail = capital(text);
        }
        return new Signal("pulzus", night ? "Éjszakai pulzus" : "Nyugalmi pulzus", WEIGHT_PULZUS, sub, detail,
            today == null ? Status.MISSING : Status.LEARNING);
    }

    private static Signal terheles(Integer percent) {
        Double sub = percent == null ? null : 100 - 0.6 * Math.clamp(percent, 0, 100);
        String detail = percent == null ? "A tegnapi napról nincs adatom"
            : percent <= 25 ? "Könnyű nap volt"
            : percent <= 50 ? "Közepes nap volt"
            : percent <= 75 ? "Keményebb nap volt" : "Nagyon kemény nap volt";
        return new Signal("terheles", "Tegnapi terhelés", WEIGHT_TERHELES, sub, detail, Status.MISSING);
    }

    // ------------------------------------------------------------------ morning check-in

    /** −10…+10 from the answered items, null when nothing was answered. */
    private static Integer checkinPoints(Morning m) {
        if (m == null) {
            return null;
        }
        double sum = 0;
        double weight = 0;
        if (m.rested() != null) {
            sum += 2 * around(m.rested());
            weight += 2;
        }
        if (m.energy() != null) {
            sum += around(m.energy());
            weight++;
        }
        if (m.soreness() != null) {
            sum -= around(m.soreness());
            weight++;
        }
        if (m.stress() != null) {
            sum -= around(m.stress());
            weight++;
        }
        if (Boolean.TRUE.equals(m.pain())) {
            sum -= m.painIntensity() == null ? 0.5 : Math.clamp(m.painIntensity() / 10.0, 0, 1);
            weight++;
        }
        return weight == 0 ? null : (int) Math.round(CHECKIN_MAX * sum / weight);
    }

    /** 1…10 → −1…+1 around 5.5. */
    private static double around(int answer) {
        return Math.clamp((answer - 5.5) / 4.5, -1, 1);
    }

    private static Contributor checkinRow(Morning m, Integer points) {
        String detail = m == null ? "Ma még nem válaszoltál"
            : points == null ? "Átugrottad a kérdéseket" : checkinDetail(m, points);
        return new Contributor("checkin", "Reggeli kérdések", points, detail,
            points == null ? Status.MISSING : Status.USED);
    }

    /** The at most two answers that pulled the way the points went. */
    private static String checkinDetail(Morning m, int points) {
        Stream<String> parts = points < 0
            ? Stream.of(
                low(m.rested()) ? "fáradtan ébredtél" : "",
                Boolean.TRUE.equals(m.pain()) ? "fájdalmat jeleztél" : "",
                high(m.soreness()) ? "erős izomláz" : "",
                high(m.stress()) ? "sok a stressz" : "",
                low(m.energy()) ? "kevés az energiád" : "")
            : Stream.of(
                points > 0 && high(m.rested()) ? "kipihenten ébredtél" : "",
                points > 0 && high(m.energy()) ? "jó az energiád" : "",
                points > 0 && low(m.soreness()) ? "alig van izomlázad" : "",
                points > 0 && low(m.stress()) ? "nyugodt vagy" : "");
        String text = String.join(", ", parts.filter(s -> !s.isEmpty()).limit(2).toList());
        return text.isEmpty() ? "Átlagos reggel" : capital(text);
    }

    private static boolean low(Integer v) {
        return v != null && v <= 4;
    }

    private static boolean high(Integer v) {
        return v != null && v >= 7;
    }

    // ------------------------------------------------------------------ rest

    /** No score: every signal is still listed with what is known, so the page can say what is missing. */
    private static List<Contributor> nodata(List<Signal> signals, RegenInputs in) {
        List<Contributor> rows = new ArrayList<>();
        for (Signal s : signals) {
            rows.add(new Contributor(s.key(), s.label(), null,
                s.sub() == null ? s.detail() : s.detail() + ", de ebből magában nem számolok", s.missing()));
        }
        Contributor checkin = checkinRow(in.morning(), checkinPoints(in.morning()));
        rows.add(new Contributor(checkin.key(), checkin.label(), null, checkin.detail(), Status.MISSING));
        if (in.kimelo() != null) {
            rows.add(new Contributor("kimelo", "Kímélő mód", null, "Bekapcsolva", Status.MISSING));
        }
        return List.copyOf(rows);
    }

    private static int cap(Kimelo kimelo) {
        return kimelo == Kimelo.BETEG ? CAP_BETEG : CAP_EGYEB;
    }

    private static int largest(List<Signal> signals, int[] points) {
        int best = -1;
        for (int i = 0; i < points.length; i++) {
            if (signals.get(i).sub() != null && (best < 0 || Math.abs(points[i]) > Math.abs(points[best]))) {
                best = i;
            }
        }
        return best;
    }

    /** „6 ó 40 p" with non-breaking spaces, so a line never breaks inside it. */
    private static String duration(long minutes) {
        return minutes / 60 + " ó " + minutes % 60 + " p";
    }

    private static String capital(String text) {
        return text.substring(0, 1).toUpperCase(Locale.ROOT) + text.substring(1);
    }
}
