package io.mrkuhne.mezo.feature.proactive.mapper;

import io.mrkuhne.mezo.api.dto.ChallengeRef;
import io.mrkuhne.mezo.api.dto.ChallengeResponse;
import io.mrkuhne.mezo.api.dto.DiagnosisEvidenceItem;
import io.mrkuhne.mezo.api.dto.DiagnosisResponse;
import io.mrkuhne.mezo.api.dto.DiagnosisSuspect;
import io.mrkuhne.mezo.api.dto.ExperimentResponse;
import io.mrkuhne.mezo.api.dto.FeedAction;
import io.mrkuhne.mezo.api.dto.FeedApplied;
import io.mrkuhne.mezo.api.dto.DailyMessageResponse;
import io.mrkuhne.mezo.api.dto.FeedMessageResponse;
import io.mrkuhne.mezo.api.dto.FeedRef;
import io.mrkuhne.mezo.api.dto.MemoirAnchor;
import io.mrkuhne.mezo.api.dto.MemoirResponse;
import io.mrkuhne.mezo.api.dto.PredictionResponse;
import io.mrkuhne.mezo.api.dto.WeeklyLessonResponse;
import io.mrkuhne.mezo.api.dto.WeeklyReviewDayNote;
import io.mrkuhne.mezo.api.dto.WeeklyReviewHighlight;
import io.mrkuhne.mezo.api.dto.WeeklyReviewResponse;
import io.mrkuhne.mezo.api.dto.WeeklySuggestionResponse;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.feature.proactive.entity.ChallengeEntity;
import io.mrkuhne.mezo.feature.proactive.entity.ChallengeRefsEnvelope;
import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEntity;
import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEnvelope;
import io.mrkuhne.mezo.feature.proactive.entity.DiagnosisEntity;
import io.mrkuhne.mezo.feature.proactive.entity.DiagnosisEvidenceEnvelope;
import io.mrkuhne.mezo.feature.proactive.entity.DiagnosisSuspectsEnvelope;
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentEntity;
import io.mrkuhne.mezo.feature.proactive.entity.MemoirAnchorsEnvelope;
import io.mrkuhne.mezo.feature.proactive.entity.MemoirEntity;
import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import io.mrkuhne.mezo.feature.proactive.entity.WeeklyReviewDayNotesEnvelope;
import io.mrkuhne.mezo.feature.proactive.entity.WeeklyReviewEntity;
import io.mrkuhne.mezo.feature.proactive.entity.WeeklyReviewHighlightsEnvelope;
import io.mrkuhne.mezo.feature.proactive.entity.WeeklySuggestionEntity;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.regex.Pattern;
import org.mapstruct.Mapper;
import org.mapstruct.Mapping;
import org.mapstruct.Named;

@Mapper(componentModel = "spring")
public interface ProactiveMapper {

    Pattern OLD_NAME_WITH_ARTICLE = Pattern.compile("\\b([Aa]) Mezo\\b", Pattern.UNICODE_CHARACTER_CLASS);
    Pattern OLD_NAME = Pattern.compile("\\bMezo\\b", Pattern.UNICODE_CHARACTER_CLASS);

    WeeklySuggestionResponse toWeeklySuggestionResponse(WeeklySuggestionEntity entity);

    @Mapping(target = "anchors", source = "anchors.anchors")
    MemoirResponse toMemoirResponse(MemoirEntity entity);

    MemoirAnchor toMemoirAnchor(MemoirAnchorsEnvelope.Anchor anchor);

    PredictionResponse toPredictionResponse(PredictionEntity entity);

    /** {@code stale} is NOT mapped — it depends on OTHER aggregates' rows, computed by
     *  {@code WeeklyReviewService} and set on the returned DTO after this call. */
    @Mapping(target = "dayNotes", source = "dayNotes.notes")
    @Mapping(target = "highlights", source = "highlights.highlights")
    @Mapping(target = "stale", ignore = true)
    WeeklyReviewResponse toWeeklyReviewResponse(WeeklyReviewEntity entity);

    WeeklyReviewDayNote toWeeklyReviewDayNote(WeeklyReviewDayNotesEnvelope.DayNote note);

    WeeklyReviewHighlight toWeeklyReviewHighlight(WeeklyReviewHighlightsEnvelope.Highlight highlight);

    /** "A hét tanulságai" (mezo-d20.7.6): the weekly read of a companion {@code learned_fact} row.
     *  Field-compatible with {@code CompanionMapper.toFactCandidateResponse} by contract — one
     *  entity, two surfaces (the Tudástár inbox and the week's settled list). */
    WeeklyLessonResponse toWeeklyLessonResponse(LearnedFactEntity entity);

    ExperimentResponse toExperimentResponse(ExperimentEntity entity);

