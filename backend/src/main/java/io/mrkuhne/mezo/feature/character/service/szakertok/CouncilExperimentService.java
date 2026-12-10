package io.mrkuhne.mezo.feature.character.service.szakertok;

import io.mrkuhne.mezo.api.dto.LogSleepRequest;
import io.mrkuhne.mezo.api.dto.SaveCheckInRequest;
import io.mrkuhne.mezo.api.dto.SzakertokAsk;
import io.mrkuhne.mezo.api.dto.SzakertokExperiment;
import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.biometrics.checkin.service.CheckInService;
import io.mrkuhne.mezo.feature.biometrics.sleep.service.SleepLogService;
import io.mrkuhne.mezo.feature.character.config.SzakertokProperties;
import io.mrkuhne.mezo.feature.character.entity.CharacterClaimEntity;
import io.mrkuhne.mezo.feature.character.entity.CharacterDimensionEntity;
import io.mrkuhne.mezo.feature.character.entity.CharacterObservationEntity;
import io.mrkuhne.mezo.feature.character.entity.ObservationDimensionKeysEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ObservationSignalsEnvelope;
import io.mrkuhne.mezo.feature.character.repository.CharacterClaimRepository;
import io.mrkuhne.mezo.feature.character.repository.CharacterDimensionRepository;
import io.mrkuhne.mezo.feature.character.repository.CharacterObservationRepository;
import io.mrkuhne.mezo.feature.character.service.CharacterExpertCatalog;
import io.mrkuhne.mezo.feature.character.service.szakertok.ExperimentResultRule.Pair;
import io.mrkuhne.mezo.feature.character.service.szakertok.ExperimentResultRule.Result;
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentDayEntity;
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentEntity;
import io.mrkuhne.mezo.feature.proactive.repository.ExperimentDayRepository;
import io.mrkuhne.mezo.feature.proactive.repository.ExperimentRepository;
import io.mrkuhne.mezo.feature.proactive.service.DailyMetricReader;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The council experiments of Szakértők (mezo-r36n9.362 S2): an expert offers a 14-day experiment, he accepts it, ticks
 * „Igen / Nem” each morning for the evening before, and code closes it with {@link ExperimentResultRule}. Everything
 * here is quiet: no push and no in-app notification is emitted for any of it.
 *
 * <p>Day semantics (builder's call 7): tick day {@code d} is „tegnap este”, asked on {@code d+1}; the day's outcome is
 * the metric read on {@code d+1}. The window is {@code start … start+totalDays-1}; a day nobody answered counts on
 * neither side. Deliberately NOT class-level transactional: {@link #tick} writes through the sleep and check-in
 * services, and the check-in save must not run inside a caller's transaction.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.CHARACTER_SWITCH, FeaturesConfiguration.COMPANION_SWITCH,
        FeaturesConfiguration.PROACTIVE_SWITCH}, havingValue = "true")
public class CouncilExperimentService {

    /** A „kevés adat” result can be extended once, by this many days. */
    static final int EXTEND_DAYS = 7;
    /** An unanswered offer is dismissed silently after this many days. */
    static final int OFFER_EXPIRES_DAYS = 3;
    /** The slot an energy value of the missing-measurement row is stored under (a plain check-in, own slot). */
    static final String ENERGY_SLOT = "12:00";
    private static final String SIGNAL_KEY = "szakertok-experiment";
    private static final short KEPT_SALIENCE = 4;


    private final ExperimentRepository experiments;
    private final ExperimentDayRepository dayRows;
    private final DailyMetricReader metrics;
    private final SzakertokProperties properties;
    private final SleepLogService sleepLogs;
    private final CheckInService checkIns;
    private final CharacterClaimRepository claims;
    private final CharacterDimensionRepository dimensions;
    private final CharacterObservationRepository observations;
    private final LearningPauseService learningPause;

    // ---------------------------------------------------------------- reads

    /** The running council experiment, if any. */
    public Optional<ExperimentEntity> active(UUID owner) {
        return council(owner, List.of(ExperimentEntity.STATUS_ACTIVE)).stream().findFirst();
    }

    /** Finished, not yet decided — the result card waits for his Megtartom / Elengedem. */
    public Optional<ExperimentEntity> undecidedResult(UUID owner) {
        return council(owner, List.of(ExperimentEntity.STATUS_COMPLETED)).stream()
                .filter(e -> e.getDecision() == null).findFirst();
    }

    public Optional<ExperimentEntity> offer(UUID owner) {
        return council(owner, List.of(ExperimentEntity.STATUS_PROPOSED)).stream().findFirst();
    }

