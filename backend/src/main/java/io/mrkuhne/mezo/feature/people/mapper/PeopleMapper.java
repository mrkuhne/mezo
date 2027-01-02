package io.mrkuhne.mezo.feature.people.mapper;

import io.mrkuhne.mezo.api.dto.MentionResponse;
import io.mrkuhne.mezo.api.dto.PersonFactResponse;
import io.mrkuhne.mezo.api.dto.PersonResponse;
import io.mrkuhne.mezo.feature.people.entity.MentionEntity;
import io.mrkuhne.mezo.feature.people.entity.PersonEntity;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import org.mapstruct.Mapper;
import org.mapstruct.Mapping;

@Mapper(componentModel = "spring")
public interface PeopleMapper {

    /**
     * Mention-derived stats are computed in the service from live mention rows —
     * never persisted, never seeded (the honest-numbers rule).
     */
    @Mapping(target = "mentionCount", source = "mentionCount")
    @Mapping(target = "mentionsThisWeek", source = "mentionsThisWeek")
    @Mapping(target = "lastMentionedAt", source = "lastMentionedAt")
    @Mapping(target = "graphEdges", ignore = true)   // a service tölti a gráf-portból
    @Mapping(target = "letGoFacts", ignore = true)   // mezo-r36n9.485.52, a service tölti
    @Mapping(target = "facts", ignore = true)        // a service tölti a PersonFactService-ből
    // A kontraktus szerint affectTrend sosem olvassa a person.affect_trend oszlopot — a service
    // számítja élő mention-sorokból (getBootstrap) vagy üres listát állít explicit (a többi út).
    @Mapping(target = "affectTrend", ignore = true)
    @Mapping(target = "affectTrendStart", ignore = true)
    @Mapping(target = "direction", ignore = true)
    @Mapping(target = "directionReason", ignore = true)
    PersonResponse toPersonResponse(PersonEntity entity, int mentionCount, int mentionsThisWeek,
        Instant lastMentionedAt);

    /** S3: {@code seen} a {@code seen_at} bélyegből számítódik — a wire nem hordoz timestampet. */
    @Mapping(target = "seen", expression = "java(entity.getSeenAt() != null)")
    @Mapping(target = "replacedByText", ignore = true) // the service reads the fact that stands in its place
    PersonFactResponse toFactResponse(PersonFactEntity entity);

    /** {@code personName} is joined in the service (mention rows only carry the FK). */
    @Mapping(target = "personName", source = "personName")
    MentionResponse toMentionResponse(MentionEntity entity, String personName);

    /** Entity stores Instant; the generated contract type uses OffsetDateTime (UTC on the wire either way). */
    default OffsetDateTime map(Instant instant) {
        return instant == null ? null : instant.atOffset(ZoneOffset.UTC);
    }

    // Entity columns are plain Strings gated by DB CHECKs; the generated enums carry lowercase
    // wire values under uppercase constant names, so MapStruct's default valueOf() lookup fails —
    // map via fromValue().
    default PersonResponse.RelationshipEnum mapRelationship(String value) {
        return value == null ? null : PersonResponse.RelationshipEnum.fromValue(value);
    }

    default PersonResponse.AffectBaselineEnum mapAffectBaseline(String value) {
        return value == null ? null : PersonResponse.AffectBaselineEnum.fromValue(value);
    }

    default PersonResponse.StatusEnum mapStatus(String value) {
        return value == null ? null : PersonResponse.StatusEnum.fromValue(value);
    }

    default PersonResponse.SourceKindEnum mapSourceKind(String value) {
        return value == null ? null : PersonResponse.SourceKindEnum.fromValue(value);
    }

    default MentionResponse.SourceEnum mapSource(String value) {
        return value == null ? null : MentionResponse.SourceEnum.fromValue(value);
    }

    default MentionResponse.ToneEnum mapTone(String value) {
        return value == null ? null : MentionResponse.ToneEnum.fromValue(value);
    }

    default MentionResponse.ContextLabelEnum mapContextLabel(String value) {
        return value == null ? null : MentionResponse.ContextLabelEnum.fromValue(value);
    }

    default PersonFactResponse.KindEnum mapFactKind(String value) {
        return value == null ? null : PersonFactResponse.KindEnum.fromValue(value);
    }

    default PersonFactResponse.ConfidenceEnum mapFactConfidence(String value) {
        return value == null ? null : PersonFactResponse.ConfidenceEnum.fromValue(value);
    }

    default PersonFactResponse.SourceRefKindEnum mapFactSourceRefKind(String value) {
        return value == null ? null : PersonFactResponse.SourceRefKindEnum.fromValue(value);
    }
}
