package io.mrkuhne.mezo.feature.character.service.szakertok;

import io.mrkuhne.mezo.api.dto.SzakertokCard;
import io.mrkuhne.mezo.api.dto.SzakertokDataMetric;
import io.mrkuhne.mezo.api.dto.SzakertokDataStatus;
import io.mrkuhne.mezo.api.dto.SzakertokOpinion;
import io.mrkuhne.mezo.api.dto.SzakertokPage;
import io.mrkuhne.mezo.api.dto.SzakertokPrediction;
import io.mrkuhne.mezo.api.dto.SzakertokRecord;
import io.mrkuhne.mezo.api.dto.SzakertokToday;
import io.mrkuhne.mezo.api.dto.SzakertokWeeklyHalf;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.character.entity.CharacterClaimEntity;
import io.mrkuhne.mezo.feature.character.entity.CharacterSzakertokDayEntity;
import io.mrkuhne.mezo.feature.character.repository.CharacterClaimRepository;
import io.mrkuhne.mezo.feature.character.repository.CharacterSzakertokDayRepository;
import io.mrkuhne.mezo.feature.character.service.szakertok.SzakertokCardPicker.Candidates;
import io.mrkuhne.mezo.feature.character.service.szakertok.SzakertokCardPicker.Pick;
import io.mrkuhne.mezo.feature.character.service.CharacterExpertCatalog;
import io.mrkuhne.mezo.feature.character.service.szakertok.SzakertokRecordService.ExpertRecord;
import io.mrkuhne.mezo.feature.companion.feedback.entity.MessageFeedbackEntity;
import io.mrkuhne.mezo.feature.companion.feedback.repository.MessageFeedbackRepository;
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentEntity;
import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import io.mrkuhne.mezo.feature.proactive.repository.PredictionRepository;
import io.mrkuhne.mezo.feature.proactive.service.DailyMetricReader;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;

