package io.mrkuhne.mezo.feature.atlas.experiment.service;

import io.mrkuhne.mezo.api.dto.AtlasExperiment;
import io.mrkuhne.mezo.api.dto.AtlasExperimentDecisionResponse;
import io.mrkuhne.mezo.api.dto.AtlasExperimentList;
import io.mrkuhne.mezo.api.dto.AtlasExperimentResultView;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasLanguage;
import io.mrkuhne.mezo.feature.atlas.experiment.ExperimentStats;
import io.mrkuhne.mezo.feature.atlas.experiment.entity.AtlasExperimentDayEntity;
import io.mrkuhne.mezo.feature.atlas.experiment.entity.AtlasExperimentEntity;
import io.mrkuhne.mezo.feature.atlas.experiment.entity.ExperimentMetricsJson;
import io.mrkuhne.mezo.feature.atlas.experiment.entity.ExperimentSafetyJson;
import io.mrkuhne.mezo.feature.atlas.experiment.config.ExperimentProperties;
import io.mrkuhne.mezo.feature.atlas.experiment.repository.AtlasExperimentDayRepository;
import io.mrkuhne.mezo.feature.atlas.experiment.repository.AtlasExperimentRepository;
import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.companion.entity.PatternEventEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEventPayloadEnvelope;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.companion.service.PatternEventAppender;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The life cycle of an Atlas experiment: start from a validated draft, daily observations, abort, the owner's decision
 * (keep, drop, extend, repeat) and the write-back of the result to the discovery it tested.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_EXPERIMENT_SWITCH, FeaturesConfiguration.COMPANION_SWITCH},
    havingValue = "true")
public class ExperimentLifecycleService {

    /** The pattern-event channel the experiment result is written back on. */
    public static final String CHANNEL = "atlas_experiment";

    private final AtlasExperimentRepository experiments;
    private final AtlasExperimentDayRepository dayRepository;
    private final ExperimentDraftService drafts;
    private final ExperimentResultService results;
    private final ExperimentCatalogService catalog;
    private final ExperimentAssembler assembler;
    private final ExperimentProperties properties;
    private final AtlasEventService events;
    private final PatternRepository patternRepository;
    private final PatternEventAppender patternEvents;
    private final LearningPauseService learningPause;
    private final OwnerToday ownerToday;
    private final AtlasLanguage language;

    @Transactional
    public AtlasExperiment start(UUID owner, ExperimentDraftService.DraftSpec spec) {
        ExperimentDraftService.Prepared prepared = drafts.prepare(owner, spec);
        if (!prepared.draft().getSafety().getAllowed()) {
            throw new SystemRuntimeErrorException(SystemMessage.error("ATLAS_EXPERIMENT_UNSAFE").build(), HttpStatus.CONFLICT);
        }
        if (!prepared.draft().getOverlapsWith().isEmpty() && !prepared.acknowledgeOverlap()) {
            throw new SystemRuntimeErrorException(SystemMessage.error("ATLAS_EXPERIMENT_OVERLAP").build(), HttpStatus.CONFLICT);
        }
        var draft = prepared.draft();
        AtlasExperimentEntity e = new AtlasExperimentEntity();
        e.setCreatedBy(owner);
        e.setTitle(draft.getTitle());
        e.setHypothesis(draft.getHypothesis());
        e.setGoal(draft.getGoal());
        e.setProtocol(draft.getProtocol());
        String primary = prepared.primary().wireKey();
        e.setMetrics(new ExperimentMetricsJson(prepared.metrics().stream()
            .map(k -> new ExperimentMetricsJson.Item(k.wireKey(), k.wireKey().equals(primary))).toList()));
        e.setExpectedDirection(draft.getExpectedDirection());
        e.setStatus(AtlasExperimentEntity.STATUS_RUNNING);
        e.setStartDate(ownerToday.today());
        e.setPlannedDays(draft.getPlannedDays());
        e.setBaselineDays(draft.getBaselineDays());
        e.setSourcePatternId(draft.getSourceDiscoveryId());
        e.setOverlapAcknowledged(!draft.getOverlapsWith().isEmpty());
        e.setSafety(new ExperimentSafetyJson(true, List.of()));
        AtlasExperimentEntity saved = experiments.saveAndFlush(e);
        events.record(owner, AtlasEventService.EXPERIMENT_STARTED, "experiment", saved.getId(), ownerToday.now(),
            Map.of("plannedDays", saved.getPlannedDays()), "experiment_started:" + saved.getId());
        return assembler.toDto(results.compute(owner, saved));
    }

