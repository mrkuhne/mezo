package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.port.CapacityContextPort;
import io.mrkuhne.mezo.feature.companion.reflection.service.TextSignalSeriesService;
import io.mrkuhne.mezo.feature.habit.entity.HabitDayEntity;
import io.mrkuhne.mezo.feature.habit.repository.HabitDayRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.DailySeries;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.service.FactSeries;
import io.mrkuhne.mezo.feature.medication.entity.MedicationEntity;
import io.mrkuhne.mezo.feature.medication.repository.MedicationDoseRepository;
import io.mrkuhne.mezo.feature.medication.repository.MedicationRepository;
import io.mrkuhne.mezo.feature.medication.service.MedicationCycleService;
import io.mrkuhne.mezo.feature.ritual.entity.RitualDayEntity;
import io.mrkuhne.mezo.feature.ritual.repository.RitualDayRepository;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.feature.train.service.WorkoutWindowQueryService;
import io.mrkuhne.mezo.feature.train.service.sport.SportWorkoutKinds;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * One per-day series per {@link MetricKey}. What the owner logs comes from the common record ({@link FactSeries}) by the
 * recipe written on the metric, so the pattern seekers count the same numbers every text tells (mezo-r36n9.585); only
 * what needs several days, several kinds of fact, or is no logged number at all is worked out here. Missing days are
 * simply absent — the correlation aligns on presence, it never invents values. The two documented exceptions are
 * {@code HABITS_DONE} and {@code COMBINED_LOAD_MIN}, where absence of a row genuinely means zero.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class MetricSeriesService {

    /** NOVA4_KCAL_PCT's coverage gate — the same 70 % {@code ComfortEatingDetector} applies. */
    static final double NOVA_MIN_COVERAGE = 0.70;

    private final FactSeries factSeries;
    private final WorkoutSessionRepository workoutSessionRepository;
    private final MedicationRepository medicationRepository;
    private final MedicationDoseRepository medicationDoseRepository;
    private final MedicationCycleService medicationCycleService;
    private final HabitDayRepository habitDayRepository;
    private final RitualDayRepository ritualDayRepository;
    private final CompanionProperties properties;
    // Reflexió (mezo-eq85.1): the TEXT_* series live behind the reflection switch, so the bean can
    // legitimately be absent. ObjectProvider keeps this service
    // constructible either way — switch off ⇒ the four metrics report no data, honestly.
    private final ObjectProvider<TextSignalSeriesService> textSignalSeriesService;
    // Check-in 2.0 follow-up B: DayScoreService itself reads this service (sleep/XP series), so
    // the DAY_SCORE extractor resolves it lazily — a constructor dependency would be a cycle.
    private final ObjectProvider<DayScoreService> dayScoreService;
    private final ObjectProvider<CapacityContextPort> capacityContext;

    /** The metric's per-day values inside {@code [from, to]} (inclusive). */
    @Transactional(readOnly = true)
    public Map<LocalDate, Double> series(UUID userId, MetricKey metric, LocalDate from, LocalDate to) {
        DailySeries recipe = metric.reading().recipe();
        return recipe != null ? factSeries.series(userId, recipe, from, to) : workedOut(userId, metric, from, to);
    }

    /** What several days, several kinds of fact, or something other than the record gives. */
    private Map<LocalDate, Double> workedOut(UUID userId, MetricKey metric, LocalDate from, LocalDate to) {
        return switch (metric) {
            case NOVA4_KCAL_PCT -> nova4KcalPct(userId, from, to);
            case MEDICATION_DOSE_MG -> medicationDose(userId, from, to);
            case MEDICATION_CYCLE_DAY -> medicationCycleDay(userId, from, to);
            case WEIGHT_DELTA_KG -> weightDelta(userId, from, to);
            case WEIGHT_TREND_PCT_WK -> weightTrendPctWk(userId, from, to);
            case HABITS_DONE -> habitsDone(userId, from, to);
            case RITUAL_CLOSED -> ritualClosed(userId, from, to);
            case DAILY_XP -> dailyXp(userId, from, to);
            case WEEKEND -> weekend(from, to);
            case ACWR -> acwr(userId, from, to);
            case TRAINING_MONOTONY -> trainingMonotony(userId, from, to);
            case COMBINED_LOAD_MIN -> combinedLoad(userId, from, to);
            case BEDTIME_VARIABILITY -> bedtimeVariability(userId, from, to);
            case TEXT_MOOD -> textSignal(TextSignalSeriesService.Field.MOOD, userId, from, to);
            case TEXT_ENERGY -> textSignal(TextSignalSeriesService.Field.ENERGY, userId, from, to);
            case TEXT_STRESS -> textSignal(TextSignalSeriesService.Field.STRESS, userId, from, to);
            case TEXT_SOCIAL_CONTACT -> textSocialContact(userId, from, to);
            case DAY_SCORE -> dayScore(userId, from, to);
            case DAY_CAPACITY_LOAD -> capacityLoad(userId, from, to);
            default -> throw new SystemRuntimeErrorException(SystemMessage.error("COMPANION_METRIC_WITHOUT_SOURCE")
                    .build(), HttpStatus.INTERNAL_SERVER_ERROR);
        };
    }

    /**
     * NOVA4_KCAL_PCT (Check-in 2.0 follow-up B, spec §3.4b): the share (0–100 %) of the day's NOVA-classified kcal that
     * is NOVA 4 — the same classification {@code ComfortEatingDetector} reads. Its coverage gate applies too: a day
     * counts only when at least {@link #NOVA_MIN_COVERAGE} of its kcal carries a NOVA class, so a day of mostly
     * unclassified food never reads as "0 % processed".
     */
    private Map<LocalDate, Double> nova4KcalPct(UUID userId, LocalDate from, LocalDate to) {
        List<LifeFact> meals = factSeries.facts(userId, Set.of(FactType.MEAL), from, to);
        Map<LocalDate, Double> known = DailySeries.sum(Measure.NOVA_KNOWN_KCAL, FactType.MEAL).of(meals);
        Map<LocalDate, Double> processed = DailySeries.sum(Measure.NOVA4_KCAL, FactType.MEAL).of(meals);
        Map<LocalDate, Double> series = new HashMap<>();
        DailySeries.sum(Measure.KCAL, FactType.MEAL).aboveZero().of(meals).forEach((day, all) -> {
            double classified = known.getOrDefault(day, 0.0);
            if (classified > 0 && classified / all >= NOVA_MIN_COVERAGE) {
                series.put(day, 100.0 * processed.getOrDefault(day, 0.0) / classified);
            }
        });
        return series;
    }

    /**
     * DAY_SCORE (Check-in 2.0 follow-up B): the app's day score ({@code DayEvaluation.base()},
     * the number the Napom card shows) for every CLOSED day — {@code to} is clamped to yesterday,
     * because today's score is still moving. A day the engine cannot score (null base) has no
     * point. The same single day math as every other score reader; no formula here.
     */
    private Map<LocalDate, Double> dayScore(UUID userId, LocalDate from, LocalDate to) {
        DayScoreService service = dayScoreService.getIfAvailable();
        LocalDate lastClosed = LocalDate.now().minusDays(1);
        LocalDate end = to.isAfter(lastClosed) ? lastClosed : to;
        if (service == null || end.isBefore(from)) {
            return Map.of();
        }
        Map<LocalDate, Double> series = new HashMap<>();
        for (DayScoreService.DayScore day : service.scores(userId, from, end)) {
            if (day.score() != null) {
                series.put(day.date(), day.score().doubleValue());
            }
        }
        return series;
    }

    /**
     * Aktuális dózis-szint naponta: az adott napon-vagy-előtte utolsó beadott dózis (a ciklusnap-
     * deriválás horgony-mintája). Az első beadás előtti napokra nincs adat — honest absence.
     */
    private Map<LocalDate, Double> medicationDose(UUID userId, LocalDate from, LocalDate to) {
        MedicationEntity med = medicationRepository
                .findFirstByCreatedByAndActiveTrueAndDeletedFalse(userId).orElse(null);
        if (med == null) {
            return Map.of();
        }
        Map<LocalDate, Double> series = new HashMap<>();
        for (LocalDate day = from; !day.isAfter(to); day = day.plusDays(1)) {
            LocalDate current = day;
            medicationDoseRepository
                    .findFirstByCreatedByAndMedicationIdAndDeletedFalseAndAdministeredDateLessThanEqualOrderByAdministeredDateDesc(
                            userId, med.getId(), day)
                    .ifPresent(dose -> {
                        if (dose.getDose() != null) {
                            series.put(current, dose.getDose().doubleValue());
                        }
                    });
        }
        return series;
    }

    /** The derived medication cycle day per date (honest-zero days skipped — no dose anchor yet). */
    private Map<LocalDate, Double> medicationCycleDay(UUID userId, LocalDate from, LocalDate to) {
        MedicationEntity med = medicationRepository
                .findFirstByCreatedByAndActiveTrueAndDeletedFalse(userId).orElse(null);
        if (med == null) {
            return Map.of();
        }
        Map<LocalDate, Double> series = new HashMap<>();
        for (LocalDate day = from; !day.isAfter(to); day = day.plusDays(1)) {
            int cycleDay = medicationCycleService.derive(userId, med, day).cycleDay();
            if (cycleDay > 0) {
                series.put(day, (double) cycleDay);
            }
        }
        return series;
    }

    /** Morning weight change vs the PREVIOUS calendar day — gaps yield no point (never bridged). */
    private Map<LocalDate, Double> weightDelta(UUID userId, LocalDate from, LocalDate to) {
        Map<LocalDate, Double> weights = weights(userId, from.minusDays(1), to);
        Map<LocalDate, Double> series = new HashMap<>();
        weights.forEach((day, weight) -> {
            Double previous = weights.get(day.minusDays(1));
            if (previous != null && !day.isBefore(from)) {
                series.put(day, weight - previous);
            }
        });
        return series;
    }

    /** The day's weight; of several the one recorded last. */
    private Map<LocalDate, Double> weights(UUID userId, LocalDate from, LocalDate to) {
        Map<LocalDate, Double> weights = new TreeMap<>();
        factSeries.facts(userId, Set.of(FactType.WEIGHT), from, to).stream()
                .sorted(Comparator.comparing(LifeFact::recordedAt))
                .forEach(fact -> weights.put(fact.day(), fact.measures().get(Measure.WEIGHT_KG)));
        return weights;
    }

    /**
     * 7 napos gördülő legkisebb-négyzetes súly-lejtő %/hét-ben (a lejtő kg/nap × 7 / ablakátlag
     * × 100). Honest gate: <4 mérés a gördülő ablakban ⇒ nincs adatpont. Belső ablak-kiterjesztés
     * (az ACWR mintája): a hívó [from,to]-ja változatlan.
     */
    private Map<LocalDate, Double> weightTrendPctWk(UUID userId, LocalDate from, LocalDate to) {
        Map<LocalDate, Double> weights = weights(userId, from.minusDays(6), to);
        Map<LocalDate, Double> series = new HashMap<>();
        for (LocalDate day = from; !day.isAfter(to); day = day.plusDays(1)) {
            List<double[]> points = new ArrayList<>(); // {dayIndex 0..6, weightKg}
            for (int i = 6; i >= 0; i--) {
                Double kg = weights.get(day.minusDays(i));
                if (kg != null) {
                    points.add(new double[] {6 - i, kg});
                }
            }
            if (points.size() < 4) {
                continue;
            }
            double meanX = points.stream().mapToDouble(p -> p[0]).average().orElseThrow();
            double meanY = points.stream().mapToDouble(p -> p[1]).average().orElseThrow();
            double num = 0;
            double den = 0;
            for (double[] p : points) {
                num += (p[0] - meanX) * (p[1] - meanY);
                den += (p[0] - meanX) * (p[0] - meanX);
            }
            if (den == 0) {
                continue;
            }
            double slopeKgPerDay = num / den;
            series.put(day, slopeKgPerDay * 7 / meanY * 100);
        }
        return series;
    }

    /**
     * Napi terhelés közös skálán: minden edzés percben, séta nélkül (mezo-r36n9.585). A futás és a „futás”
     * sportként logolva ugyanaz az edzés, ezért naponta a nagyobbik számít.
     * Naptári tömb — a nem-logolt nap terhelése valódi 0 (a gördülő ablakok ezt igénylik).
     */
    private double[] dailyLoad(UUID userId, LocalDate from, LocalDate to) {
        List<LifeFact> facts = factSeries.facts(userId, MetricKey.COMBINED_LOAD_MIN.reading().types(), from, to);
        DailySeries minutes = DailySeries.sum(Measure.DURATION_MIN, FactType.SPORT);
        Map<LocalDate, Double> sport = minutes.except(MetricSeriesService::runOrWalk).of(facts);
        Map<LocalDate, Double> sportRuns = minutes.except(fact -> !run(fact)).of(facts);
        Map<LocalDate, Double> runs = DailySeries.sum(Measure.DURATION_MIN, FactType.RUN).of(facts);
        Map<LocalDate, Double> gym = gymLoad(userId, facts, from, to);
        int days = (int) (to.toEpochDay() - from.toEpochDay()) + 1;
        double[] load = new double[days];
        for (int i = 0; i < days; i++) {
            LocalDate day = from.plusDays(i);
            load[i] = sport.getOrDefault(day, 0.0) + gym.getOrDefault(day, 0.0)
                    + Math.max(sportRuns.getOrDefault(day, 0.0), runs.getOrDefault(day, 0.0));
        }
        return load;
    }

    private static boolean run(LifeFact fact) {
        return SportWorkoutKinds.RUNNING.equalsIgnoreCase(fact.kind());
    }

    private static boolean runOrWalk(LifeFact fact) {
        return run(fact) || SportWorkoutKinds.isWalk(fact.kind());
    }

    /** Volume in minute equivalents; a session without a single weight (bodyweight) counts with its length. */
    private Map<LocalDate, Double> gymLoad(UUID userId, List<LifeFact> facts, LocalDate from, LocalDate to) {
        double kgPerMin = properties.patterns().loadGymKgPerMin();
        Map<UUID, Double> volumes = facts.stream().filter(fact -> fact.measures().containsKey(Measure.VOLUME_KG))
                .collect(Collectors.toMap(LifeFact::sourceId, fact -> fact.measures().get(Measure.VOLUME_KG)));
        Map<LocalDate, Double> series = new HashMap<>();
        for (WorkoutSessionEntity session : workoutSessionRepository.findDoneInstancesBetween(userId, from, to)) {
            Double volume = volumes.get(session.getId());
            series.merge(session.getDate(), volume != null ? volume / kgPerMin : minutesOf(session), Double::sum);
        }
        return series;
    }

    private static double minutesOf(WorkoutSessionEntity session) {
        int planned = session.getDurationEst() == null ? 0 : session.getDurationEst();
        int minutes = WorkoutWindowQueryService.gymMinutes(session, planned);
        return minutes > 0 ? minutes : planned; // logged afterwards: no clock, only the planned length
    }

    /**
     * A dailyLoad naptári sor sorozatként: minden nap létezik, a nem-logolt nap valódi 0 — a
     * HABITS_DONE utáni második dokumentált kivétel a "missing stays missing" szabály alól
     * (edzés-nemlét itt információ, a gördülő terhelés-ablakok ezt igénylik).
     */
    private Map<LocalDate, Double> combinedLoad(UUID userId, LocalDate from, LocalDate to) {
        double[] load = dailyLoad(userId, from, to);
        Map<LocalDate, Double> series = new HashMap<>();
        for (int i = 0; i < load.length; i++) {
            series.put(from.plusDays(i), load[i]);
        }
        return series;
    }

    /**
     * ACWR: 7 napos akut / 28 napos krónikus átlag-terhelés aránya. Az extraktor az ablak ELŐTTI
     * 28 napot is beolvassa (belső ablak-kiterjesztés — a hívó [from,to]-ja változatlan);
     * krónikus 0 → nincs adatpont.
     */
    private Map<LocalDate, Double> acwr(UUID userId, LocalDate from, LocalDate to) {
        LocalDate extendedFrom = from.minusDays(27);
        double[] load = dailyLoad(userId, extendedFrom, to);
        Map<LocalDate, Double> series = new HashMap<>();
        for (LocalDate day = from; !day.isAfter(to); day = day.plusDays(1)) {
            int idx = (int) (day.toEpochDay() - extendedFrom.toEpochDay());
            double acute = mean(load, idx - 6, idx);
            double chronic = mean(load, idx - 27, idx);
            if (chronic > 0) {
                series.put(day, acute / chronic);
            }
        }
        return series;
    }

    /** Foster-monotónia: 7 napos gördülő átlag/szórás; szórás=0 → definiálatlan, nincs adatpont. */
    private Map<LocalDate, Double> trainingMonotony(UUID userId, LocalDate from, LocalDate to) {
        LocalDate extendedFrom = from.minusDays(6);
        double[] load = dailyLoad(userId, extendedFrom, to);
        Map<LocalDate, Double> series = new HashMap<>();
        for (LocalDate day = from; !day.isAfter(to); day = day.plusDays(1)) {
            int idx = (int) (day.toEpochDay() - extendedFrom.toEpochDay());
            double mean = mean(load, idx - 6, idx);
            double sd = stdDev(load, idx - 6, idx, mean);
            if (sd > 0) {
                series.put(day, mean / sd);
            }
        }
        return series;
    }

    /** A bedtime-hour 7 napos gördülő (populációs) szórása — social jetlag jel; min. 3 nap adat. */
    private Map<LocalDate, Double> bedtimeVariability(UUID userId, LocalDate from, LocalDate to) {
        Map<LocalDate, Double> bedtimes = series(userId, MetricKey.BEDTIME_HOUR, from.minusDays(6), to);
        Map<LocalDate, Double> series = new HashMap<>();
        for (LocalDate day = from; !day.isAfter(to); day = day.plusDays(1)) {
            List<Double> window = new ArrayList<>();
            for (int i = 0; i <= 6; i++) {
                Double value = bedtimes.get(day.minusDays(i));
                if (value != null) {
                    window.add(value);
                }
            }
            if (window.size() < 3) {
                continue;
            }
            double mean = window.stream().mapToDouble(Double::doubleValue).average().orElseThrow();
            double sq = window.stream().mapToDouble(v -> (v - mean) * (v - mean)).sum();
            series.put(day, Math.sqrt(sq / window.size()));
        }
        return series;
    }

    private static double mean(double[] values, int fromIdx, int toIdx) {
        double sum = 0;
        for (int i = fromIdx; i <= toIdx; i++) {
            sum += values[i];
        }
        return sum / (toIdx - fromIdx + 1);
    }

    /** Populációs szórás a [fromIdx,toIdx] szeleten (a 7 napos Foster-ablak fix hosszú). */
    private static double stdDev(double[] values, int fromIdx, int toIdx, double mean) {
        double sq = 0;
        for (int i = fromIdx; i <= toIdx; i++) {
            sq += (values[i] - mean) * (values[i] - mean);
        }
        return Math.sqrt(sq / (toIdx - fromIdx + 1));
    }

    /** Kész szokások száma naponta — habit-soros nap 0-val is adatpont, sor nélküli nap nem. */
    private Map<LocalDate, Double> habitsDone(UUID userId, LocalDate from, LocalDate to) {
        Map<LocalDate, Double> series = new HashMap<>();
        for (HabitDayEntity habit : habitDayRepository.findByCreatedByAndHabitDateBetween(userId, from, to)) {
            double done = HabitDayEntity.STATUS_DONE.equals(habit.getStatus()) ? 1 : 0;
            series.merge(habit.getHabitDate(), done, Double::sum);
        }
        return series;
    }

    /**
     * 0/1 lezárás-sorozat (point-biserial). ritual_day sor reflexióra is születhet (mezo-b3pp.2),
     * ezért a lezárás mércéje a {@code closed_at is not null}, nem a sor léte; a 0-kat a naptár
     * adja — de csak az első valaha lezárt nap (adopció) UTÁN: előtte a hiány nem
     * "nem zárta le", hanem "még nem használta a rituálét".
     */
    private Map<LocalDate, Double> ritualClosed(UUID userId, LocalDate from, LocalDate to) {
        LocalDate adopted = ritualDayRepository.findFirstByCreatedByAndClosedAtIsNotNullOrderByRitualDateAsc(userId)
                .map(RitualDayEntity::getRitualDate).orElse(null);
        if (adopted == null) {
            return Map.of();
        }
        Set<LocalDate> closed = ritualDayRepository
                .findByCreatedByAndRitualDateBetweenAndClosedAtIsNotNull(userId, from, to).stream()
                .map(RitualDayEntity::getRitualDate)
                .collect(Collectors.toSet());
        Map<LocalDate, Double> series = new HashMap<>();
        for (LocalDate day = from.isBefore(adopted) ? adopted : from; !day.isAfter(to); day = day.plusDays(1)) {
            series.put(day, closed.contains(day) ? 1.0 : 0.0);
        }
        return series;
    }

    /** Napi szokás-XP (a habit_day saját xp_awarded oszlopa); 0 XP-s nap nem adatpont
     *  (DAILY_KCAL-minta). Az activity- és küldetés-XP az XP-világgal együtt kikerült
     *  (mezo-r36n9.97.5). */
    private Map<LocalDate, Double> dailyXp(UUID userId, LocalDate from, LocalDate to) {
        Map<LocalDate, Double> series = new HashMap<>();
        habitDayRepository.findByCreatedByAndHabitDateBetween(userId, from, to).forEach(h -> {
            if (h.getXpAwarded() != null && h.getXpAwarded() > 0) {
                series.merge(h.getHabitDate(), h.getXpAwarded().doubleValue(), Double::sum);
            }
        });
        return series;
    }

    /** 0/1 hétvége-jel (szo–vas) — tiszta naptári sorozat, kontroll-változó. */
    private static Map<LocalDate, Double> weekend(LocalDate from, LocalDate to) {
        Map<LocalDate, Double> series = new HashMap<>();
        for (LocalDate day = from; !day.isAfter(to); day = day.plusDays(1)) {
            DayOfWeek dow = day.getDayOfWeek();
            series.put(day, dow == DayOfWeek.SATURDAY || dow == DayOfWeek.SUNDAY ? 1.0 : 0.0);
        }
        return series;
    }

    /** Reflexió S1: the mean of a day's `sure` text signals — empty when the switch is off. */
    private Map<LocalDate, Double> textSignal(TextSignalSeriesService.Field field, UUID userId,
                                              LocalDate from, LocalDate to) {
        TextSignalSeriesService service = textSignalSeriesService.getIfAvailable();
        return service == null ? Map.of() : service.numeric(userId, field, from, to);
    }

    /** Reflexió S1: was anyone named in the day's text — empty when the switch is off. */
    private Map<LocalDate, Double> textSocialContact(UUID userId, LocalDate from, LocalDate to) {
        TextSignalSeriesService service = textSignalSeriesService.getIfAvailable();
        return service == null ? Map.of() : service.socialContact(userId, from, to);
    }

    /** mezo-r36n9.321: the day's demand ÷ capacity through the capacity-owned port; empty when capacity is off. */
    private Map<LocalDate, Double> capacityLoad(UUID userId, LocalDate from, LocalDate to) {
        CapacityContextPort port = capacityContext.getIfAvailable();
        return port == null ? Map.of() : port.loadSeries(userId, from, to);
    }
}
