package io.mrkuhne.mezo.feature.boop.mapper;

import io.mrkuhne.mezo.api.dto.BoopBrief;
import io.mrkuhne.mezo.api.dto.BoopBriefLine;
import io.mrkuhne.mezo.api.dto.BoopCapacity;
import io.mrkuhne.mezo.api.dto.BoopCapacityDemandItem;
import io.mrkuhne.mezo.api.dto.BoopCapacityFactor;
import io.mrkuhne.mezo.api.dto.BoopCheckin;
import io.mrkuhne.mezo.api.dto.BoopConflict;
import io.mrkuhne.mezo.api.dto.BoopEnergy;
import io.mrkuhne.mezo.api.dto.BoopMetric;
import io.mrkuhne.mezo.api.dto.BoopRegeneracioContributor;
import io.mrkuhne.mezo.feature.boop.port.BoopCapacityPort;
import io.mrkuhne.mezo.feature.boop.service.BoopDay;
import io.mrkuhne.mezo.feature.boop.service.BoopRegeneracio;
import io.mrkuhne.mezo.feature.boop.service.BoopScores.Scores;
import io.mrkuhne.mezo.feature.boop.service.BoopVerdictWriter.BriefLine;
import io.mrkuhne.mezo.feature.boop.service.BoopVerdictWriter.Conflict;
import io.mrkuhne.mezo.feature.boop.service.BoopVerdictWriter.Verdict;
import io.mrkuhne.mezo.feature.boop.service.BoopVerdictWriter.Verdicts;
import java.time.Instant;
import java.time.LocalTime;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import org.mapstruct.Mapper;
import org.mapstruct.Mapping;

/**
 * Boop brief → wire (Boop S3, mezo-r36n9.7). The day sheet ({@code BoopDay} record → the
 * {@code BoopDay} DTO) is mapped by MapStruct; the top-level brief and the five metric cards are
 * assembled in default methods because they join three sources (the day, the scores, the words).
 *
 * <p>Metric cards: {@code score} is the {@link Scores} value; {@code display} is never empty ("–"
 * when there is no data); {@code trendUp} is the DIRECTION of the number against its 14-day
 * baseline (deep sleep for Alvás, resting HR for Pulzus) — true = above baseline, not "better" —
 * and null where there is no baseline.
 */
@Mapper(componentModel = "spring")
public interface BoopBriefMapper {

    String NO_DATA = "–";
    DateTimeFormatter HH_MM = DateTimeFormatter.ofPattern("HH:mm");

    /** The brief itself; {@code hourly} is the raw model curve (clamped to 0..1 here). */
    default BoopBrief toBrief(BoopDay d, Scores s, Verdicts v, double[] hourly, int stepsGoal,
                              Instant generatedAt) {
        return toBrief(d, s, v, hourly, hourly, null, stepsGoal, generatedAt);
    }

    /**
     * With the capacity block (nullable); {@code timingCurve} is the template curve without demand: the dip
     * hour is read from it, so the demand bends the height of the curve and never its timing.
     */
    default BoopBrief toBrief(BoopDay d, Scores s, Verdicts v, double[] hourly, double[] timingCurve,
                              BoopCapacityPort.View capacity, int stepsGoal, Instant generatedAt) {
        BoopBrief b = new BoopBrief();
        b.setDate(d.date().toString());
        b.setGeneratedAt(generatedAt.atOffset(ZoneOffset.UTC));
        b.setState(BoopBrief.StateEnum.fromValue(s.state()));
        b.setNightsKnown(d.nightsKnown());
        b.setMetrics(metrics(d, s, v, stepsGoal));
        b.setBrief(v.brief().stream().map(this::briefLine).toList());
        b.setEnergy(energy(hourly, timingCurve));
        b.setCapacity(capacity == null ? null : capacity(capacity, v.capacityReason()));
        b.setTonightTip(v.tonightTip());
        b.setNextMealTip(v.nextMealTip());
        b.setConflict(conflict(v.conflict()));
        b.setTerheles(terheles(s.terheles()));
        b.setRegeneracio(regeneracio(d, s.regeneracio()));
        b.setDay(toDay(d, stepsGoal));
        return b;
    }