    @Transactional
    public AtlasExperiment observe(UUID owner, UUID id, LocalDate date, boolean followed, String note) {
        AtlasExperimentEntity e = requireAtlas(owner, id);
        if (!e.is(AtlasExperimentEntity.STATUS_RUNNING)) {
            throw new SystemRuntimeErrorException(SystemMessage.error("ATLAS_EXPERIMENT_NOT_RUNNING").build(), HttpStatus.CONFLICT);
        }
        if (date.isBefore(e.from()) || date.isAfter(e.to()) || date.isAfter(ownerToday.today())) {
            throw new SystemRuntimeErrorException(SystemMessage.field("VALIDATION_INVALID_VALUE", "date").build(), HttpStatus.BAD_REQUEST);
        }
        AtlasExperimentDayEntity day = dayRepository.findByExperimentIdAndDayAndCreatedByAndDeletedFalse(id, date, owner)
            .orElseGet(() -> {
                AtlasExperimentDayEntity d = new AtlasExperimentDayEntity();
                d.setCreatedBy(owner);
                d.setExperimentId(id);
                d.setDay(date);
                return d;
            });
        day.setFollowed(followed);
        day.setNote(note == null || note.isBlank() ? null : note.strip());
        dayRepository.saveAndFlush(day);
        return assembler.toDto(results.compute(owner, e));
    }

    @Transactional
    public AtlasExperiment abort(UUID owner, UUID id, String reason) {
        AtlasExperimentEntity e = requireAtlasLocked(owner, id);
        if (!e.is(AtlasExperimentEntity.STATUS_RUNNING)) {
            throw new SystemRuntimeErrorException(SystemMessage.error("ATLAS_EXPERIMENT_NOT_RUNNING").build(), HttpStatus.CONFLICT);
        }
        e.setStatus(AtlasExperimentEntity.STATUS_ABORTED);
        e.setAbortedOn(ownerToday.today());
        e.setAbortReason(reason == null || reason.isBlank() ? null : reason.strip());
        experiments.saveAndFlush(e);
        events.record(owner, AtlasEventService.EXPERIMENT_CLOSED, "experiment", id, ownerToday.now(),
            Map.of("verdict", ExperimentStats.ABORTED), "experiment_closed:" + id);
        return assembler.toDto(results.compute(owner, e));
    }

