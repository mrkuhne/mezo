package io.mrkuhne.mezo.feature.lifelog.entity;

import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import lombok.AccessLevel;
import lombok.Getter;
import lombok.NoArgsConstructor;
import org.hibernate.annotations.Immutable;

/**
 * One thing that was logged, edited or deleted, and the day it belongs to (mezo-r36n9.585). Only the database triggers
 * write it; see {@code 202612301400_mezo-r36n9.585_fact_change.sql}.
 */
@Getter
@Entity
@Immutable
@Table(name = "fact_change")
@NoArgsConstructor(access = AccessLevel.PROTECTED)
public class FactChangeEntity {

    /** What a longer-lived state's name starts with in {@link #factType}. */
    public static final String STANDING_PREFIX = "standing.";

    @Id
    private Long id;
    private UUID createdBy;
    private String factType;
    private LocalDate dayFrom;
    private LocalDate dayTo;
    private Instant changedAt;
    private Instant processedAt;
}
