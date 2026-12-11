package io.mrkuhne.mezo.feature.habit.entity;

import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.LocalDate;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.SQLRestriction;

/**
 * One period a chain was paused (mezo-r36n9.397): days from {@code pausedOn} up to, not including, {@code resumedOn}
 * are skipped in the streak, never a miss. {@code resumedOn} is null while the pause still runs.
 */
@Getter
@Setter
@Entity
@Table(name = "habit_chain_pause")
@SQLRestriction("is_deleted = false")
public class HabitChainPauseEntity extends OwnedEntity {

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @Column(name = "chain_id", nullable = false)
    private UUID chainId;

    @Column(name = "paused_on", nullable = false)
    private LocalDate pausedOn;

    @Column(name = "resumed_on")
    private LocalDate resumedOn;
}
