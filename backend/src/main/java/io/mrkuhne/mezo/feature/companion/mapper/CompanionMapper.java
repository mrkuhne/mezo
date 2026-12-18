package io.mrkuhne.mezo.feature.companion.mapper;

import io.mrkuhne.mezo.api.dto.ConversationResponse;
import io.mrkuhne.mezo.api.dto.FactCandidateResponse;
import io.mrkuhne.mezo.api.dto.KnowledgeFactProvenance;
import io.mrkuhne.mezo.api.dto.KnowledgeFactResponse;
import io.mrkuhne.mezo.api.dto.MemoryItemResponse;
import io.mrkuhne.mezo.api.dto.MessageRef;
import io.mrkuhne.mezo.api.dto.MessageResponse;
import io.mrkuhne.mezo.api.dto.MessageTool;
import io.mrkuhne.mezo.api.dto.PatternCritique;
import io.mrkuhne.mezo.api.dto.PatternEventResponse;
import io.mrkuhne.mezo.api.dto.PatternResponse;
import io.mrkuhne.mezo.api.dto.PatternTestPlan;
import io.mrkuhne.mezo.api.dto.RecalledMemory;
import io.mrkuhne.mezo.api.dto.TurnPersonFactResponse;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.ChatMemoryItem;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryProvenanceEnvelope;
import io.mrkuhne.mezo.feature.companion.entity.PatternCritiqueEnvelope;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEventEntity;
import io.mrkuhne.mezo.feature.companion.entity.RecalledMemoriesEnvelope;
import io.mrkuhne.mezo.feature.companion.entity.RefsEnvelope;
import io.mrkuhne.mezo.feature.companion.entity.ToolCallsEnvelope;
import io.mrkuhne.mezo.feature.companion.entity.ToolOutcomesEnvelope;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import org.mapstruct.Mapper;

import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;

@Mapper(componentModel = "spring")
public interface CompanionMapper {

    default ConversationResponse toConversationResponse(AiConversationEntity entity) {
        return ConversationResponse.builder()
                .id(entity.getId())
                .title(entity.getTitle())
                .startedAt(toOffset(entity.getCreatedAt()))
                .lastMessageAt(toOffset(entity.getLastMessageAt()))
                .seedPatternId(entity.getSeedPatternId())
                // mezo-r36n9.18: where it was started and whether it is a Boop daily conversation
                .channel(ConversationResponse.ChannelEnum.fromValue(entity.getChannel()))
                .daily(entity.isDaily())
                .build();
    }

    /** mezo-r36n9.458 (D7): never on the user's rows; a stamped answer wins; older answers: mode != fast. */
    static boolean smartModel(AiMessageEntity entity) {
        if (!"assistant".equals(entity.getRole())) {
            return false;
        }
        if (entity.getServedSmart() != null) {
            return entity.getServedSmart();
        }
        return entity.getAnswerMode() != null && !"fast".equals(entity.getAnswerMode());
    }

    default MessageResponse toMessageResponse(AiMessageEntity entity) {
        return toMessageResponse(entity, null);
    }

    /** S8: {@code turnUserMessageId} is set only on the answer a send returns (the chip anchor). */
    default MessageResponse toMessageResponse(AiMessageEntity entity, UUID turnUserMessageId) {
        return MessageResponse.builder()
                .id(entity.getId())
                .role(entity.getRole())
                .content(entity.getContent())
                .createdAt(toOffset(entity.getCreatedAt()))
                .tools(toTools(entity.getToolCalls(), entity.getToolOutcomes()))
                .refs(toRefs(entity.getRefs()))
                .recalled(toRecalled(entity.getRecalledMemories()))
                // mezo-r36n9.371: the post-hoc check of what the answer built on
                .attribution(toAttribution(entity, Instant.now()))
                // mezo-r36n9.18: the answer mode and the suggested next questions
                .mode(entity.getAnswerMode() == null ? null
                        : MessageResponse.ModeEnum.fromValue(entity.getAnswerMode()))
                .followUps(entity.getFollowUps() == null ? new java.util.ArrayList<>()
                        : new java.util.ArrayList<>(entity.getFollowUps()))
                // mezo-r36n9.313: the photos sent with a question
                .photoIds(new java.util.ArrayList<>(entity.getPhotoIds()))
                .degraded(entity.isDegraded())
                // mezo-r36n9.458 (D7): the smart-model mark; older rows fall back to their mode
                .smartModel(smartModel(entity))
                .deeperPriceTenths(entity.getDeeperPriceTenths())
                .turnUserMessageId(turnUserMessageId)
                .build();
    }