    /** Completed and decided, newest first, at most {@code limit}. */
    public List<ExperimentEntity> closed(UUID owner, int limit) {
        return council(owner, List.of(ExperimentEntity.STATUS_COMPLETED)).stream()
                .filter(e -> e.getDecision() != null).limit(limit).toList();
    }

    public Optional<ExperimentEntity> owned(UUID owner, UUID id) {
        return experiments.findByIdAndCreatedByAndDeletedFalse(id, owner)
                .filter(e -> ExperimentEntity.SOURCE_COUNCIL.equals(e.getSource()));
    }

    private List<ExperimentEntity> council(UUID owner, List<String> statuses) {
        return experiments.findByCreatedByAndSourceAndStatusInAndDeletedFalseOrderByGeneratedAtDesc(
                owner, ExperimentEntity.SOURCE_COUNCIL, statuses);
    }

    // ---------------------------------------------------------------- decisions

    @Transactional
    public SzakertokExperiment decide(UUID owner, UUID id, String decision, LocalDate today) {
        ExperimentEntity e = owned(owner, id).orElseThrow(CouncilExperimentService::notFound);
        Instant now = Instant.now();
        switch (decision) {
            case "accept" -> {
                requireStatus(e, ExperimentEntity.STATUS_PROPOSED);
                if (active(owner).isPresent()) {
                    throw error("SZAKERTOK_EXPERIMENT_BUSY", HttpStatus.CONFLICT);
                }
                e.setStatus(ExperimentEntity.STATUS_ACTIVE);
                e.setStartDate(today);
            }
            case "dismiss" -> {
                requireStatus(e, ExperimentEntity.STATUS_PROPOSED);
                e.setStatus(ExperimentEntity.STATUS_DISMISSED);
                e.setDecidedAt(now);
            }
            case "keep", "drop" -> {
                requireStatus(e, ExperimentEntity.STATUS_COMPLETED);
                if (e.getDecision() != null) {
                    throw error("SZAKERTOK_EXPERIMENT_STATE", HttpStatus.CONFLICT);
                }
                boolean keep = "keep".equals(decision);
                e.setDecision(keep ? ExperimentEntity.DECISION_KEPT : ExperimentEntity.DECISION_DROPPED);
                e.setDecidedAt(now);
                if (keep) {
                    writeObservation(owner, e, today);
                }
            }
            case "extend" -> {
                requireStatus(e, ExperimentEntity.STATUS_COMPLETED);
                if (e.getDecision() != null || e.isExtended()
                        || !ExperimentResultRule.INSUFFICIENT.equals(e.getVerdict())) {
                    throw error("SZAKERTOK_EXPERIMENT_STATE", HttpStatus.CONFLICT);
                }
                if (active(owner).isPresent()) {
                    throw error("SZAKERTOK_EXPERIMENT_BUSY", HttpStatus.CONFLICT);
                }
                e.setStatus(ExperimentEntity.STATUS_ACTIVE);
                e.setTotalDays(e.getTotalDays() + EXTEND_DAYS);
                e.setExtended(true);
                clearVerdict(e);
            }
            default -> throw error("SZAKERTOK_EXPERIMENT_STATE", HttpStatus.CONFLICT);
        }
        return toDto(experiments.saveAndFlush(e), today);
    }

    /** A kept experiment becomes a claim through the normal path: an observation of its expert (builder's call 10). */
    private void writeObservation(UUID owner, ExperimentEntity e, LocalDate today) {
        String dimensionKey = Optional.ofNullable(e.getSourceClaimId())
                .flatMap(id -> claims.findByIdAndCreatedBy(id, owner))
                .map(CharacterClaimEntity::getDimensionId)
                .flatMap(dim -> dimensions.findByIdAndCreatedBy(dim, owner))
                .map(CharacterDimensionEntity::getKey)
                .orElseGet(() -> Optional.ofNullable(e.getExpertKey()).map(CharacterExpertCatalog::byKey)
                        .map(CharacterExpertCatalog.Expert::primaryDimensionKey).orElse(null));
        String text = "A felhasználó megtartotta a 14 napos kísérletet: „" + e.getTitle() + "”. " + e.getOutcome();
        CharacterObservationEntity observation = new CharacterObservationEntity();
        observation.setCreatedBy(owner);
        observation.setExpertKey(e.getExpertKey());
        observation.setDay(today);
        observation.setText(text);
        observation.setSalience(KEPT_SALIENCE);
        observation.setDimensionKeys(new ObservationDimensionKeysEnvelope(
                dimensionKey == null ? List.of() : List.of(dimensionKey)));
        observation.setSignals(new ObservationSignalsEnvelope(List.of(
                new ObservationSignalsEnvelope.Signal(SIGNAL_KEY, text, List.of(e.getId().toString())))));
        observations.save(observation);
    }