    /** {@code stale} is NOT mapped — it is a live probe result over OTHER aggregates' rows,
     *  computed by {@code DiagnosisService} and set on the returned DTO after this call (the
     *  {@code toWeeklyReviewResponse} precedent, mezo-hqfi). */
    @Mapping(target = "evidence", source = "evidence.items")
    @Mapping(target = "suspects", source = "suspects.suspects")
    @Mapping(target = "stale", ignore = true)
    DiagnosisResponse toDiagnosisResponse(DiagnosisEntity entity);

    DiagnosisEvidenceItem toDiagnosisEvidenceItem(DiagnosisEvidenceEnvelope.EvidenceItem item);

    @Mapping(target = "domain", source = "metricKey", qualifiedByName = "suspectDomain")
    DiagnosisSuspect toDiagnosisSuspect(DiagnosisSuspectsEnvelope.Suspect suspect);

    /** The suspect's metric domain, lowercase (mezo-u3712) — the stored key is the {@link MetricKey}
     *  enum name (DiagnosisGenerator validates it that way); anything unknown maps to null.
     *  {@code @Named} on purpose: an unqualified String→String default method would be picked up
     *  by MapStruct for EVERY String property of this mapper. */
    @Named("suspectDomain")
    default String suspectDomain(String metricKey) {
        for (MetricKey key : MetricKey.values()) {
            if (key.name().equals(metricKey)) {
                return key.domain().name().toLowerCase(java.util.Locale.ROOT);
            }
        }
        return null;
    }

    @Mapping(target = "exercise", source = "exerciseName")
    @Mapping(target = "refs", source = "refs.refs")
    @Mapping(target = "typeLabel", expression = "java(ChallengeDisplay.typeLabel(e.getType()))")
    @Mapping(target = "target", expression = "java(ChallengeDisplay.target(e))")
    ChallengeResponse toChallengeResponse(ChallengeEntity e);

    ChallengeRef toChallengeRef(ChallengeRefsEnvelope.Ref r);

    @Mapping(target = "date", source = "messageDate")
    @Mapping(target = "eyebrow", source = "content.eyebrow")
    @Mapping(target = "body", source = "content.body")
    @Mapping(target = "refs", source = "content.refs")
    @Mapping(target = "facts", source = "content.facts")
    @Mapping(target = "suggestions", source = "content.suggestions")
    @Mapping(target = "flagKey", source = "content.adviceKey")
    @Mapping(target = "actions", source = "content.actions")
    @Mapping(target = "applied", source = "content.applied")
    FeedMessageResponse toFeedResponse(CompanionMessageEntity entity);

    @Mapping(target = "part", source = "kind")
    @Mapping(target = "title", source = "content.eyebrow", qualifiedByName = "atlasName")
    @Mapping(target = "lead", source = "content.lead", qualifiedByName = "atlasName")
    @Mapping(target = "body", source = "content.body", qualifiedByName = "atlasName")
    DailyMessageResponse toDailyMessage(CompanionMessageEntity entity);

    default DailyMessageResponse.PartEnum mapPart(String kind) {
        return kind == null ? null : DailyMessageResponse.PartEnum.fromValue(kind);
    }

    /** Messages written before 2026-12 call Atlas by its old name; the app never shows that, the stored text stays. */
    @Named("atlasName")
    default String atlasName(String text) {
        return text == null ? null
            : OLD_NAME.matcher(OLD_NAME_WITH_ARTICLE.matcher(text).replaceAll("$1z Atlas")).replaceAll("Atlas");
    }

    FeedRef toFeedRef(CompanionMessageEnvelope.Ref ref);

    FeedAction toFeedAction(CompanionMessageEnvelope.Action action);

    FeedApplied toFeedApplied(CompanionMessageEnvelope.Applied applied);

    /** String→enum via the generated {@code fromValue}, the same {@code kind} precedent below —
     *  named distinctly from {@link #map(String)} because two default methods differing only in
     *  return type are not a valid Java overload. */
    default FeedAction.KeyEnum mapActionKey(String key) {
        return key == null ? null : FeedAction.KeyEnum.fromValue(key);
    }

    /** String→enum via the generated {@code fromValue} (the wire value, e.g. "morning"), not
     *  MapStruct's default {@code Enum.valueOf} (the constant NAME, "MORNING") — the entity's
     *  {@code kind} column stores the lowercase {@code CompanionMessageEntity.KIND_*} value. */
    default FeedMessageResponse.KindEnum map(String kind) {
        return kind == null ? null : FeedMessageResponse.KindEnum.fromValue(kind);
    }

    default OffsetDateTime map(Instant instant) {
        return instant == null ? null : instant.atOffset(ZoneOffset.UTC);
    }

    default Double map(BigDecimal value) {
        return value == null ? null : value.doubleValue();
    }
}