    /** mezo-d6ivw.13: {@code aboutMeFactId} = the live „Rólam is" copy, null when unclaimed. */
    default TurnPersonFactResponse toTurnPersonFactResponse(PersonFactEntity fact, String personName, UUID aboutMeFactId) {
        return TurnPersonFactResponse.builder()
                .aboutMeFactId(aboutMeFactId)
                .id(fact.getId())
                .personId(fact.getPersonId())
                .personName(personName)
                .kind(TurnPersonFactResponse.KindEnum.fromValue(fact.getKind()))
                .text(fact.getFactText())
                .createdAt(toOffset(fact.getCreatedAt()))
                .build();
    }

    default PatternResponse toPatternResponse(PatternEntity entity) {
        return toPatternResponse(entity, null, null);
    }

    default PatternResponse toPatternResponse(PatternEntity entity, Integer citedWeeks) {
        return toPatternResponse(entity, citedWeeks, null);
    }

    /** mezo-d20.7.7: {@code citedWeeks} rides BESIDE the statistic, never inside it — a weekly
     *  citation cannot move {@code confidence} or {@code status} (see
     *  {@code HighlightCitationSource}); {@code null} = not measurable, never a stand-in zero.
     *
     *  <p>S2 (mezo-eq85.2): {@code testPlan} arrives PRE-MAPPED from {@code PatternTestPlanMapper}
     *  — its series labels need a Spring bean, and these are hand-written {@code default} methods
     *  a MapStruct {@code uses=} component cannot reach. */
    default PatternResponse toPatternResponse(PatternEntity entity, Integer citedWeeks,
                                              PatternTestPlan testPlan) {
        return PatternResponse.builder()
                .citedWeeks(citedWeeks)
                .id(entity.getId())
                .kind(entity.getKind())
                .pairKey(entity.getPairKey())
                .category(entity.getCategory())
                .categoryLabel(entity.getCategoryLabel())
                .title(entity.getTitle())
                .mechanism(entity.getMechanism())
                .evidence(entity.getEvidence() == null ? List.of() : entity.getEvidence().items())
                .confidence(entity.getConfidence() == null ? null : entity.getConfidence().doubleValue())
                .critique(toCritique(entity.getCritique()))
                .status(entity.getStatus())
                .lastDetectedAt(toOffset(entity.getLastDetectedAt()))
                .thinking(entity.getCritique() == null ? null : entity.getCritique().reasoning())
                .hypothesisKey(entity.getHypothesisKey())
                .testPlan(testPlan)
                .belief(entity.getBelief() == null ? null : entity.getBelief().doubleValue())
                .evidenceHits(entity.getEvidenceHits())
                .evidenceMisses(entity.getEvidenceMisses())
                .origin(entity.getOrigin())
                .build();
    }

    /** S1/mezo-tk88.3: one entry of a pattern's append-only history. */
    default PatternEventResponse toPatternEventResponse(PatternEventEntity entity) {
        return PatternEventResponse.builder()
                .kind(entity.getKind())
                .occurredAt(toOffset(entity.getOccurredAt()))
                .r(entity.getPayload().r())
                .n(entity.getPayload().n())
                .p(entity.getPayload().p())
                .reinforcementCount(entity.getPayload().reinforcementCount())
                .factId(entity.getPayload().factId())
                .hit(entity.getPayload().hit())
                .verdict(entity.getPayload().verdict())
                .channel(entity.getPayload().channel())
                .choice(entity.getPayload().choice())
                .text(entity.getPayload().text())
                .build();
    }

    default PatternCritique toCritique(PatternCritiqueEnvelope envelope) {
        if (envelope == null) {
            return null;
        }
        return PatternCritique.builder()
                .statistical(envelope.statistical())
                .confounders(envelope.confounders())
                .l3align(envelope.l3align())
                .actionability(envelope.actionability())
                .build();
    }

