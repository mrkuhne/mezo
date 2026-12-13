package io.mrkuhne.mezo.feature.atlas.experiment.entity;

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
import org.hibernate.annotations.UpdateTimestamp;

/** The owner's answer for one day of an Atlas experiment: did he follow the protocol (the last answer wins). */
@Getter
@Setter
@Entity
@Table(name = "atlas_experiment_day")
@SQLDelete(sql = "update atlas_experiment_day set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class AtlasExperimentDayEntity extends OwnedEntity {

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
    private boolean followed;

    @Column(length = 300)
    private String note;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;
}
