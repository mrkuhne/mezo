package io.mrkuhne.mezo.feature.meal.service;

import io.mrkuhne.mezo.feature.meal.entity.FoodAliasEntity;
import io.mrkuhne.mezo.feature.meal.repository.FoodAliasRepository;
import io.mrkuhne.mezo.feature.pantry.service.PantryNameIndex;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Learned aliases (mezo-r36n9.303): a saved AI draft line that kept or swapped to a pantry item / recipe teaches
 * "what he said" -> "what he meant"; the next draft resolves that word first, before any lexical guess.
 */
@Service
@RequiredArgsConstructor
public class FoodAliasService {

    /** One remembered pairing; exactly one of the ids is set. */
    public record AliasHit(UUID pantryItemId, UUID recipeId, int uses, Instant lastUsedAt) {
    }

    private final FoodAliasRepository repository;

    /** Accent-free, lower-case, pack size stripped — the SAME folding the pantry name index uses. */
    public static String saidKey(String said) {
        return PantryNameIndex.normalizeWithoutPackSize(said);
    }

    /** Upsert: a first sighting stores {@code uses = 1}, every repeat adds one. A blank name or no target is ignored. */
    @Transactional
    public void learn(UUID owner, String saidName, UUID pantryItemId, UUID recipeId) {
        String key = saidKey(saidName);
        if (key.isEmpty() || (pantryItemId == null) == (recipeId == null)) {
            return;
        }
        FoodAliasEntity alias = (pantryItemId != null
            ? repository.findByCreatedByAndSaidKeyAndPantryItemId(owner, key, pantryItemId)
            : repository.findByCreatedByAndSaidKeyAndRecipeId(owner, key, recipeId)).orElse(null);
        if (alias == null) {
            alias = new FoodAliasEntity();
            alias.setCreatedBy(owner);
            alias.setSaidKey(key);
            alias.setPantryItemId(pantryItemId);
            alias.setRecipeId(recipeId);
            alias.setUses(1);
        } else {
            alias.setUses(alias.getUses() + 1);
        }
        alias.setLastUsedAt(Instant.now());
        repository.save(alias);
    }

    /** Every pairing remembered for this word, most used first. */
    @Transactional(readOnly = true)
    public List<AliasHit> lookup(UUID owner, String saidName) {
        String key = saidKey(saidName);
        if (key.isEmpty()) {
            return List.of();
        }
        return repository.findByCreatedByAndSaidKeyOrderByUsesDescLastUsedAtDesc(owner, key).stream()
            .map(a -> new AliasHit(a.getPantryItemId(), a.getRecipeId(), a.getUses(), a.getLastUsedAt()))
            .toList();
    }
}
