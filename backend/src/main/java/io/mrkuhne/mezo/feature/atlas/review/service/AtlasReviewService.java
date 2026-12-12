package io.mrkuhne.mezo.feature.atlas.review.service;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.api.dto.AtlasChoicePayload;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasResponse;
import io.mrkuhne.mezo.api.dto.AtlasReviewDateRange;
import io.mrkuhne.mezo.api.dto.AtlasReviewPeriodList;
import io.mrkuhne.mezo.api.dto.AtlasReviewPeriodOption;
import io.mrkuhne.mezo.api.dto.AtlasReviewScene;
import io.mrkuhne.mezo.api.dto.AtlasReviewStoryboard;
import io.mrkuhne.mezo.api.dto.AtlasSuggestedAction;
import io.mrkuhne.mezo.api.dto.AtlasUncertainty;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlocks;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceBag;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasBlockComposer;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasLanguage;
import io.mrkuhne.mezo.feature.atlas.core.stats.UncertaintyRules;
import io.mrkuhne.mezo.feature.atlas.review.config.ReviewProperties;
import io.mrkuhne.mezo.feature.atlas.review.entity.ReviewStoryboardEntity;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewMetric;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewPeriod;
import io.mrkuhne.mezo.feature.atlas.review.model.SceneDraft;
import io.mrkuhne.mezo.feature.atlas.review.repository.ReviewStoryboardRepository;
import io.mrkuhne.mezo.feature.auth.service.LearningPauseService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.train.service.LoggedSessionReadPort;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
import java.time.temporal.TemporalAdjusters;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.TreeMap;
import java.util.TreeSet;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;