    /** The Terhelés block (mezo-r36n9.288.2); null only when the scores carry none. */
    default io.mrkuhne.mezo.api.dto.BoopTerheles terheles(io.mrkuhne.mezo.feature.boop.service.BoopTerheles.Terheles t) {
        if (t == null) {
            return null;
        }
        io.mrkuhne.mezo.api.dto.BoopTerheles out = new io.mrkuhne.mezo.api.dto.BoopTerheles();
        out.setScore(t.score());
        out.setTargetMin(t.targetMin());
        out.setTargetMax(t.targetMax());
        out.setState(io.mrkuhne.mezo.api.dto.BoopTerheles.StateEnum.fromValue(t.state()));
        out.setPersonal(t.personal());
        out.setWeek(t.week() == null ? null : new io.mrkuhne.mezo.api.dto.BoopTerhelesWeek(t.week().percent(),
            io.mrkuhne.mezo.api.dto.BoopTerhelesWeek.StateEnum.fromValue(t.week().state())));
        out.setWeekWait(io.mrkuhne.mezo.common.wait.Waiting.dto(t.weekWait()));
        return out;
    }

    /** The Regeneráció breakdown (mezo-r36n9.288.21); null only when the scores carry none. */
    default io.mrkuhne.mezo.api.dto.BoopRegeneracio regeneracio(BoopDay d, BoopRegeneracio.Result r) {
        if (r == null) {
            return null;
        }
        var out = new io.mrkuhne.mezo.api.dto.BoopRegeneracio();
        out.setState(io.mrkuhne.mezo.api.dto.BoopRegeneracio.StateEnum.fromValue(
            r.state().name().toLowerCase(Locale.ROOT)));
        out.setUsedSignals(r.usedSignals());
        out.setPulseWait(io.mrkuhne.mezo.common.wait.Waiting.dto(BoopRegeneracio.pulseWait(d)));
        out.setPossibleSignals(BoopRegeneracio.POSSIBLE_SIGNALS);
        out.setWarning(r.warning());
        out.setSleepWeekAvgMin(BoopRegeneracio.sleepWeekAverage(d));
        out.setSleepTargetMin(d.sleepTargetMin() <= 0 ? null : d.sleepTargetMin());
        out.setContributors(r.contributors().stream().map(c -> {
            var row = new BoopRegeneracioContributor();
            row.setKey(c.key());
            row.setLabel(c.label());
            row.setPoints(c.points());
            row.setDetail(c.detail());
            row.setStatus(c.status().name().toLowerCase(Locale.ROOT));
            return row;
        }).toList());
        return out;
    }

    /**
     * Today's live recovery laid over the stored brief (its words stay): the state, the Regeneráció and pulse
     * numbers, the breakdown and Terhelés, so a late pulse or an edited check-in shows at the next open.
     */
    default BoopBrief overlay(BoopBrief stored, BoopDay d, Scores live) {
        stored.setState(BoopBrief.StateEnum.fromValue(live.state()));
        stored.setRegeneracio(regeneracio(d, live.regeneracio()));
        stored.setTerheles(terheles(live.terheles()));
        stored.getDay().setRestingHrWeek(d.restingHrWeek());
        stored.getDay().setPulseKind(pulseKind(d));
        for (BoopMetric m : stored.getMetrics()) {
            if (m.getKey() == BoopMetric.KeyEnum.FORMA) {
                m.setScore(live.forma());
                m.setDisplay(formaDisplay(live.forma()));
                m.setCaption(formaCaption(live));
            } else if (m.getKey() == BoopMetric.KeyEnum.PULZUS) {
                m.setScore(live.pulzus());
                m.setDisplay(pulzusDisplay(d));
                m.setCaption(pulzusCaption(d));
                m.setTrendUp(above(d.restingHr(), d.baselineRestingHr()));
            }
        }
        return stored;
    }