    @Transactional
    public AtlasExperimentDecisionResponse decide(UUID owner, UUID id, String decision, String note, Integer extraDays) {
        AtlasExperimentEntity e = requireAtlasLocked(owner, id);
        String lang = language.of(owner);
        boolean en = "en".equals(lang);
        if (e.getDecision() != null && !"extend".equals(e.getDecision())) {
            throw new SystemRuntimeErrorException(SystemMessage.error("ATLAS_EXPERIMENT_ALREADY_DECIDED").build(), HttpStatus.CONFLICT);
        }
        boolean aborted = e.is(AtlasExperimentEntity.STATUS_ABORTED);
        boolean ended = aborted || e.is(AtlasExperimentEntity.STATUS_COMPLETED) || ownerToday.today().isAfter(e.to());
        if ("extend".equals(decision)) {
            if (aborted || e.is(AtlasExperimentEntity.STATUS_COMPLETED)) {
                throw new SystemRuntimeErrorException(SystemMessage.error("ATLAS_EXPERIMENT_NOT_RUNNING").build(), HttpStatus.CONFLICT);
            }
            int add = extraDays == null ? properties.extendDays() : extraDays;
            if (e.windowDays() + add > ExperimentDraftService.CONTRACT_MAX_DAYS) {
                throw new SystemRuntimeErrorException(SystemMessage.field("VALIDATION_INVALID_VALUE", "extraDays").build(), HttpStatus.BAD_REQUEST);
            }
            // the safety screen refuses a plan over max-days (TOO_LONG); an extension must not get around it
            if (e.windowDays() + add > properties.maxDays()) {
                throw new SystemRuntimeErrorException(SystemMessage.error("ATLAS_EXPERIMENT_EXTEND_TOO_LONG").params(java.util.List.of(String.valueOf(properties.maxDays()))).build(), HttpStatus.CONFLICT);
            }
            e.setExtendedDays(e.getExtendedDays() + add);
            e.setDecision("extend");
            e.setDecisionNote(clean(note));
            e.setDecidedAt(ownerToday.now());
            e.setFollowUp(en ? "Extended by " + add + " days." : "Meghosszabbítva " + add + " nappal.");
            experiments.saveAndFlush(e);
            return AtlasExperimentDecisionResponse.builder().experiment(assembler.toDto(results.compute(owner, e))).build();
        }
        if (!ended) {
            throw new SystemRuntimeErrorException(SystemMessage.error("ATLAS_EXPERIMENT_NOT_ENDED").build(), HttpStatus.CONFLICT);
        }
        ExperimentResultService.Computed computed = results.compute(owner, e);
        if (!aborted) {
            e.setStatus(AtlasExperimentEntity.STATUS_COMPLETED);
        }
        e.setDecision(decision);
        e.setDecisionNote(clean(note));
        e.setDecidedAt(ownerToday.now());
        e.setFollowUp(followUp(decision, en));
        experiments.saveAndFlush(e);
        writeBack(owner, e, computed);
        events.record(owner, AtlasEventService.EXPERIMENT_CLOSED, "experiment", id, ownerToday.now(),
            Map.of("verdict", computed.verdict(), "decision", decision), "experiment_closed:" + id);
        var response = AtlasExperimentDecisionResponse.builder().experiment(assembler.toDto(results.compute(owner, e)));
        if ("repeat".equals(decision)) {
            response.nextDraft(drafts.prepare(owner, specOf(e)).draft());
        }
        return response.build();
    }

    @Transactional(readOnly = true)
    public AtlasExperiment get(UUID owner, UUID id) {
        var atlas = experiments.findByIdAndCreatedByAndDeletedFalse(id, owner);
        if (atlas.isPresent()) {
            return assembler.toDto(results.compute(owner, atlas.get()));
        }
        String lang = language.of(owner);
        return catalog.foreign(owner).stream().filter(f -> f.id().equals(id)).findFirst().map(f -> assembler.toDto(f, lang))
            .orElseThrow(ExperimentLifecycleService::notFound);
    }

    @Transactional(readOnly = true)
    public AtlasExperimentResultView result(UUID owner, UUID id) {
        AtlasExperimentEntity e = requireAtlas(owner, id);
        ExperimentResultService.Computed c = results.compute(owner, e);
        return AtlasExperimentResultView.builder()
            .experiment(assembler.toDto(c))
            .verdict(c.verdict())
            .result(results.payload(c))
            .dataQuality(c.dataQuality())
            .view(results.view(c))
            .build();
    }

    @Transactional(readOnly = true)
    public AtlasExperimentList list(UUID owner, String status) {
        String lang = language.of(owner);
        record Row(LocalDate sort, AtlasExperiment dto) {
        }
        List<Row> rows = new ArrayList<>();
        for (AtlasExperimentEntity e : experiments.findByCreatedByAndDeletedFalseOrderByStartDateDescCreatedAtDesc(owner)) {
            AtlasExperiment dto = assembler.toDto(results.compute(owner, e));
            rows.add(new Row(e.from(), dto));
        }
        for (ExperimentCatalogService.Foreign f : catalog.foreign(owner)) {
            rows.add(new Row(f.from() == null ? LocalDate.MIN : f.from(), assembler.toDto(f, lang)));
        }
        return AtlasExperimentList.builder().experiments(new ArrayList<>(rows.stream()
            .filter(r -> status == null || status.equals(r.dto().getStatus()))
            .sorted(Comparator.comparing(Row::sort).reversed())
            .map(Row::dto).toList())).build();
    }

