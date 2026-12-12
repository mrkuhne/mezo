package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.PantryItemRequest;
import io.mrkuhne.mezo.api.dto.PantryItemResponse;
import io.mrkuhne.mezo.api.dto.PantrySource;
import io.mrkuhne.mezo.api.dto.RecipeIngredientRequest;
import io.mrkuhne.mezo.api.dto.WorkshopDraftLine;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.nutrition.service.AllergenKeys;
import io.mrkuhne.mezo.feature.nutrition.service.AllergenState;
import io.mrkuhne.mezo.feature.nutrition.service.NovaRule;
import io.mrkuhne.mezo.feature.nutrition.service.Sensitivity;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityLevel;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityProfile;
import io.mrkuhne.mezo.feature.nutrition.service.SensitivityService;
import io.mrkuhne.mezo.feature.pantry.entity.PantryCatalogEntity;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.feature.pantry.repository.PantryCatalogRepository;
import io.mrkuhne.mezo.feature.pantry.repository.PantryItemRepository;
import io.mrkuhne.mezo.feature.pantry.service.PantryNameIndex;
import io.mrkuhne.mezo.feature.pantry.service.PantryService;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * The ingredients of a recipe card: from the workshop's draft lines to the card's (a meal line's shape: {@code kcal} and
 * the macros are for {@code per} of the unit), checked against what he does not eat, and at the tap onto his shelf.
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class RecipeCardFoods {

    private final PantryItemRepository shelf;
    private final PantryCatalogRepository catalog;
    private final PantryService pantry;
    private final SensitivityService sensitivities;

    @Transactional(readOnly = true)
    public List<Map<String, Object>> lines(UUID owner, List<WorkshopDraftLine> draft) {
        List<Map<String, Object>> out = new ArrayList<>();
        for (WorkshopDraftLine l : draft) {
            PantryCatalogEntity food = "pantry".equals(l.getSource()) ? food(owner, l.getPantryItemId()).orElse(null) : null;
            if (food != null) {
                out.add(line("pantry", l.getPantryItemId(), food.getName(), l.getAmount(),
                    food.getServingUnit() == null || food.getServingUnit().isBlank() ? "g" : food.getServingUnit(),
                    food.getServingAmount() == null ? BigDecimal.valueOf(100) : food.getServingAmount(),
                    food.getKcal(), food.getProteinG(), food.getCarbsG(), food.getFatG()));
            } else if (l.getKcal() != null) {
                out.add(line("estimate", null, l.getName(), l.getAmount(), l.getUnit(), l.getAmount(),
                    l.getKcal(), l.getProteinG(), l.getCarbsG(), l.getFatG()));
            }
        }
        return out;
    }

    private static Map<String, Object> line(String source, UUID id, String name, BigDecimal amount, String unit,
            BigDecimal per, BigDecimal kcal, BigDecimal p, BigDecimal c, BigDecimal f) {
        return ActionPayload.of("source", source, "pantryItemId", id == null ? null : id.toString(), "name", name,
            "amount", amount.doubleValue(), "unit", unit, "per", per.doubleValue(), "basisUnit", unit,
            "kcal", number(kcal), "proteinG", number(p), "carbsG", number(c), "fatG", number(f));
    }

    private static double number(BigDecimal v) {
        return v == null ? 0 : v.doubleValue();
    }

    /** His shelf row's food, or the catalog food itself when the draft only matched the catalog. */
    private Optional<PantryCatalogEntity> food(UUID owner, UUID id) {
        return id == null ? Optional.empty() : shelf.findByIdAndCreatedByAndDeletedFalse(id, owner)
            .map(PantryItemEntity::getCatalog).or(() -> catalog.findById(id).filter(c -> !c.isDeleted()));
    }

    /**
     * Refuses the card when an ingredient holds something he excluded (by the food's own data, or by its name), and
     * returns the ingredients nothing is known about while he has an allergy: the card says so instead of staying silent.
     */
    @Transactional(readOnly = true)
    public List<String> unknownFor(UUID owner, List<Map<String, Object>> lines) {
        SensitivityProfile all = sensitivities.profile(owner);
        SensitivityProfile profile = new SensitivityProfile(all.items(), new NovaRule(false, NovaRule.defaults().maxLevel()));
        Set<String> unknown = new LinkedHashSet<>();
        for (Map<String, Object> l : lines) {
            ActionPayload p = new ActionPayload(l);
            String name = p.requireText("name");
            PantryCatalogEntity food = food(owner, p.uuid("pantryItemId")).orElse(null);
            Map<String, AllergenState> states = food == null || food.getAllergens() == null ? Map.of() : food.getAllergens();
            for (Sensitivity s : profile.items()) {
                if (!AllergenKeys.isEu14(s.key())) {
                    if (name.toLowerCase(Locale.ROOT).contains(s.key().toLowerCase(Locale.ROOT))) {
                        throw ChatActionErrors.stale("CHAT_ACTION_FORBIDDEN_FOOD");
                    }
                    continue;
                }
                var one = new SensitivityProfile(List.of(s), profile.novaRule());
                if (!SensitivityService.verdict(one, states, null, food == null ? null : food.isLactoseFree()).blocksSuggestion()) {
                    continue;
                }
                if (states.getOrDefault(s.key(), AllergenState.UNKNOWN) != AllergenState.UNKNOWN) {
                    throw ChatActionErrors.stale("CHAT_ACTION_FORBIDDEN_FOOD");
                }
                if (s.level() == SensitivityLevel.ALLERGY) {
                    unknown.add(name);
                }
            }
        }
        return List.copyOf(unknown);
    }

    /** The lines as the recipe takes them; a food he does not have yet goes on his shelf now, with the tap. */
    @Transactional
    public List<RecipeIngredientRequest> onShelf(UUID owner, List<Map<String, Object>> lines) {
        List<RecipeIngredientRequest> out = new ArrayList<>();
        for (Map<String, Object> l : lines) {
            ActionPayload p = new ActionPayload(l);
            RecipeIngredientRequest r = new RecipeIngredientRequest();
            r.setAmount(p.requireDecimal("amount", "0.01", "20000"));
            r.setUnit(p.requireText("unit"));
            UUID id = p.uuid("pantryItemId");
            if (id == null) {
                r.setPantryItemId(estimated(owner, p));
            } else if (shelf.findByIdAndCreatedByAndDeletedFalse(id, owner).isPresent()) {
                r.setPantryItemId(id);
            } else {
                r.setCatalogId(id);
            }
            out.add(r);
        }
        return out;
    }

    /** An estimated ingredient becomes a shelf food marked as an estimate, its facts per 100 g/ml or per piece. */
    private UUID estimated(UUID owner, ActionPayload p) {
        String unit = p.requireText("unit");
        BigDecimal basis = Set.of("g", "ml").contains(unit) ? BigDecimal.valueOf(100) : BigDecimal.ONE;
        BigDecimal per = p.requireDecimal("per", "0.01", "20000");
        PantryItemRequest req = new PantryItemRequest();
        req.setKind(PantryItemRequest.KindEnum.FOOD);
        req.setSource(PantrySource.AI_ESTIMATE);
        req.setName(p.requireText("name"));
        req.setPer(basis);
        req.setUnit(unit);
        req.setKcal(scaled(p, "kcal", basis, per));
        req.setProteinG(scaled(p, "proteinG", basis, per));
        req.setCarbsG(scaled(p, "carbsG", basis, per));
        req.setFatG(scaled(p, "fatG", basis, per));
        PantryItemResponse saved = pantry.createItem(owner, req);
        if (!PantryNameIndex.sameUnit(unit, saved.getUnit())) {
            // a food of this name exists in another unit: 2 pieces must not turn into 2 grams of it
            req.setName(p.requireText("name") + " (" + unit + ")");
            saved = pantry.createItem(owner, req);
        }
        return saved.getId();
    }

    private static BigDecimal scaled(ActionPayload p, String key, BigDecimal basis, BigDecimal per) {
        return p.requireDecimal(key, "0", "50000").multiply(basis).divide(per, 2, RoundingMode.HALF_UP);
    }
}