    // ---------------------------------------------------------------- tick

    /**
     * Stores one day's answer (and optionally the measured value of the day after). Idempotent: one row per day, the
     * last answer wins. 404 for a foreign experiment, 409 when it is not running, 400 outside its window.
     */
    public SzakertokExperiment tick(UUID owner, UUID id, LocalDate day, Boolean did, BigDecimal value, LocalDate today) {
        ExperimentEntity e = owned(owner, id).orElseThrow(CouncilExperimentService::notFound);
        requireStatus(e, ExperimentEntity.STATUS_ACTIVE);
        if (did == null && value == null) {
            throw error("SZAKERTOK_TICK_EMPTY", HttpStatus.BAD_REQUEST);
        }
        LocalDate start = e.getStartDate();
        LocalDate last = start.plusDays(e.getTotalDays() - 1L);
        LocalDate latest = today.minusDays(1).isBefore(last) ? today.minusDays(1) : last;
        if (day.isBefore(start) || day.isAfter(latest)) {
            throw error("SZAKERTOK_TICK_OUT_OF_WINDOW", HttpStatus.BAD_REQUEST);
        }
        if (value != null) {
            storeMeasurement(owner, e.getMetricKey(), day.plusDays(1), value);
        }
        if (did != null) {
            upsertDay(owner, e, day, did);
        }
        return toDto(e, today);
    }

    private void upsertDay(UUID owner, ExperimentEntity e, LocalDate day, boolean did) {
        try {
            saveDay(owner, e, day, did);
        } catch (DataIntegrityViolationException raced) {
            saveDay(owner, e, day, did);   // the other writer made the row; this time the find sees it
        }
    }

    private void saveDay(UUID owner, ExperimentEntity e, LocalDate day, boolean did) {
        ExperimentDayEntity row = dayRows.findByExperimentIdAndDay(e.getId(), day).orElseGet(() -> {
            ExperimentDayEntity fresh = new ExperimentDayEntity();
            fresh.setCreatedBy(owner);
            fresh.setExperimentId(e.getId());
            fresh.setDay(day);
            return fresh;
        });
        row.setDid(did);
        row.setUpdatedAt(Instant.now());
        dayRows.saveAndFlush(row);
    }

    /** The missing-measurement row's value goes through the normal sleep / check-in path (owner answer 2026-12-10). */
    private void storeMeasurement(UUID owner, String metric, LocalDate measureDay, BigDecimal value) {
        switch (metric) {
            case DailyMetricReader.SLEEP_QUALITY -> sleepLogs.log(owner, LogSleepRequest.builder()
                    .date(measureDay).quality(scale(value)).build());
            case DailyMetricReader.SLEEP_AVG -> {
                if (value.compareTo(new BigDecimal("0.5")) < 0 || value.compareTo(new BigDecimal("16")) > 0) {
                    throw error("SZAKERTOK_TICK_VALUE_INVALID", HttpStatus.BAD_REQUEST);
                }
                sleepLogs.log(owner, LogSleepRequest.builder()
                        .date(measureDay).durationH(value.setScale(2, RoundingMode.HALF_UP)).build());
            }
            case DailyMetricReader.ENERGY -> checkIns.save(owner, SaveCheckInRequest.builder()
                    .date(measureDay).slotTime(ENERGY_SLOT).state("done").energy(scale(value)).build());
            default -> throw error("SZAKERTOK_TICK_VALUE_INVALID", HttpStatus.BAD_REQUEST);
        }
    }

    private static int scale(BigDecimal value) {
        int rounded = value.setScale(0, RoundingMode.HALF_UP).intValueExact();
        if (rounded < 1 || rounded > 10) {
            throw error("SZAKERTOK_TICK_VALUE_INVALID", HttpStatus.BAD_REQUEST);
        }
        return rounded;
    }

    // ---------------------------------------------------------------- the daily job's steps