    private static String formaDisplay(Integer forma) {
        return forma == null ? NO_DATA : String.valueOf(forma);
    }

    private static String formaCaption(Scores s) {
        return s.regeneracio() != null && s.regeneracio().state() == BoopRegeneracio.State.ESTIMATE
            ? "Becslés, " + s.regeneracio().usedSignals() + " adatból" : null;
    }

    private static String pulzusDisplay(BoopDay d) {
        return d.restingHr() == null ? NO_DATA : d.restingHr() + " bpm";
    }

    private static String pulzusCaption(BoopDay d) {
        return d.restingHr() == null ? null : d.regen().nightPulse() ? "éjszakai pulzus" : "nyugalmi pulzus";
    }

    /** Day sheet; null steps / active kcal stay null on the wire ("no wearable day", never a fake 0). */
    @Mapping(target = "stepsGoal", source = "stepsGoal")
    @Mapping(target = "pulseKind", expression = "java(pulseKind(day))")
    io.mrkuhne.mezo.api.dto.BoopDay toDay(BoopDay day, int stepsGoal);

    /** Which pulse the week series and the pulse signal hold (mezo-r36n9.526). */
    default io.mrkuhne.mezo.api.dto.BoopDay.PulseKindEnum pulseKind(BoopDay d) {
        return d.regen().nightPulse() ? io.mrkuhne.mezo.api.dto.BoopDay.PulseKindEnum.NIGHT
            : io.mrkuhne.mezo.api.dto.BoopDay.PulseKindEnum.RESTING;
    }

    default List<BoopMetric> metrics(BoopDay d, Scores s, Verdicts v, int stepsGoal) {
        List<BoopMetric> out = new ArrayList<>(5);
        out.add(metric(BoopMetric.KeyEnum.FORMA, s.forma(), formaDisplay(s.forma()),
            formaCaption(s), null, v.forma()));

        BoopDay.Sleep sleep = d.sleep();
        out.add(metric(BoopMetric.KeyEnum.ALVAS, s.alvas(),
            sleep == null ? NO_DATA : (sleep.totalMin() / 60) + "ó " + (sleep.totalMin() % 60) + "p",
            sleep == null || sleep.deepMin() == null ? null : "mély alvás " + sleep.deepMin() + " p",
            sleep == null ? null : above(sleep.deepMin(), d.baselineDeepMin()), v.alvas()));

        out.add(metric(BoopMetric.KeyEnum.MOZGAS, s.mozgas(),
            d.steps() == null ? NO_DATA : grouped(d.steps()),
            "lépés · cél " + grouped(stepsGoal), null, v.mozgas()));

        out.add(metric(BoopMetric.KeyEnum.FUEL, s.fuel(), grouped(d.kcalSoFar()) + " kcal",
            d.kcalTarget() > 0 ? "cél " + grouped(d.kcalTarget()) + " kcal" : null, null, v.fuel()));

        out.add(metric(BoopMetric.KeyEnum.PULZUS, s.pulzus(),
            pulzusDisplay(d), pulzusCaption(d),
            above(d.restingHr(), d.baselineRestingHr()), v.pulzus()));
        return out;
    }

    default BoopEnergy energy(double[] hourly) {
        return energy(hourly, hourly);
    }

