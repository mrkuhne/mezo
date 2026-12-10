package io.mrkuhne.mezo.feature.character.entity;

import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.validation.constraints.NotNull;
import java.time.LocalDate;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;

/**
 * The one card of the day on the Ma „Szakértők” row (mezo-r36n9.362): which of the kinds 2–6 Boop picked for the owner
 * on {@code day}. Stored so the pick stays stable across refetches — the next-oldest opinion must not replace the one
 * the owner just answered. The answered state is derived at read time from the referenced row.
 */
@Getter
@Setter
@Entity
@Table(name = "character_szakertok_day")
@SQLDelete(sql = "update character_szakertok_day set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class CharacterSzakertokDayEntity extends OwnedEntity {

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @NotNull
    @Column(nullable = false)
    private LocalDate day;

    /** EXPERIMENT_RESULT | PREDICTION_RESULT | EXPERIMENT_OFFER | PREDICTION_NEW | CONFIRM. */
    @NotNull
    @Column(nullable = false, length = 20)
    private String kind;

    @Column(name = "ref_id", columnDefinition = "uuid")
    private UUID refId;

    @Column(name = "expert_key", length = 40)
    private String expertKey;
}
