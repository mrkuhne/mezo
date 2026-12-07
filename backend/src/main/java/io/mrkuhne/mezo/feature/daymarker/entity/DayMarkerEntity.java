package io.mrkuhne.mezo.feature.daymarker.entity;

import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;
import org.hibernate.annotations.UpdateTimestamp;

/** One day's counter of one kind (alcohol drinks, caffeine cups) — partial-unique on user + date + kind. */
@Getter
@Setter
@Entity
@Table(name = "day_marker")
@SQLDelete(sql = "update day_marker set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class DayMarkerEntity extends OwnedEntity {

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @NotNull
    @Column(name = "marker_date", nullable = false)
    private LocalDate markerDate;

    @NotNull
    @Column(name = "kind", nullable = false, length = 16)
    private String kind;

    @NotNull
    @Min(0)
    @Max(30)
    @Column(name = "count", nullable = false)
    private Integer count;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;
}
