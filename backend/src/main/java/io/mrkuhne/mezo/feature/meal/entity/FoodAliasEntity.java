package io.mrkuhne.mezo.feature.meal.entity;

import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.SQLDelete;
import org.hibernate.annotations.SQLRestriction;

/** What the owner said ("alma") remembered as the pantry item or recipe he kept (mezo-r36n9.303); exactly one target is set. */
@Getter
@Setter
@Entity
@Table(name = "food_alias")
@SQLDelete(sql = "update food_alias set is_deleted = true where id = ?")
@SQLRestriction("is_deleted = false")
public class FoodAliasEntity extends OwnedEntity {

    @Id
    @GeneratedValue
    @Column(columnDefinition = "uuid")
    private UUID id;

    @Column(name = "said_key", nullable = false)
    private String saidKey;

    @Column(name = "pantry_item_id", columnDefinition = "uuid")
    private UUID pantryItemId;

    @Column(name = "recipe_id", columnDefinition = "uuid")
    private UUID recipeId;

    @Column(nullable = false)
    private int uses;

    @Column(name = "last_used_at", nullable = false)
    private Instant lastUsedAt;
}