    /** Closes active council experiments once {@code today ≥ start + totalDays + 1}. Emits no notification. */
    @Transactional
    public int close(UUID owner, LocalDate today) {
        int closed = 0;
        for (ExperimentEntity e : council(owner, List.of(ExperimentEntity.STATUS_ACTIVE))) {
            if (e.getStartDate() == null || today.isBefore(e.getStartDate().plusDays(e.getTotalDays() + 1L))) {
                continue;
            }
            LocalDate start = e.getStartDate();
            Map<LocalDate, BigDecimal> values = metrics.values(owner, e.getMetricKey(),
                    start.plusDays(1), start.plusDays(e.getTotalDays()));
            // "Most ne tanulj": a ticked day, or the day its value is measured on, that a pause touched counts on neither side
            Set<LocalDate> paused = learningPause.pausedDays(owner, start, start.plusDays(e.getTotalDays()));
            List<Pair> pairs = dayRows.findByExperimentIdOrderByDay(e.getId()).stream()
                    .filter(d -> !paused.contains(d.getDay()) && !paused.contains(d.getDay().plusDays(1)))
                    .map(d -> new Pair(d.isDid(), values.get(d.getDay().plusDays(1)))).toList();
            Result r = ExperimentResultRule.evaluate(pairs, e.getExpectedDirection(),
                    properties.epsilonFor(e.getMetricKey()));
            e.setStatus(ExperimentEntity.STATUS_COMPLETED);
            e.setVerdict(r.verdict());
            e.setYesMean(r.yesMean());
            e.setNoMean(r.noMean());
            e.setYesDays((short) r.yesDays());
            e.setNoDays((short) r.noDays());
            e.setOutcomeGood(switch (r.verdict()) {
                case ExperimentResultRule.BETTER -> Boolean.TRUE;
                case ExperimentResultRule.WORSE -> Boolean.FALSE;
                default -> null;
            });
            e.setOutcome(ExperimentResultRule.INSUFFICIENT.equals(r.verdict())
                    ? "Kevés adat: " + r.yesDays() + " Igen és " + r.noDays() + " Nem nap volt mérve."
                    : "A te adataidban az Igen napokon " + DailyMetricReader.label(e.getMetricKey()) + " átlag "
                            + hu(r.yesMean()) + " volt, a Nem napokon " + hu(r.noMean()) + ".");
            experiments.saveAndFlush(e);
            closed++;
        }
        return closed;
    }

    /**
     * An offer nobody answered for {@value #OFFER_EXPIRES_DAYS} days is dismissed silently — and it is NOT the owner's
     * „Most nem”: {@code decidedAt} stays empty, so the proposer's 7-day quiet period follows real dismissals only.
     */
    @Transactional
    public int expireOffers(UUID owner, LocalDate today) {
        int expired = 0;
        for (ExperimentEntity e : council(owner, List.of(ExperimentEntity.STATUS_PROPOSED))) {
            LocalDate offered = e.getGeneratedAt().atZone(SzakertokFeedService.ZONE).toLocalDate();
            if (!today.isBefore(offered.plusDays(OFFER_EXPIRES_DAYS))) {
                // decidedAt stays null: only a real „Most nem” starts the proposer's quiet period (guardHolds)
                e.setStatus(ExperimentEntity.STATUS_DISMISSED);
                experiments.saveAndFlush(e);
                expired++;
            }
        }
        return expired;
    }

    // ---------------------------------------------------------------- dto

    /** The experiment as the page and the cards show it. */
    public SzakertokExperiment toDto(ExperimentEntity e, LocalDate today) {
        List<ExperimentDayEntity> rows = e.getStartDate() == null ? List.of()
                : dayRows.findByExperimentIdOrderByDay(e.getId());
        boolean canExtend = ExperimentEntity.STATUS_COMPLETED.equals(e.getStatus()) && e.getDecision() == null
                && !e.isExtended() && ExperimentResultRule.INSUFFICIENT.equals(e.getVerdict());
        return SzakertokExperiment.builder()
                .id(e.getId())
                .expertKey(e.getExpertKey())
                .title(e.getTitle())
                .hypothesis(e.getHypothesis())
                .askText(e.getAskText())
                .metricLabel(DailyMetricReader.label(e.getMetricKey()))
                .status(e.getStatus())
                .startDate(e.getStartDate())
                .totalDays(e.getTotalDays())
                .days(days(e, rows, today))
                .dayIndex(dayIndex(e, today))
                .verdict(e.getVerdict())
                .yesMean(e.getYesMean())
                .noMean(e.getNoMean())
                .yesDays(e.getYesDays() == null ? null : e.getYesDays().intValue())
                .noDays(e.getNoDays() == null ? null : e.getNoDays().intValue())
                .outcome(e.getOutcome())
                .decision(e.getDecision())
                .canExtend(canExtend)
                .build();
    }