    default KnowledgeFactResponse toKnowledgeFactResponse(KnowledgeFactEntity entity) {
        return toKnowledgeFactResponse(entity, null, null);
    }

    /** V3.3: the list surface joins the promoting pattern's title (evidence link). */
    default KnowledgeFactResponse toKnowledgeFactResponse(KnowledgeFactEntity entity, String patternTitle) {
        return toKnowledgeFactResponse(entity, patternTitle, null);
    }

    /** mezo-d20.7.7: {@code citedWeeks} is the weekly review's highlight feedback — a SEPARATE,
     *  weaker signal than {@code reinforcementCount}, which keeps meaning "the USER re-stated
     *  this" (see {@code HighlightCitationSource}); {@code null} = not measurable. */
    default KnowledgeFactResponse toKnowledgeFactResponse(
            KnowledgeFactEntity entity, String patternTitle, Integer citedWeeks) {
        return toKnowledgeFactResponse(entity, patternTitle, citedWeeks, null);
    }

    /** S6 (mezo-d6ivw.6): + mute state and provenance. The pattern id comes from the S2
     *  promotion envelope; the chat message id from the accepted candidate (list-time join). */
    default KnowledgeFactResponse toKnowledgeFactResponse(
            KnowledgeFactEntity entity, String patternTitle, Integer citedWeeks, UUID sourceMessageId) {
        MemoryProvenanceEnvelope envelope = entity.getProvenance();
        return KnowledgeFactResponse.builder()
                .citedWeeks(citedWeeks)
                .id(entity.getId())
                .factText(entity.getFactText())
                .category(entity.getCategory())
                .source(entity.getSource())
                .owner(KnowledgeFactResponse.OwnerEnum.fromValue(entity.getOwner()))
                .reinforcementCount(entity.getReinforcementCount())
                .includeInPrompt(entity.isIncludeInPrompt())
                .lastReinforcedAt(toOffset(entity.getLastReinforcedAt()))
                .createdAt(toOffset(entity.getCreatedAt()))
                .patternTitle(patternTitle)
                .mutedReason(entity.getMutedReason() == null ? null
                        : KnowledgeFactResponse.MutedReasonEnum.fromValue(entity.getMutedReason()))
                .mutedAt(toOffset(entity.getMutedAt()))
                .supersededBy(entity.getSupersededBy())
                .ownerConfirmedAt(toOffset(entity.getOwnerConfirmedAt()))
                .autoLearned(entity.getAutoLearnedKind() == null ? null
                        : KnowledgeFactResponse.AutoLearnedEnum.fromValue(entity.getAutoLearnedKind()))
                .provenance(KnowledgeFactProvenance.builder()
                        .sourceKind(KnowledgeFactProvenance.SourceKindEnum.fromValue(entity.getSource()))
                        .patternId(envelope == null ? null : envelope.patternId())
                        .sourceMessageId(sourceMessageId)
                        .build())
                .build();
    }

    default FactCandidateResponse toFactCandidateResponse(LearnedFactEntity entity) {
        return FactCandidateResponse.builder()
                .id(entity.getId())
                .candidateText(entity.getCandidateText())
                .category(entity.getCategory())
                .source(entity.getSource())
                .owner(FactCandidateResponse.OwnerEnum.fromValue(entity.getOwner()))
                .evidence(entity.getEvidence())
                .weekStart(entity.getWeekStart())
                .userDecision(entity.getUserDecision())
                .refinedText(entity.getRefinedText())
                .promotedFactId(entity.getPromotedFactId())
                .derivedFromMessageId(entity.getDerivedFromMessageId())
                .createdAt(toOffset(entity.getCreatedAt()))
                .build();
    }

    /** S9 (mezo-d6ivw.10): the merge card's member texts, in member-id order — source='merge' only. */
    default FactCandidateResponse toFactCandidateResponse(LearnedFactEntity entity, List<String> mergeSources) {
        FactCandidateResponse r = toFactCandidateResponse(entity);
        r.setMergeSources(mergeSources);
        return r;
    }