/**
 * The feed behind the Ma „Szakértők” row and the „Boop szakértői” page (mezo-r36n9.362). S1 filled the „Így van?”
 * question (an expert opinion, kind CONFIRM) and the quiet fallback (RECORD); S2 adds the running experiment's tick
 * (always first), the finished experiment's result and the experiment offer; S3 adds the prediction result and the new
 * prediction (through the same pick) and turns the quiet fallback into the best expert's record once one exists.
 *
 * <p>The day's pick is stored ({@code character_szakertok_day}) so it stays put across refetches: answering the opinion
 * must not make the next-oldest opinion appear in its place. Deliberately NOT {@code @Transactional}: the unique
 * (owner, day) row can race between two fetches, and the loser re-reads instead of poisoning a transaction.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.CHARACTER_SWITCH, havingValue = "true")
public class SzakertokFeedService {

    public static final ZoneId ZONE = ZoneId.of("Europe/Budapest");
    /** An answered opinion is not asked again for this long. */
    static final int REASK_GAP_DAYS = 60;
    private static final int PAGE_OPINIONS = 20;
    private static final int PAGE_CLOSED = 10;
    /** The page lists this many resolved predictions (newest first) after the pending ones. */
    private static final int PAGE_RESOLVED = 10;
    /** A resolved prediction is told on Ma for this many days after it resolved. */
    private static final int RESULT_WINDOW_DAYS = 7;
    /** The expert key of cards no single expert owns (the quiet fallback) — the client draws Boop's own sky for it. */
    private static final String BOOP = "boop";

    private final AppUserRepository users;
    private final CharacterClaimRepository claims;
    private final CharacterSzakertokDayRepository days;
    private final SzakertokRecordService records;
    private final PredictionRepository predictions;
    /** His „Hasznos volt?” answers on Boop's weekly predictions (companion feedback, read directly; mezo-r36n9.457). */
    private final MessageFeedbackRepository feedback;
    private final io.mrkuhne.mezo.feature.auth.service.LearningPauseService learningPause;
    private final io.mrkuhne.mezo.feature.character.config.SzakertokProperties properties;
    /** Absent when the companion or proactive switch is off — then there are no experiments, only opinions. */
    private final ObjectProvider<CouncilExperimentService> experimentService;
    /** Absent without the companion / proactive switches — then no data signal is given either. */
    private final ObjectProvider<SzakertokProposer> proposer;

    public SzakertokToday today(UUID owner) {
        return today(owner, LocalDate.now(ZONE));
    }

    SzakertokToday today(UUID owner, LocalDate day) {
        return today(owner, day, Instant.now());
    }

    /** The feed as of {@code now} — public so a test can pin the clock against the daily job's local time. */
    public SzakertokToday today(UUID owner, LocalDate day, Instant now) {
        List<CharacterClaimEntity> active = shownOpinions(owner);
        if (!available(owner)) {
            return SzakertokToday.builder().available(false).day(day).cards(List.of()).build();
        }
        Optional<SzakertokCard> weekly = weeklyCard(owner, day);
        if (weekly.isPresent()) {
            // the weekly day (mezo-r36n9.457): Boop's weekly result + new prediction come ahead of the day's pick. Read
            // time only — nothing is stored, so the day's normal pick is neither used up nor re-picked.
            List<SzakertokCard> cards = new ArrayList<>();
            experiments().flatMap(c -> tickCard(owner, c, day)).ifPresent(cards::add);
            cards.add(weekly.get());
            statusCard(owner, day, now).ifPresent(cards::add);
            return SzakertokToday.builder().available(true).day(day).cards(cards).build();
        }
        Optional<CharacterSzakertokDayEntity> row = days.findByCreatedByAndDay(owner, day);
        if (row.isPresent() && predatesJob(row.get(), day, now)) {
            // picked before the daily job (05:40) made today's offers / predictions: pick once more, now with them
            days.hardDelete(row.get().getId());
            row = Optional.empty();
        }
        if (row.isEmpty()) {
            row = pickAndStore(owner, day);
        }
        List<SzakertokCard> cards = new ArrayList<>();
        experiments().flatMap(c -> tickCard(owner, c, day)).ifPresent(cards::add);
        row.flatMap(r -> toCard(owner, r, day)).ifPresent(cards::add);
        if (cards.isEmpty()) {
            cards.add(recordCard(owner, active.size()));
        }
        statusCard(owner, day, now).ifPresent(cards::add);
        return SzakertokToday.builder().available(true).day(day).cards(cards).build();
    }

    public SzakertokPage page(UUID owner) {
        boolean available = available(owner);
        List<CharacterClaimEntity> opinions = available ? shownOpinions(owner) : List.of();
        return SzakertokPage.builder()
                .available(available)
                .experts(SzakertokCatalog.SHOWN)
                .opinionCount(opinions.size())
                .dataStatus(available ? dataStatus(owner, LocalDate.now(ZONE)).map(SzakertokFeedService::toDto).orElse(null) : null)
                .running(experiments().flatMap(c -> c.active(owner).map(e -> c.toDto(e, LocalDate.now(ZONE)))).orElse(null))
                .closed(experiments().map(c -> c.closed(owner, PAGE_CLOSED).stream()
                        .map(e -> c.toDto(e, LocalDate.now(ZONE))).toList()).orElse(List.of()))
                .records(records.records(owner).stream().map(SzakertokFeedService::toRecordDto).toList())
                .opinions(opinions.stream().limit(PAGE_OPINIONS).map(c -> SzakertokOpinion.builder()
                        .claimId(c.getId()).expertKey(c.getProposedBy()).text(c.getText()).build()).toList())
                .predictions(available ? pagePredictions(owner, LocalDate.now(ZONE)) : List.of())
                .build();
    }

    /**
     * Boop's pending weekly predictions, then the experts' pending ones (soonest deadline first), then the last resolved
     * ones of both streams, newest first (mezo-r36n9.457). Legacy direction rows and expired ones are never listed.
     */
    private List<SzakertokPrediction> pagePredictions(UUID owner, LocalDate today) {
        List<SzakertokPrediction> out = new ArrayList<>();
        List<PredictionEntity> weeklyPending = predictions
                .findByCreatedByAndExpertKeyIsNullAndTargetValueIsNotNullAndStatusInOrderByResolvedAtDesc(owner,
                        List.of(PredictionEntity.STATUS_PENDING)).stream()
                .sorted(Comparator.comparing(PredictionEntity::getValidTo).thenComparing(PredictionEntity::getGeneratedAt))
                .toList();
        List<PredictionEntity> resolved = java.util.stream.Stream.concat(
                        records.resolved(owner).stream().filter(p -> SzakertokCatalog.shown(p.getExpertKey())),
                        records.weeklyResolved(owner).stream())
                .filter(p -> p.getResolvedAt() != null)
                .sorted(Comparator.comparing(PredictionEntity::getResolvedAt).reversed())
                .limit(PAGE_RESOLVED)
                .toList();
        Map<UUID, String> answers = feedbackOf(owner, resolved.stream().filter(p -> p.getExpertKey() == null).toList());
        weeklyPending.forEach(p -> out.add(weeklyDto(p, SzakertokPrediction.StatusEnum.PENDING,
                WeeklyPredictionView.pendingNote(p.getValidTo(), today), null)));
        predictions.findByCreatedByAndExpertKeyIsNotNullAndStatusInOrderByResolvedAtAsc(owner,
                        List.of(PredictionEntity.STATUS_PENDING)).stream()
                .filter(p -> SzakertokCatalog.shown(p.getExpertKey()) && p.getValidTo() != null)
                .sorted(Comparator.comparing(PredictionEntity::getValidTo))
                .forEach(p -> out.add(predictionDto(p, SzakertokPrediction.StatusEnum.PENDING, deadline(p.getValidTo(), today))));
        for (PredictionEntity p : resolved) {
            boolean hit = PredictionEntity.STATUS_VALIDATED.equals(p.getStatus());
            SzakertokPrediction.StatusEnum status = hit ? SzakertokPrediction.StatusEnum.HIT : SzakertokPrediction.StatusEnum.MISS;
            out.add(p.getExpertKey() == null
                    ? weeklyDto(p, status, p.getActual(), answers.get(p.getId()))
                    : predictionDto(p, status, p.getActual()));
        }
        return out;
    }

    private static SzakertokPrediction predictionDto(PredictionEntity p, SzakertokPrediction.StatusEnum status, String note) {
        return SzakertokPrediction.builder()
                .id(p.getId())
                .expertKey(p.getExpertKey())
                .status(status)
                .sentence(p.getBasis())
                .value(p.getTargetValue() == null ? null : threshold(p))
                .metricLabel(p.getMetricKey() == null ? null : unitLabel(p.getMetricKey()))
                .note(note)
                .weekly(false)
                .build();
    }

    /** A number-based weekly prediction under Boop's voice: the title is its sentence, the basis stays the reasoning. */
    private static SzakertokPrediction weeklyDto(PredictionEntity p, SzakertokPrediction.StatusEnum status, String note,
                                                 String answer) {
        return SzakertokPrediction.builder()
                .id(p.getId())
                .expertKey(BOOP)
                .status(status)
                .sentence(p.getTitle())
                .value(WeeklyPredictionView.value(p.getTargetOp(), p.getTargetValue()))
                .metricLabel(WeeklyPredictionView.metricLabel(p.getMetricKey()))
                .note(note)
                .weekly(true)
                .baseline(WeeklyPredictionView.baseline(p.getMetricKey(), p.getBaselineValue()))
                .feedback(answer == null ? null : SzakertokPrediction.FeedbackEnum.fromValue(answer))
                .build();
    }

    /** His current „Hasznos volt?” answer (up | down) per weekly prediction id; neutral or none is absent. */
    private Map<UUID, String> feedbackOf(UUID owner, List<PredictionEntity> weekly) {
        if (weekly.isEmpty()) {
            return Map.of();
        }
        Map<UUID, String> out = new HashMap<>();
        feedback.findByCreatedByAndArtifactKindAndArtifactIdInAndDeletedFalse(owner, MessageFeedbackEntity.KIND_PREDICTION,
                        weekly.stream().map(PredictionEntity::getId).toList())
                .stream()
                .filter(f -> "up".equals(f.getVerdict()) || "down".equals(f.getVerdict()))
                .forEach(f -> out.put(f.getArtifactId(), f.getVerdict()));
        return out;
    }

    /**
     * The WEEKLY card (mezo-r36n9.457), on the weekly day only: the local day this week's first number-based weekly
     * prediction was made (normally Monday, Tuesday after a catch-up), or Monday when only last week's result exists.
     * {@code result} = last week's first resolved one, {@code prediction} = this week's first pending one; empty when
     * neither exists.
     */
    private Optional<SzakertokCard> weeklyCard(UUID owner, LocalDate day) {
        LocalDate week = day.with(java.time.temporal.TemporalAdjusters.previousOrSame(java.time.DayOfWeek.MONDAY));
        List<PredictionEntity> thisWeek = predictions
                .findByCreatedByAndWeekStartAndExpertKeyIsNullAndTargetValueIsNotNullOrderByGeneratedAtAsc(owner, week);
        Optional<PredictionEntity> result = predictions
                .findByCreatedByAndWeekStartAndExpertKeyIsNullAndTargetValueIsNotNullOrderByGeneratedAtAsc(owner, week.minusDays(7))
                .stream()
                .filter(p -> PredictionEntity.STATUS_VALIDATED.equals(p.getStatus())
                        || PredictionEntity.STATUS_MISSED.equals(p.getStatus()))
                .findFirst();
        LocalDate weeklyDay = !thisWeek.isEmpty() ? thisWeek.getFirst().getGeneratedAt().atZone(ZONE).toLocalDate()
                : result.isPresent() ? week : null;
        List<PredictionEntity> pending = thisWeek.stream()
                .filter(p -> PredictionEntity.STATUS_PENDING.equals(p.getStatus())).toList();
        if (!day.equals(weeklyDay) || (result.isEmpty() && pending.isEmpty())) {
            return Optional.empty();
        }
        Map<UUID, String> answers = feedbackOf(owner, result.map(List::of).orElse(List.of()));
        return Optional.of(SzakertokCard.builder()
                .kind(SzakertokCard.KindEnum.WEEKLY)
                .expertKey(BOOP)
                .answered(false)
                .title("Boop · a héted jóslata")
                .result(result.map(p -> SzakertokWeeklyHalf.builder()
                        .predictionId(p.getId())
                        .sentence(p.getTitle())
                        .value(WeeklyPredictionView.value(p.getTargetOp(), p.getTargetValue()))
                        .metricLabel(WeeklyPredictionView.metricLabel(p.getMetricKey()))
                        .note(p.getActual())
                        .baseline(WeeklyPredictionView.baseline(p.getMetricKey(), p.getBaselineValue()))
                        .hit(PredictionEntity.STATUS_VALIDATED.equals(p.getStatus()))
                        .feedback(answers.containsKey(p.getId())
                                ? SzakertokWeeklyHalf.FeedbackEnum.fromValue(answers.get(p.getId())) : null)
                        .build()).orElse(null))
                .prediction(pending.isEmpty() ? null : SzakertokWeeklyHalf.builder()
                        .predictionId(pending.getFirst().getId())
                        .sentence(pending.getFirst().getTitle())
                        .value(WeeklyPredictionView.value(pending.getFirst().getTargetOp(), pending.getFirst().getTargetValue()))
                        .metricLabel(WeeklyPredictionView.metricLabel(pending.getFirst().getMetricKey()))
                        .note(WeeklyPredictionView.PENDING_NOTE)
                        .baseline(WeeklyPredictionView.baseline(pending.getFirst().getMetricKey(),
                                pending.getFirst().getBaselineValue()))
                        .build())
                .more(pending.size() > 1 ? pending.size() - 1 : null)
                .build());
    }

    /** „< 6,5” — the comparison and the threshold. */
    private static String threshold(PredictionEntity p) {
        return (PredictionEntity.OP_LT.equals(p.getTargetOp()) ? "<" : ">") + " " + plain(p.getTargetValue());
    }

    private Optional<SzakertokProposer.DataStatus> dataStatus(UUID owner, LocalDate day) {
        return Optional.ofNullable(proposer.getIfAvailable()).map(p -> p.dataStatus(owner, day));
    }

    private static SzakertokDataStatus toDto(SzakertokProposer.DataStatus s) {
        return SzakertokDataStatus.builder().needed(s.needed()).waiting(s.waiting())
                .metrics(s.metrics().stream().map(m -> SzakertokDataMetric.builder()
                        .key(SzakertokDataMetric.KeyEnum.fromValue(m.key()))
                        .label(metricName(m.key())).covered(m.covered()).build()).toList())
                .build();
    }

    /** „alvás”, „alvásminőség”, „energia” — the short name of a measured value. */
    private static String metricName(String metric) {
        return switch (metric) {
            case DailyMetricReader.SLEEP_AVG -> "alvás";
            case DailyMetricReader.SLEEP_QUALITY -> "alvásminőség";
            default -> "energia";
        };
    }

    /**
     * The last card, never stored and not part of the one-card pick. Shown while no experiment runs, is offered or waits
     * for a decision, and no expert prediction is pending — so the owner always sees what comes next (owner feedback
     * 2026-12-11): WAITING while no measured value has enough data, and the same kind with {@code ready} once one has —
     * the daily job proposes at its next run („holnap reggel”, or „ma reggel” before the job time).
     */
    private Optional<SzakertokCard> statusCard(UUID owner, LocalDate day, Instant now) {
        Optional<CouncilExperimentService> c = experiments();
        if (c.isEmpty() || c.get().active(owner).isPresent() || c.get().offer(owner).isPresent()
                || c.get().undecidedResult(owner).isPresent()
                || predictions.existsByCreatedByAndExpertKeyIsNotNullAndStatus(owner, PredictionEntity.STATUS_PENDING)
                // „Most ne tanulj”: the daily job proposes nothing during a pause, so the card promises nothing either
                || learningPause.current(owner).paused()) {
            return Optional.empty();
        }
        return dataStatus(owner, day).map(s -> {
            SzakertokDataStatus dto = toDto(s);
            if (!s.waiting()) {
                boolean first = c.get().closed(owner, 1).isEmpty() && records.resolved(owner).isEmpty();
                boolean thisMorning = now.isBefore(day.atTime(jobTime()).atZone(ZONE).toInstant());
                return SzakertokCard.builder()
                        .kind(SzakertokCard.KindEnum.WAITING)
                        .ready(true)
                        .expertKey(BOOP)
                        .answered(false)
                        .title("Boop · " + (thisMorning ? "ma" : "holnap") + " reggel érkezik")
                        .value(first ? "Az első kísérlet és jóslat úton van" : "Új kísérlet és jóslat úton van")
                        .body(readyText(thisMorning))
                        .dataStatus(dto)
                        .build();
            }
            SzakertokDataMetric best = dto.getMetrics().stream()
                    .max(Comparator.comparingInt(SzakertokDataMetric::getCovered)).orElseThrow();
            return SzakertokCard.builder()
                    .kind(SzakertokCard.KindEnum.WAITING)
                    .ready(false)
                    .expertKey(BOOP)
                    .answered(false)
                    .title("Boop · a kísérlet és a jóslat adatra vár")
                    .value(s.best() + "/" + s.needed())
                    .body(waitingText(s.needed(), s.best(), best.getLabel()))
                    .dataStatus(dto)
                    .build();
        });
    }

    /** „Holnap reggel 6 óra körül egy szakértő javasol egy kéthetes kísérletet, és tesz egy jóslatot.” */
    static String readyText(boolean thisMorning) {
        return (thisMorning ? "Ma" : "Holnap") + " reggel 6 óra körül egy szakértő javasol egy kéthetes kísérletet, "
                + "és tesz egy jóslatot.";
    }

    /** „Két hétből legalább 4 napnyi alvás vagy reggeli kérdés kell. Most a legtöbb: 2 nap alvás.” */
    static String waitingText(int needed, int best, String metric) {
        return "Két hétből legalább " + needed + " napnyi alvás vagy reggeli kérdés kell. Most a legtöbb: "
                + best + " nap " + metric + ".";
    }

    /** Premium account and the council has produced at least one opinion. */
    private boolean available(UUID owner) {
        boolean premium = users.findById(owner).map(u -> u.isPremium()).orElse(false);
        return premium && !claims.findByCreatedByAndStatusOrderByConfidenceDesc(owner, "ACTIVE").isEmpty();
    }

    /** ACTIVE, not sensitive, by one of the shown experts — the opinions the owner may see, most confident first. */
    private List<CharacterClaimEntity> shownOpinions(UUID owner) {
        return claims.findByCreatedByAndStatusOrderByConfidenceDesc(owner, "ACTIVE").stream()
                .filter(c -> !Boolean.TRUE.equals(c.getSensitive()) && SzakertokCatalog.shown(c.getProposedBy()))
                .toList();
    }

    /** True when the stored pick was made before today's job time and the job time has passed since. */
    private boolean predatesJob(CharacterSzakertokDayEntity row, LocalDate day, Instant now) {
        Instant job = day.atTime(jobTime()).atZone(ZONE).toInstant();
        return row.getCreatedAt() != null && row.getCreatedAt().isBefore(job) && !now.isBefore(job);
    }

    /** The local time of the daily job (mezo.character.szakertok.cron, „0 40 5 * * *” → 05:40). */
    private java.time.LocalTime jobTime() {
        String[] f = properties.cron().trim().split("\\s+");
        return java.time.LocalTime.of(Integer.parseInt(f[2]), Integer.parseInt(f[1]));
    }

    private Optional<CharacterSzakertokDayEntity> pickAndStore(UUID owner, LocalDate day) {
        Optional<CharacterClaimEntity> confirm = claims.findAskable(owner,
                Instant.now().minus(REASK_GAP_DAYS, ChronoUnit.DAYS), SzakertokCatalog.SHOWN, 1).stream().findFirst();
        Optional<PredictionEntity> result = predictionResult(owner, day);
        Optional<Pick> pick = SzakertokCardPicker.pick(new Candidates(
                experiments().flatMap(c -> c.undecidedResult(owner)).map(ExperimentEntity::getId),
                result.map(PredictionEntity::getId),
                result.map(p -> !p.getResolvedAt().atZone(ZONE).toLocalDate().isBefore(day)).orElse(false),
                experiments().flatMap(c -> c.offer(owner)).map(ExperimentEntity::getId),
                newPrediction(owner, day), confirm));
        if (pick.isEmpty()) {
            return Optional.empty();
        }
        CharacterSzakertokDayEntity row = new CharacterSzakertokDayEntity();
        row.setCreatedBy(owner);
        row.setDay(day);
        row.setKind(pick.get().kind());
        row.setRefId(pick.get().refId());
        row.setExpertKey(pick.get().expertKey() != null ? pick.get().expertKey() : expertOf(owner, pick.get()));
        try {
            return Optional.of(days.saveAndFlush(row));
        } catch (DataIntegrityViolationException raced) {
            return days.findByCreatedByAndDay(owner, day);
        }
    }

    /** The expert behind a card that no opinion owns: the experiment's or the prediction's. */
    private String expertOf(UUID owner, Pick pick) {
        if (SzakertokCardPicker.PREDICTION_RESULT.equals(pick.kind()) || SzakertokCardPicker.PREDICTION_NEW.equals(pick.kind())) {
            return predictions.findById(pick.refId()).filter(p -> owner.equals(p.getCreatedBy()))
                    .map(PredictionEntity::getExpertKey).orElse(null);
        }
        return experiments().flatMap(c -> c.owned(owner, pick.refId())).map(ExperimentEntity::getExpertKey).orElse(null);
    }

    /** A prediction resolved in the last 7 days that no card told yet — the newest first. */
    private Optional<PredictionEntity> predictionResult(UUID owner, LocalDate day) {
        Instant since = day.minusDays(RESULT_WINDOW_DAYS).atStartOfDay(ZONE).toInstant();
        return records.resolved(owner).stream()
                .filter(p -> p.getResolvedAt() != null && !p.getResolvedAt().isBefore(since))
                .filter(p -> !days.existsByCreatedByAndKindAndRefId(owner, SzakertokCardPicker.PREDICTION_RESULT, p.getId()))
                .max(Comparator.comparing(PredictionEntity::getResolvedAt));
    }

    /** A pending expert prediction made today or yesterday that no card told yet — the newest first. */
    private Optional<UUID> newPrediction(UUID owner, LocalDate day) {
        Instant since = day.minusDays(1).atStartOfDay(ZONE).toInstant();
        return predictions.findByCreatedByAndExpertKeyIsNotNullAndGeneratedAtGreaterThanEqualOrderByGeneratedAtDesc(owner, since)
                .stream()
                .filter(p -> PredictionEntity.STATUS_PENDING.equals(p.getStatus()))
                .filter(p -> !days.existsByCreatedByAndKindAndRefId(owner, SzakertokCardPicker.PREDICTION_NEW, p.getId()))
                .findFirst().map(PredictionEntity::getId);
    }

    private Optional<SzakertokCard> toCard(UUID owner, CharacterSzakertokDayEntity row, LocalDate day) {
        if (row.getRefId() == null) {
            return Optional.empty();
        }
        return switch (row.getKind()) {
            case SzakertokCardPicker.CONFIRM -> confirmCard(owner, row, day);
            case SzakertokCardPicker.EXPERIMENT_RESULT -> experiments().flatMap(c -> c.owned(owner, row.getRefId())
                    .map(e -> resultCard(e)));
            case SzakertokCardPicker.EXPERIMENT_OFFER -> experiments().flatMap(c -> c.owned(owner, row.getRefId())
                    .map(e -> offerCard(e)));
            case SzakertokCardPicker.PREDICTION_RESULT -> predictions.findById(row.getRefId())
                    .filter(p -> owner.equals(p.getCreatedBy())).map(p -> predictionResultCard(owner, p));
            case SzakertokCardPicker.PREDICTION_NEW -> predictions.findById(row.getRefId())
                    .filter(p -> owner.equals(p.getCreatedBy())).map(p -> newPredictionCard(p, day));
            default -> Optional.empty();
        };
    }

    private Optional<SzakertokCard> confirmCard(UUID owner, CharacterSzakertokDayEntity row, LocalDate day) {
        return claims.findByIdAndCreatedBy(row.getRefId(), owner).map(claim -> SzakertokCard.builder()
                .kind(SzakertokCard.KindEnum.CONFIRM)
                .expertKey(claim.getProposedBy())
                .claimId(claim.getId())
                .title("Boop · " + SzakertokCatalog.yours(claim.getProposedBy()) + " szerint")
                .body(claim.getText())
                .answered(claim.getAnsweredAt() != null
                        && claim.getAnsweredAt().atZone(ZONE).toLocalDate().equals(day))
                .build());
    }

    /** The running experiment's tick: yesterday evening's Igen / Nem, plus the missing-measurement row when needed. */
    private Optional<SzakertokCard> tickCard(UUID owner, CouncilExperimentService c, LocalDate day) {
        return c.active(owner).filter(e -> c.tickMorning(e, day)).map(e -> {
            var dto = c.toDto(e, day);
            return SzakertokCard.builder()
                    .kind(SzakertokCard.KindEnum.TICK)
                    .expertKey(e.getExpertKey())
                    .experimentId(e.getId())
                    .title(e.getTitle())
                    .body(e.getAskText())
                    .metricLabel(dto.getMetricLabel())
                    .days(dto.getDays().stream().map(d -> SzakertokCard.DaysEnum.fromValue(d.getValue())).toList())
                    .dayIndex(dto.getDayIndex())
                    .totalDays(dto.getTotalDays())
                    .answered(c.answeredDay(e, day.minusDays(1)))
                    .ask(c.missingMeasurement(owner, e, day).orElse(null))
                    .build();
        });
    }

    /** The finished experiment waiting for Megtartom / Elengedem: „7,4 vs 6,6” and one sentence. */
    private SzakertokCard resultCard(ExperimentEntity e) {
        boolean insufficient = ExperimentResultRule.INSUFFICIENT.equals(e.getVerdict());
        return SzakertokCard.builder()
                .kind(SzakertokCard.KindEnum.EXPERIMENT_RESULT)
                .expertKey(e.getExpertKey())
                .experimentId(e.getId())
                .title(e.getTitle())
                .body(e.getOutcome())
                .metricLabel(DailyMetricReader.label(e.getMetricKey()))
                .value(insufficient ? null
                        : CouncilExperimentService.hu(e.getYesMean()) + " vs " + CouncilExperimentService.hu(e.getNoMean()))
                .verdict(e.getVerdict())
                .canExtend(insufficient && !e.isExtended() && e.getDecision() == null)
                .totalDays(e.getTotalDays())
                .answered(e.getDecision() != null || !ExperimentEntity.STATUS_COMPLETED.equals(e.getStatus()))
                .build();
    }

    /** An expert offers a 14-day experiment: Belevágok / Most nem. */
    private SzakertokCard offerCard(ExperimentEntity e) {
        return SzakertokCard.builder()
                .kind(SzakertokCard.KindEnum.EXPERIMENT_OFFER)
                .expertKey(e.getExpertKey())
                .experimentId(e.getId())
                .title(e.getTitle())
                .body(e.getHypothesis())
                .metricLabel(DailyMetricReader.label(e.getMetricKey()))
                .totalDays(e.getTotalDays())
                .answered(!ExperimentEntity.STATUS_PROPOSED.equals(e.getStatus()))
                .build();
    }

    /** „Bejött” / „Nem jött be”, the prediction's sentence, what was measured, and the expert's last five. */
    private SzakertokCard predictionResultCard(UUID owner, PredictionEntity p) {
        boolean hit = PredictionEntity.STATUS_VALIDATED.equals(p.getStatus());
        ExpertRecord record = records.recordOf(owner, p.getExpertKey());
        return SzakertokCard.builder()
                .kind(SzakertokCard.KindEnum.PREDICTION_RESULT)
                .expertKey(p.getExpertKey())
                .predictionId(p.getId())
                .title("Boop · " + SzakertokCatalog.yours(p.getExpertKey()) + " jóslata")
                .body(p.getBasis())
                .value(hit ? "Bejött" : "Nem jött be")
                .note(p.getActual())
                .recent(record.lastFive())
                .total(record.total())
                .hits(record.hits())
                .answered(false)
                .build();
    }

    /** A new prediction: „< 6 óra alvás”, the sentence and when it turns out. No buttons: it is a statement. */
    private SzakertokCard newPredictionCard(PredictionEntity p, LocalDate today) {
        String symbol = PredictionEntity.OP_LT.equals(p.getTargetOp()) ? "<" : ">";
        return SzakertokCard.builder()
                .kind(SzakertokCard.KindEnum.PREDICTION_NEW)
                .expertKey(p.getExpertKey())
                .predictionId(p.getId())
                .title("Boop · " + SzakertokCatalog.yours(p.getExpertKey()) + " jósol")
                .body(p.getBasis())
                .value(symbol + " " + plain(p.getTargetValue()))
                .metricLabel(unitLabel(p.getMetricKey()))
                .note(deadline(p.getValidTo(), today))
                .answered(false)
                .build();
    }

    /**
     * When the prediction really resolves: the judge runs in the morning after the window closed, so a window ending
     * tomorrow is told „Holnapután reggel kiderül.” (never „Holnap este”); later ones by date, „december 15-én reggel”.
     */
    static String deadline(LocalDate validTo, LocalDate today) {
        LocalDate resolves = validTo.plusDays(1);
        if (resolves.equals(today.plusDays(1))) {
            return "Holnap reggel kiderül.";
        }
        if (resolves.equals(today.plusDays(2))) {
            return "Holnapután reggel kiderül.";
        }
        return MONTHS[resolves.getMonthValue() - 1] + " " + resolves.getDayOfMonth() + "-"
                + onSuffix(resolves.getDayOfMonth()) + " reggel kiderül.";
    }

    /** „-án” / „-én” / „-jén” after a day of the month (1-jén, 2-án, 3-án, 4-én … 20-án, 21-én, 30-án). */
    static String onSuffix(int day) {
        if (day == 1) {
            return "jén";
        }
        if (day == 2) {
            return "án";
        }
        int last = day % 10;
        boolean back = last == 3 || last == 6 || last == 8 || (last == 0 && day >= 20);
        return back ? "án" : "én";
    }

    private static final String[] MONTHS = {"január", "február", "március", "április", "május", "június", "július",
            "augusztus", "szeptember", "október", "november", "december"};

    /** „6”, „6,5” — the threshold without trailing zeros, decimal comma. */
    static String plain(BigDecimal v) {
        return v.stripTrailingZeros().toPlainString().replace('.', ',');
    }

    /** What the big number counts, as the card reads it after „< 6”. */
    private static String unitLabel(String metric) {
        return switch (metric) {
            case DailyMetricReader.SLEEP_AVG -> "óra alvás";
            case DailyMetricReader.SLEEP_QUALITY -> "alvásminőség";
            case DailyMetricReader.ENERGY -> "energia";
            default -> metric;
        };
    }

    private static SzakertokRecord toRecordDto(ExpertRecord r) {
        return SzakertokRecord.builder().expertKey(r.expertKey()).total(r.total()).hits(r.hits()).percent(r.percent())
                .recent(r.recent()).build();
    }

    private Optional<CouncilExperimentService> experiments() {
        return Optional.ofNullable(experimentService.getIfAvailable());
    }

    /** The quiet fallback: the expert with the most resolved predictions („Edző mérlege: 4/5 bejött”), else S1's line. */
    private SzakertokCard recordCard(UUID owner, int opinionCount) {
        Optional<ExpertRecord> best = records.records(owner).stream()
                .max(Comparator.comparingInt(ExpertRecord::total).thenComparingInt(ExpertRecord::hits));
        if (best.isPresent()) {
            ExpertRecord r = best.get();
            List<Boolean> last = r.lastFive();
            long hits = last.stream().filter(b -> b).count();
            String name = BOOP.equals(r.expertKey()) ? "Boop" : CharacterExpertCatalog.EXPERTS.stream()
                    .filter(e -> e.key().equals(r.expertKey()))
                    .map(CharacterExpertCatalog.Expert::displayName).findFirst().orElse(r.expertKey());
            return SzakertokCard.builder()
                    .kind(SzakertokCard.KindEnum.RECORD)
                    .expertKey(r.expertKey())
                    .answered(false)
                    .title(name + " mérlege: " + hits + "/" + last.size() + " bejött")
                    .recent(last)
                    .total(r.total())
                    .hits(r.hits())
                    .build();
        }
        return quietCard(opinionCount);
    }

    private SzakertokCard quietCard(int opinionCount) {
        return SzakertokCard.builder()
                .kind(SzakertokCard.KindEnum.RECORD)
                .expertKey(BOOP)
                .answered(false)
                .title("Hét szakértő figyel rád")
                .body(opinionCount + " véleményük van rólad")
                .build();
    }
}