    /** Which day of the experiment the next tick asks about („6/14”): 0 before the first answerable morning. */
    static int dayIndex(ExperimentEntity e, LocalDate today) {
        if (e.getStartDate() == null) {
            return 0;
        }
        if (ExperimentEntity.STATUS_COMPLETED.equals(e.getStatus())) {
            return e.getTotalDays();
        }
        long n = java.time.temporal.ChronoUnit.DAYS.between(e.getStartDate(), today);
        return (int) Math.max(0, Math.min(e.getTotalDays(), n));
    }

    private static List<SzakertokExperiment.DaysEnum> days(ExperimentEntity e, List<ExperimentDayEntity> rows,
                                                           LocalDate today) {
        if (e.getStartDate() == null) {
            return List.of();
        }
        Map<LocalDate, Boolean> answered = rows.stream()
                .collect(Collectors.toMap(ExperimentDayEntity::getDay, ExperimentDayEntity::isDid));
        List<SzakertokExperiment.DaysEnum> out = new ArrayList<>();
        for (int i = 0; i < e.getTotalDays(); i++) {
            LocalDate d = e.getStartDate().plusDays(i);
            Boolean did = answered.get(d);
            if (did != null) {
                out.add(did ? SzakertokExperiment.DaysEnum.DONE : SzakertokExperiment.DaysEnum.MISSED);
            } else if (d.isBefore(today.minusDays(1))) {
                out.add(SzakertokExperiment.DaysEnum.OPEN);
            } else if (d.isEqual(today.minusDays(1))) {
                out.add(SzakertokExperiment.DaysEnum.PENDING);
            } else {
                out.add(SzakertokExperiment.DaysEnum.FUTURE);
            }
        }
        return out;
    }

    /**
     * The one-tap row the tick card adds when the day after the ticked day has no value for the experiment's measured
     * value (owner answer 2026-12-10): empty when the value is there, or the experiment is not at a tick morning.
     */
    public Optional<SzakertokAsk> missingMeasurement(UUID owner, ExperimentEntity e, LocalDate today) {
        if (!ExperimentEntity.STATUS_ACTIVE.equals(e.getStatus()) || !tickMorning(e, today)
                || metrics.value(owner, e.getMetricKey(), today).isPresent()) {
            return Optional.empty();
        }
        boolean hours = DailyMetricReader.SLEEP_AVG.equals(e.getMetricKey());
        String label = switch (e.getMetricKey()) {
            case DailyMetricReader.SLEEP_QUALITY -> "Milyen volt az alvásod minősége?";
            case DailyMetricReader.SLEEP_AVG -> "Hány órát aludtál?";
            default -> "Mekkora most az energiád?";
        };
        return Optional.of(SzakertokAsk.builder()
                .metric(SzakertokAsk.MetricEnum.fromValue(e.getMetricKey()))
                .label(label)
                .input(hours ? SzakertokAsk.InputEnum.HOURS : SzakertokAsk.InputEnum.SCALE)
                .day(today)
                .build());
    }

    /** True when yesterday is a day of the window — the morning the tick asks about it. */
    boolean tickMorning(ExperimentEntity e, LocalDate today) {
        LocalDate yesterday = today.minusDays(1);
        return e.getStartDate() != null && !yesterday.isBefore(e.getStartDate())
                && !yesterday.isAfter(e.getStartDate().plusDays(e.getTotalDays() - 1L));
    }

    public boolean answeredDay(ExperimentEntity e, LocalDate day) {
        return dayRows.findByExperimentIdAndDay(e.getId(), day).isPresent();
    }

    // ---------------------------------------------------------------- helpers

    /** „7,4” — one decimal, decimal comma. */
    public static String hu(BigDecimal v) {
        return v == null ? "–" : v.setScale(1, RoundingMode.HALF_UP).toPlainString().replace('.', ',');
    }

    private static void clearVerdict(ExperimentEntity e) {
        e.setVerdict(null);
        e.setYesMean(null);
        e.setNoMean(null);
        e.setYesDays(null);
        e.setNoDays(null);
        e.setOutcome(null);
        e.setOutcomeGood(null);
    }

    private static void requireStatus(ExperimentEntity e, String status) {
        if (!status.equals(e.getStatus())) {
            throw error("SZAKERTOK_EXPERIMENT_STATE", HttpStatus.CONFLICT);
        }
    }

    private static SystemRuntimeErrorException notFound() {
        return error("SZAKERTOK_EXPERIMENT_NOT_FOUND", HttpStatus.NOT_FOUND);
    }

    private static SystemRuntimeErrorException error(String code, HttpStatus status) {
        return new SystemRuntimeErrorException(SystemMessage.error(code).build(), status);
    }
}