    /** The spec that repeats an experiment: the same words, metrics and direction, a fresh baseline. */
    private static ExperimentDraftService.DraftSpec specOf(AtlasExperimentEntity e) {
        return new ExperimentDraftService.DraftSpec(e.getTitle(), e.getHypothesis(), e.getGoal(), e.getProtocol(),
            e.getMetrics().itemsOrEmpty().stream().map(m -> new ExperimentDraftService.MetricInput(m.metric(), m.primary())).toList(),
            e.getExpectedDirection(), e.getPlannedDays(), e.getBaselineDays(), e.getSourcePatternId(), false);
    }

    /**
     * Tells the pattern engine what the experiment showed, through its own event path: a user_reply event on the
     * discovery's row. A supported result counts as a confirmation and a not-supported one as a doubt in the engine's
     * belief; every other verdict is recorded neutrally. Nothing is written while learning is paused.
     */
    private void writeBack(UUID owner, AtlasExperimentEntity e, ExperimentResultService.Computed computed) {
        if (e.getSourcePatternId() == null || learningPause.isPausedDay(owner, ownerToday.today())) {
            return;
        }
        patternRepository.findByIdAndCreatedByAndDeletedFalse(e.getSourcePatternId(), owner).ifPresent(pattern -> {
            String choice = switch (computed.verdict()) {
                case ExperimentStats.SUPPORTED -> "confirm";
                case ExperimentStats.NOT_SUPPORTED -> "reject";
                default -> "experiment_" + computed.verdict();
            };
            patternEvents.append(owner, pattern.getId(), PatternEventEntity.KIND_USER_REPLY,
                PatternEventPayloadEnvelope.userReply(CHANNEL, choice, "experiment " + e.getId() + ": " + computed.verdict()));
        });
    }

    private AtlasExperimentEntity requireAtlas(UUID owner, UUID id) {
        return requireAtlas(experiments.findByIdAndCreatedByAndDeletedFalse(id, owner), owner, id);
    }

    /** Same lookup with a row lock: decide and abort run one at a time per experiment (a double tap cannot write twice). */
    private AtlasExperimentEntity requireAtlasLocked(UUID owner, UUID id) {
        return requireAtlas(experiments.findWithLockByIdAndCreatedByAndDeletedFalse(id, owner), owner, id);
    }

    private AtlasExperimentEntity requireAtlas(java.util.Optional<AtlasExperimentEntity> row, UUID owner, UUID id) {
        return row.orElseThrow(() -> {
            if (catalog.foreign(owner).stream().anyMatch(f -> f.id().equals(id))) {
                return new SystemRuntimeErrorException(SystemMessage.error("ATLAS_EXPERIMENT_READ_ONLY").build(), HttpStatus.CONFLICT);
            }
            return notFound();
        });
    }

    private static SystemRuntimeErrorException notFound() {
        return new SystemRuntimeErrorException(SystemMessage.error("ATLAS_EXPERIMENT_NOT_FOUND").build(), HttpStatus.NOT_FOUND);
    }

    private static String followUp(String decision, boolean en) {
        return switch (decision) {
            case "keep" -> en ? "You keep the protocol; look at it again in a few weeks." : "A protokoll marad; pár hét múlva érdemes újra megnézni.";
            case "drop" -> en ? "You let this experiment go." : "Elengeded ezt a kísérletet.";
            default -> en ? "You repeat it as a new experiment." : "Új kísérletként megismétled.";
        };
    }

    private static String clean(String note) {
        return note == null || note.isBlank() ? null : note.strip();
    }

    /** Used by tests and the resolver: the persisted instant of "now" in the owner's clock. */
    Instant now() {
        return ownerToday.now();
    }
}