/**
 * The period review storyboard: resolve the period in the owner's calendar, read the facts, build the scenes, let an
 * enabled narration switch reword scenes that pass the guard, and keep the storyboard of a completed period so it is
 * reused while the data behind it is unchanged. A running period is computed on every call and never stored.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_REVIEW_SWITCH, havingValue = "true")
public class AtlasReviewService {

    static final int SCHEMA_VERSION = 1;
    private static final TypeReference<LinkedHashMap<String, Object>> MAP = new TypeReference<>() { };

    private final ReviewFactsService factsService;
    private final ReviewSceneBuilder sceneBuilder;
    private final ObjectProvider<ReviewNarrationService> narration;
    private final AtlasBlockComposer composer;
    private final ReviewStoryboardRepository repository;
    private final AtlasEventService events;
    private final AtlasLanguage language;
    private final OwnerToday ownerToday;
    private final ObjectMapper objectMapper;
    private final ReviewProperties properties;
    private final UncertaintyRules uncertaintyRules;
    private final ReviewSeriesReader reader;
    private final LoggedSessionReadPort sessionPort;
    private final AtlasDataUseService dataUse;
    private final LearningPauseService learningPause;

    @Transactional
    public AtlasReviewStoryboard storyboard(UUID owner, String kind, LocalDate from, LocalDate to, boolean refresh) {
        LocalDate today = ownerToday.today();
        ReviewPeriod period = ReviewPeriods.resolve(kind, from, to, today);
        ReviewPeriod previous = ReviewPeriods.previous(period, today);
        String lang = language.of(owner);
        ReviewFacts facts = factsService.gather(owner, period, previous);
        boolean narrate = narration.getIfAvailable() != null;
        String hash = hash(lang + "|" + narrate + "|" + facts);

        Optional<ReviewStoryboardEntity> stored = period.completed()
            ? repository.findByCreatedByAndKindAndPeriodFromAndPeriodToAndDeletedFalse(owner, period.kind(), period.from(), period.to())
            : Optional.empty();
        if (stored.isPresent() && !refresh && hash.equals(stored.get().getInputHash())) {
            return objectMapper.convertValue(stored.get().getPayload(), AtlasReviewStoryboard.class);
        }

        UUID id = stored.map(ReviewStoryboardEntity::getId).orElseGet(UUID::randomUUID);
        AtlasReviewStoryboard built = assemble(owner, id, facts, lang, period.completed());
        if (period.completed()) {
            ReviewStoryboardEntity row = stored.orElseGet(() -> {
                ReviewStoryboardEntity e = new ReviewStoryboardEntity();
                e.setCreatedBy(owner);
                e.setKind(period.kind());
                e.setPeriodFrom(period.from());
                e.setPeriodTo(period.to());
                return e;
            });
            row.setInputHash(hash);
            row.setNarrativeSource(built.getNarrativeSource());
            row.setPayload(objectMapper.convertValue(built, MAP));
            ReviewStoryboardEntity saved = repository.saveAndFlush(row);
            built.setId(saved.getId());
            saved.setPayload(objectMapper.convertValue(built, MAP));
            if (stored.isEmpty() && !ReviewPeriod.CUSTOM.equals(period.kind())) {
                events.record(owner, AtlasEventService.REVIEW_READY, "review", saved.getId(), ownerToday.now(),
                    Map.of("kind", period.kind(), "from", period.from().toString(), "to", period.to().toString()),
                    "review:" + period.kind() + ":" + period.from() + ".." + period.to());
            }
        }
        return built;
    }

    /** The facts and scenes of a period without a model, a store or an event: for the {@code review_summary} block request. */
    @Transactional(readOnly = true)
    public List<SceneDraft> scenes(UUID owner, String kind, LocalDate from, String lang) {
        LocalDate today = ownerToday.today();
        ReviewPeriod period = ReviewPeriods.resolve(kind, from, null, today);
        ReviewFacts facts = factsService.gather(owner, period, ReviewPeriods.previous(period, today));
        return sceneBuilder.build(facts, lang);
    }

    private AtlasReviewStoryboard assemble(UUID owner, UUID id, ReviewFacts facts, String lang, boolean completed) {
        List<SceneDraft> drafts = sceneBuilder.build(facts, lang);
        ReviewNarrationService narrator = narration.getIfAvailable();
        Map<String, String> accepted = narrator == null ? Map.of() : narrator.rewrite(owner, lang, drafts, facts.quotes());
        EvidenceBag bag = new EvidenceBag();
        List<AtlasReviewScene> scenes = new ArrayList<>();
        List<AtlasSuggestedAction> actions = new ArrayList<>();
        for (SceneDraft draft : drafts) {
            List<AtlasBlock> blocks = new ArrayList<>();
            for (int i = 0; i < draft.blocks().size(); i++) {
                blocks.add(AtlasBlocks.withId(draft.id() + "-" + (i + 1), draft.blocks().get(i)));
            }
            AtlasResponse wrapped = composer.wrap(blocks, draft.evidence());
            draft.evidence().forEach(bag::add);
            boolean model = accepted.containsKey(draft.id());
            scenes.add(AtlasReviewScene.builder().id(draft.id()).kind(draft.kind()).title(draft.title())
                .narrative(model ? accepted.get(draft.id()) : draft.narrative())
                .narrativeSource(model ? "model" : "computed").blocks(wrapped.getBlocks())
                .evidenceRefs(draft.evidence().stream().map(AtlasEvidenceRef::getId).toList()).emphasis(draft.emphasis()).build());
            if (ReviewSceneBuilder.NEXT.equals(draft.kind())) {
                actions.addAll(actionsOf(draft));
            }
        }
        boolean hasDiscoveries = scenes.stream().anyMatch(s -> ReviewSceneBuilder.DISCOVERIES.equals(s.getKind()));
        if (hasDiscoveries && actions.size() < 4) {
            actions.add(AtlasSuggestedAction.builder().id("a-discoveries").kind("navigate")
                .label(new io.mrkuhne.mezo.feature.atlas.review.model.Fmt(lang).t("Felfedezések megnyitása", "Open discoveries"))
                .destination("discoveries").build());
        }
        LocalDate year = ownerToday.today();
        return AtlasReviewStoryboard.builder().id(id).schemaVersion(SCHEMA_VERSION).kind(facts.period().kind())
            .periodState(completed ? "completed" : "running")
            .period(AtlasReviewDateRange.builder().from(facts.period().from()).to(facts.period().to()).build())
            .comparedWith(AtlasReviewDateRange.builder().from(facts.previous().from()).to(facts.previous().to()).build())
            .title(sceneBuilder.title(facts.period(), lang, year.getYear())).scenes(scenes)
            .uncertainty(uncertainty(facts, lang))
            .narrativeSource(accepted.isEmpty() ? "computed" : "model")
            .evidence(bag.all()).suggestedActions(actions.subList(0, Math.min(4, actions.size())))
            .generatedAt(OffsetDateTime.ofInstant(ownerToday.now(), ZoneOffset.UTC)).build();
    }

    private List<AtlasSuggestedAction> actionsOf(SceneDraft next) {
        List<AtlasSuggestedAction> out = new ArrayList<>();
        for (AtlasBlock block : next.blocks()) {
            Object options = block.getPayload().get("options");
            if (options instanceof List<?> list) {
                int n = 1;
                for (Object o : list) {
                    if (o instanceof Map<?, ?> m && m.get("label") != null && m.get("message") != null && n <= 3) {
                        out.add(AtlasSuggestedAction.builder().id("a" + n).kind("chat")
                            .label(String.valueOf(m.get("label"))).message(String.valueOf(m.get("message"))).build());
                        n++;
                    }
                }
            }
        }
        return out;
    }

    private AtlasUncertainty uncertainty(ReviewFacts f, String lang) {
        var fmt = new io.mrkuhne.mezo.feature.atlas.review.model.Fmt(lang);
        int sample = f.metrics().stream().mapToInt(ReviewFacts.MetricFact::n).sum()
            + (f.sessions() == null ? 0 : f.sessions().activeDays());
        if (f.metrics().isEmpty() && f.sessions() == null) {
            sample = f.daysWithData();
        }
        double coverage = f.metrics().isEmpty()
            ? (double) f.daysWithData() / Math.max(1, f.period().dataDays())
            : f.metrics().stream().mapToDouble(ReviewFacts.MetricFact::coverage).average().orElse(0);
        List<String> reasons = new ArrayList<>();
        if (!f.period().completed()) {
            reasons.add("recent_change");
        }
        AtlasUncertainty base = uncertaintyRules.of(sample, coverage, reasons.toArray(String[]::new));
        List<String> notes = new ArrayList<>();
        if (!f.switchedOffDomains().isEmpty()) {
            notes.add(fmt.t("Kikapcsolt adatkör, ezért kimaradt: ", "Switched off, so left out: ")
                + f.switchedOffDomains().stream().map(d -> domainName(d, fmt)).reduce((a, b) -> a + ", " + b).orElse("") + ".");
        }
        if (f.pausedDays() > 0) {
            notes.add(fmt.t(f.pausedDays() + " nap a tanulási szünet miatt kimaradt.", f.pausedDays() + " days were left out because of the learning pause."));
        }
        if (!f.thinMetrics().isEmpty()) {
            notes.add(fmt.t("Kevés adat miatt kimaradt: ", "Too little data, so left out: ")
                + f.thinMetrics().stream().map(m -> m.label(lang)).reduce((a, b) -> a + ", " + b).orElse("") + ".");
        }
        if (!f.period().completed()) {
            notes.add(fmt.t("Az időszak még tart.", "The period is still running."));
        }
        if (!notes.isEmpty()) {
            String note = String.join(" ", notes);
            base.setNote(note.length() <= 400 ? note : note.substring(0, 399) + "…");
        }
        return base;
    }

    private static String domainName(String domain, io.mrkuhne.mezo.feature.atlas.review.model.Fmt fmt) {
        return switch (domain) {
            case "sleep" -> fmt.t("alvás", "sleep");
            case "recovery" -> fmt.t("regeneráció", "recovery");
            case "training" -> fmt.t("edzés", "training");
            case "nutrition" -> fmt.t("táplálkozás", "nutrition");
            case "mood" -> fmt.t("hangulat", "mood");
            case "habits" -> fmt.t("szokások", "habits");
            case "journal" -> fmt.t("napló", "journal");
            case "memory" -> fmt.t("emlékezet", "memory");
            default -> domain;
        };
    }

    // ---- the periods worth a review ------------------------------------------------------------------------------------------

    /** Weeks, months and the last calendar year that have enough days with data, newest first; no storyboard is built. */
    @Transactional(readOnly = true)
    public AtlasReviewPeriodList periods(UUID owner) {
        LocalDate today = ownerToday.today();
        LocalDate lastWeekStart = today.with(TemporalAdjusters.previousOrSame(java.time.DayOfWeek.MONDAY)).minusWeeks(1);
        LocalDate earliestWeek = lastWeekStart.minusWeeks(properties.periodListWeeks() - 1L);
        LocalDate lastYearStart = today.withDayOfYear(1).minusYears(1);
        LocalDate readFrom = earliestWeek.isBefore(lastYearStart) ? earliestWeek : lastYearStart;
        Set<LocalDate> paused = learningPause.pausedDays(owner, readFrom, today);
        Set<LocalDate> days = new TreeSet<>();
        for (ReviewMetric metric : List.of(ReviewMetric.SLEEP, ReviewMetric.KCAL, ReviewMetric.MOOD, ReviewMetric.LOAD)) {
            if (dataUse.allowed(owner, metric.domain())) {
                reader.series(owner, metric, readFrom, today).forEach((day, value) -> {
                    if (value != null && !(metric == ReviewMetric.LOAD && value == 0.0)) {
                        days.add(day);
                    }
                });
            }
        }
        if (dataUse.allowed(owner, "training")) {
            days.addAll(sessionPort.loggedSessionsByDay(owner, readFrom, today, ownerToday.zone()).keySet());
        }
        days.removeAll(paused);

        List<AtlasReviewPeriodOption> out = new ArrayList<>();
        for (LocalDate start = lastWeekStart; !start.isBefore(earliestWeek); start = start.minusWeeks(1)) {
            option(out, ReviewPeriod.WEEK, start, start.plusDays(6), days);
        }
        LocalDate monthStart = today.withDayOfMonth(1).minusMonths(1);
        for (int i = 0; i < 12; i++) {
            option(out, ReviewPeriod.MONTH, monthStart, monthStart.with(TemporalAdjusters.lastDayOfMonth()), days);
            monthStart = monthStart.minusMonths(1);
        }
        option(out, ReviewPeriod.YEAR, lastYearStart, lastYearStart.with(TemporalAdjusters.lastDayOfYear()), days);
        out.sort((a, b) -> {
            int byEnd = b.getTo().compareTo(a.getTo());
            return byEnd != 0 ? byEnd : Integer.compare(rank(a.getKind()), rank(b.getKind()));
        });
        return AtlasReviewPeriodList.builder().periods(out).build();
    }

    private void option(List<AtlasReviewPeriodOption> out, String kind, LocalDate from, LocalDate to, Set<LocalDate> days) {
        long with = days.stream().filter(d -> !d.isBefore(from) && !d.isAfter(to)).count();
        if (with < properties.periodListMinDays()) {
            return;
        }
        long span = ChronoUnit.DAYS.between(from, to) + 1;
        out.add(AtlasReviewPeriodOption.builder().kind(kind).from(from).to(to).daysWithData((int) with)
            .coverage(BigDecimal.valueOf((double) with / span).setScale(2, RoundingMode.HALF_UP)).build());
    }

    private static int rank(String kind) {
        return switch (kind) {
            case ReviewPeriod.YEAR -> 0;
            case ReviewPeriod.MONTH -> 1;
            default -> 2;
        };
    }

    private static String hash(String text) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(text.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            throw new io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException(
                io.mrkuhne.mezo.techcore.exception.SystemMessage.error("INTERNAL_ERROR").build(),
                org.springframework.http.HttpStatus.INTERNAL_SERVER_ERROR);
        }
    }
}
