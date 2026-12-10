package io.mrkuhne.mezo.feature.proactive.entity;

import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.validation.constraints.NotNull;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;

/**
 * One answered day of a council experiment (Szakértők, mezo-r36n9.362): did he follow it that evening ({@code did})?
 * A day nobody answered has no row and counts on neither side of the result. One row per (experiment, day); the
 * last answer wins.
 */
@Getter
@Setter
@Entity
@Table(name = "experiment_day")
@SQLDelete(sql = "update experiment_day set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class ExperimentDayEntity extends OwnedEntity {

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @NotNull
    @Column(name = "experiment_id", nullable = false, columnDefinition = "uuid")
    private UUID experimentId;

    @NotNull
    @Column(nullable = false)
    private LocalDate day;

    @Column(nullable = false)
    private boolean did;

    @NotNull
    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt = Instant.now();
}