    default BoopCapacity capacity(BoopCapacityPort.View c, String modelReason) {
        BoopCapacity out = new BoopCapacity();
        out.setVerdict(BoopCapacity.VerdictEnum.fromValue(c.verdict()));
        out.setReason(modelReason != null && !modelReason.isBlank() ? modelReason : c.reasonFacts());
        out.setRatio(c.ratio());
        out.setTanulo(c.tanulo());
        out.setLearningWait(io.mrkuhne.mezo.common.wait.Waiting.dto(c.learningWait()));
        out.setLabelledDays(c.labelledDays());
        out.setCalendarKnown(c.calendarKnown());
        out.setDemand(c.demand().stream().map(i -> {
            BoopCapacityDemandItem item = new BoopCapacityDemandItem();
            item.setLabel(i.label());
            item.setStart(i.start().atOffset(ZoneOffset.UTC));
            item.setKind(i.kind());
            item.setLevel(BoopCapacityDemandItem.LevelEnum.fromValue(i.level()));
            item.setEventKey(i.eventKey());
            item.setEffect(i.effect() == null ? null : BoopCapacityDemandItem.EffectEnum.fromValue(i.effect()));
            return item;
        }).toList());
        out.setFactors(c.factors().stream().map(f -> {
            BoopCapacityFactor factor = new BoopCapacityFactor();
            factor.setKey(f.key());
            factor.setLabel(f.label());
            factor.setValue(f.value());
            factor.setEffect(BoopCapacityFactor.EffectEnum.fromValue(f.effect()));
            return factor;
        }).toList());
        return out;
    }

    default BoopEnergy energy(double[] hourly, double[] timingCurve) {
        BoopEnergy e = new BoopEnergy();
        List<Double> values = new ArrayList<>(hourly.length);
        Integer dipHour = null;
        double dip = Double.MAX_VALUE;
        for (int i = 0; i < hourly.length; i++) {
            values.add(Math.round(Math.max(0, Math.min(1, hourly[i])) * 1000) / 1000.0);
            int hour = 6 + i;
            double t = Math.round(Math.max(0, Math.min(1, timingCurve[i])) * 1000) / 1000.0;
            // The afternoon dip: the lowest point between noon and 18:00 of the demand-free curve.
            if (hour >= 12 && hour <= 18 && t < dip) {
                dip = t;
                dipHour = hour;
            }
        }
        e.setHourly(values);
        e.setDipHour(dipHour);
        return e;
    }

    default BoopBriefLine briefLine(BriefLine l) {
        BoopBriefLine out = new BoopBriefLine();
        out.setText(l.text());
        out.setLink(l.link() == null ? null : BoopBriefLine.LinkEnum.fromValue(l.link()));
        return out;
    }

    default BoopConflict conflict(Conflict c) {
        if (c == null) {
            return null;
        }
        BoopConflict out = new BoopConflict();
        out.setText(c.text());
        out.setSuggestedTime(c.suggestedTime());
        return out;
    }

    default BoopCheckin.SlotEnum slot(String slot) {
        return slot == null ? null : BoopCheckin.SlotEnum.fromValue(slot);
    }

    default String hhmm(LocalTime t) {
        return t == null ? null : t.format(HH_MM);
    }

    private static BoopMetric metric(BoopMetric.KeyEnum key, Integer score, String display, String caption,
                                     Boolean trendUp, Verdict verdict) {
        BoopMetric m = new BoopMetric();
        m.setKey(key);
        m.setScore(score);
        m.setDisplay(display);
        m.setCaption(caption);
        m.setTrendUp(trendUp);
        m.setHeadline(verdict.headline());
        m.setSentence(verdict.sentence());
        return m;
    }

    private static Boolean above(Integer value, Double baseline) {
        return value == null || baseline == null ? null : value > baseline;
    }

    /** 9000 → "9 000" (Hungarian thousands grouping with a no-break space). */
    private static String grouped(int n) {
        String digits = String.valueOf(Math.abs(n));
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < digits.length(); i++) {
            if (i > 0 && (digits.length() - i) % 3 == 0) {
                b.append(' ');
            }
            b.append(digits.charAt(i));
        }
        return n < 0 ? "-" + b : b.toString();
    }
}
