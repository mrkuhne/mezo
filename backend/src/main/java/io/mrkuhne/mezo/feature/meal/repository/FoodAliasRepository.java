package io.mrkuhne.mezo.feature.meal.repository;

import io.mrkuhne.mezo.feature.meal.entity.FoodAliasEntity;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface FoodAliasRepository extends JpaRepository<FoodAliasEntity, UUID> {

    List<FoodAliasEntity> findByCreatedByAndSaidKeyOrderByUsesDescLastUsedAtDesc(UUID createdBy, String saidKey);

    Optional<FoodAliasEntity> findByCreatedByAndSaidKeyAndPantryItemId(UUID createdBy, String saidKey, UUID pantryItemId);

    Optional<FoodAliasEntity> findByCreatedByAndSaidKeyAndRecipeId(UUID createdBy, String saidKey, UUID recipeId);
}