    /** Null ask envelope maps to []; the wire name carries the args —
     *  "get_recovery(scope=sleep,days=3)" (FE chip style).
     *
     *  <p>S9.7 (mezo-rj214.7): {@code outcomes} is zipped onto {@code calls} BY INDEX — the two
     *  envelopes are built from one list per turn so they cannot disagree in order, but the
     *  90-day retention scrub NULLs {@code outcomes} while keeping {@code calls} forever, and a
     *  length mismatch must never throw (the missing side is simply absent on that entry). */
    default List<MessageTool> toTools(ToolCallsEnvelope envelope, ToolOutcomesEnvelope outcomes) {
        if (envelope == null || envelope.calls() == null) {
            return List.of();
        }
        List<ToolOutcomesEnvelope.Outcome> results =
                outcomes == null || outcomes.outcomes() == null ? List.of() : outcomes.outcomes();
        List<ToolCallsEnvelope.ToolCall> calls = envelope.calls();
        return java.util.stream.IntStream.range(0, calls.size())
                .mapToObj(i -> {
                    ToolCallsEnvelope.ToolCall call = calls.get(i);
                    ToolOutcomesEnvelope.Outcome outcome = i < results.size() ? results.get(i) : null;
                    return MessageTool.builder()
                            .type(call.type())
                            .name(call.args() == null || call.args().isBlank()
                                    ? call.name() : call.name() + "(" + call.args() + ")")
                            .why(call.why())
                            .outcome(outcome == null ? null : outcome.text())
                            .failed(outcome != null && outcome.failed())
                            .build();
                })
                .toList();
    }

    default List<MessageRef> toRefs(RefsEnvelope envelope) {
        if (envelope == null || envelope.refs() == null) {
            return List.of();
        }
        return envelope.refs().stream()
                .map(ref -> MessageRef.builder().kind(ref.kind()).id(ref.id()).label(ref.label()).build())
                .toList();
    }

    /** W3.1b: null envelope maps to [] — a user row and a pre-W3.1b answer disclose nothing. */
    default List<RecalledMemory> toRecalled(RecalledMemoriesEnvelope envelope) {
        if (envelope == null || envelope.items() == null) {
            return List.of();
        }
        return envelope.items().stream()
                .map(item -> RecalledMemory.builder()
                        .occurredOn(item.occurredOn()).kind(item.kind()).label(item.label())
                        .gist(item.gist()).similarity(item.similarity())
                        .retrievalRunId(item.retrievalRunId())
                        .retrievalResultId(item.retrievalResultId())
                        .memoryItemId(item.memoryItemId())
                        .indicator(item.indicator())
                        .refId(item.refId())
                        .used(item.used())
                        .build())
                .toList();
    }

    /** mezo-r36n9.371: a check still pending after {@code 2 minutes} died with its pod — it reads as failed. */
    java.time.Duration STALE_ATTRIBUTION = java.time.Duration.ofMinutes(2);

    /** mezo-r36n9.371: the attribution status of an answer row; null when the row was never checked. */
    default MessageResponse.AttributionEnum toAttribution(AiMessageEntity entity, Instant now) {
        String status = entity.getRecalledMemories() == null ? null : entity.getRecalledMemories().attribution();
        if (status == null) {
            return null;
        }
        if (RecalledMemoriesEnvelope.ATTRIBUTION_PENDING.equals(status) && entity.getCreatedAt() != null
                && entity.getCreatedAt().plus(STALE_ATTRIBUTION).isBefore(now)) {
            status = RecalledMemoriesEnvelope.ATTRIBUTION_FAILED;
        }
        return MessageResponse.AttributionEnum.fromValue(status);
    }

    /** S8 (mezo-d6ivw.12): one chat memory item (turn-memory forgotten list, forget-all preview). */
    default MemoryItemResponse toMemoryItemResponse(ChatMemoryItem item) {
        return MemoryItemResponse.builder()
                .kind(MemoryItemResponse.KindEnum.fromValue(item.kind()))
                .refId(item.refId())
                .personId(item.personId())
                .who(item.who())
                .text(item.text())
                .createdAt(toOffset(item.createdAt()))
                .pending(item.pending())
                .build();
    }

    default OffsetDateTime toOffset(Instant instant) {
        return instant == null ? null : instant.atOffset(ZoneOffset.UTC);
    }
}
