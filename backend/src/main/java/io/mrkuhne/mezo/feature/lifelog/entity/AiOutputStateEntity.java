package io.mrkuhne.mezo.feature.lifelog.entity;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import lombok.AccessLevel;
import lombok.Getter;
import lombok.NoArgsConstructor;

/**
 * What a stored AI text was written from (mezo-r36n9.585). Read as {@link AiOutputState}; written only by the queries
 * of its repository, because the change signal and the rewrite may meet on the same row.
 */
@Getter
@Entity
@Table(name = "ai_output_state")
@NoArgsConstructor(access = AccessLevel.PROTECTED)
public class AiOutputStateEntity {

    @Id
    private UUID id;
    private UUID createdBy;
    @Enumerated(EnumType.STRING)
    private AiFeature aiFeature;
    private LocalDate periodStart;
    private String fingerprint;
    private String form;
    private Instant writtenAt;
    private Instant changedAt;
    private LocalDate triedOn;
    private int tries;
    private int failures;
}
