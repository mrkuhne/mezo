package io.mrkuhne.mezo.feature.biometrics.sleep.entity;

import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;

/** A sleep that began and ended on the same day; the nights are {@link SleepLogEntity} (mezo-r36n9.618). */
@Getter
@Setter
@Entity
@Table(name = "daytime_sleep")
@SQLDelete(sql = "update daytime_sleep set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class DaytimeSleepEntity extends OwnedEntity {

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @NotNull
    @Column(nullable = false)
    private LocalDate date;

    @NotNull
    @Column(name = "start_time", nullable = false)
    private LocalTime startTime;

    @NotNull
    @Column(name = "end_time", nullable = false)
    private LocalTime endTime;

    @Min(1)
    @Column(name = "asleep_min", nullable = false)
    private int asleepMin;

    @Column(name = "source_app", length = 80)
    private String sourceApp;

    /** He wrote it in himself: the phone does not know of it. */
    @Column(nullable = false)
    private boolean typed;
}
