package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.RecipeRequest;
import io.mrkuhne.mezo.api.dto.RecipeResponse;
import io.mrkuhne.mezo.api.dto.WorkshopDraft;
import io.mrkuhne.mezo.api.dto.WorkshopDraftLine;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.meal.repository.MealItemRepository;
import io.mrkuhne.mezo.feature.recipe.service.RecipeService;
import io.mrkuhne.mezo.feature.recipe.service.RecipeWorkshopService;
import java.math.BigDecimal;
import java.time.Duration;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Component;

/**
 * A new recipe (mezo-r36n9.414): {@code {name, category, servings, items:[lines], steps:[text], note?}}. The model only
 * passes the owner's wish; the app's recipe workshop writes the draft from his pantry. The macros are the whole recipe's.
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class RecipeActionHandler implements ChatActionHandler {

    private static final Set<String> CATEGORIES = Set.of("breakfast", "lunch", "dinner", "snack");
    private static final int MAX_ITEMS = 30;
    private static final int MAX_STEPS = 20;
    /** {@code changed} entry of an ingredient. */
    private static final String ITEM = "item:";

    private final ObjectProvider<RecipeWorkshopService> workshop;
    private final RecipeCardFoods foods;
    private final RecipeService recipes;
    private final MealItemRepository eaten;

    @Override
    public String type() {
        return "recipe";
    }

    @Override
    public Duration validFor() {
        return PlanDraft.VALID_FOR;
    }

    @Override
    public boolean keepsPrevious() {
        return true;
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        if (in.has("items")) {
            return card(owner, in.requireText("name"), in.text("category"), in.requireInteger("servings", 1, 12),
                in.list("items").stream().map(RecipeActionHandler::checked).toList(), steps(input.get("steps")));
        }
        RecipeWorkshopService service = workshop.getIfAvailable();
        if (service == null) {
            throw ChatActionErrors.unavailable();
        }
        Map<String, Object> previous = PlanDraft.previous(input);
        WorkshopDraft d = service.preview(owner, in.requireText("wish"), previous.isEmpty() ? null : draft(previous));
        Map<String, Object> card = card(owner, d.getName(), d.getCategory(), d.getServings(),
            foods.lines(owner, d.getLines()), d.getSteps());
        return previous.isEmpty() ? card : marked(previous, PlanDraft.marked(input, card, "name", "servings"));
    }

    private Map<String, Object> card(UUID owner, String name, String category, int servings,
            List<Map<String, Object>> items, List<String> steps) {
        if (items.isEmpty() || items.size() > MAX_ITEMS) {
            throw ChatActionErrors.field("items");
        }
        List<String> unknown = foods.unknownFor(owner, items);
        return ActionPayload.of("name", HabitActionHandler.cut(name, 120),
            "category", category != null && CATEGORIES.contains(category) ? category : "dinner", "servings", servings, "items", items,
            "steps", steps.stream().limit(MAX_STEPS).map(s -> HabitActionHandler.cut(s, 2000)).toList(),
            "note", unknown.isEmpty() ? null : "Nincs allergénadatom róla: " + String.join(", ", unknown) + ".");
    }

    /** The ingredients whose amount moved, that are new, next to the card's own fields. */
    @SuppressWarnings("unchecked")
    private static Map<String, Object> marked(Map<String, Object> previous, Map<String, Object> card) {
        Map<String, Double> before = new ActionPayload(previous).list("items").stream().collect(Collectors.toMap(
            i -> String.valueOf(i.get("name")), i -> ((Number) i.get("amount")).doubleValue(), Double::sum));
        List<String> changed = new ArrayList<>((List<String>) card.getOrDefault(PlanDraft.CHANGED, List.of()));
        for (Map<String, Object> i : new ActionPayload(card).list("items")) {
            if (!Objects.equals(before.get(String.valueOf(i.get("name"))), ((Number) i.get("amount")).doubleValue())) {
                changed.add(ITEM + i.get("name"));
            }
        }
        if (!changed.isEmpty()) {
            card.put(PlanDraft.CHANGED, changed);
        }
        return card;
    }

    /** The open card back as the workshop's own draft: a correction keeps everything he did not mention. */
    private static WorkshopDraft draft(Map<String, Object> card) {
        ActionPayload p = new ActionPayload(card);
        WorkshopDraft d = new WorkshopDraft();
        d.setName(p.requireText("name"));
        d.setCategory(p.requireText("category"));
        d.setServings(p.requireInteger("servings", 1, 12));
        d.setSteps(steps(card.get("steps")));
        d.setLines(p.list("items").stream().map(RecipeActionHandler::workshopLine).toList());
        return d;
    }

    private static WorkshopDraftLine workshopLine(Map<String, Object> item) {
        ActionPayload p = new ActionPayload(item);
        WorkshopDraftLine l = new WorkshopDraftLine();
        l.setSource(p.requireText("source"));
        l.setPantryItemId(p.uuid("pantryItemId"));
        l.setName(p.requireText("name"));
        l.setAmount(p.requireDecimal("amount", "0.01", "20000"));
        l.setUnit(p.requireText("unit"));
        if (l.getPantryItemId() == null) {
            BigDecimal ratio = l.getAmount().divide(p.requireDecimal("per", "0.01", "20000"), java.math.MathContext.DECIMAL64);
            l.setKcal(p.requireDecimal("kcal", "0", "50000").multiply(ratio));
            l.setProteinG(p.requireDecimal("proteinG", "0", "50000").multiply(ratio));
            l.setCarbsG(p.requireDecimal("carbsG", "0", "50000").multiply(ratio));
            l.setFatG(p.requireDecimal("fatG", "0", "50000").multiply(ratio));
        }
        return l;
    }

    private static List<String> steps(Object raw) {
        return raw instanceof List<?> l ? l.stream().filter(Objects::nonNull).map(Object::toString)
            .filter(s -> !s.isBlank()).toList() : List.of();
    }

    /** A line as the phone sends it back; only the amount is the owner's to change, but every number is checked. */
    private static Map<String, Object> checked(Map<String, Object> item) {
        ActionPayload p = new ActionPayload(item);
        for (String key : List.of("source", "name", "unit")) {
            p.requireText(key);
        }
        p.requireDecimal("amount", "0.01", "20000");
        p.requireDecimal("per", "0.01", "20000");
        for (String key : List.of("kcal", "proteinG", "carbsG", "fatG")) {
            p.requireDecimal(key, "0", "50000");
        }
        return new LinkedHashMap<>(item);
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        RecipeRequest req = new RecipeRequest();
        req.setName(p.requireText("name"));
        req.setCategory(p.requireText("category"));
        req.setServings(p.requireInteger("servings", 1, 12));
        req.setSteps(steps(payload.get("steps")));
        req.setIngredients(foods.onShelf(owner, p.list("items")));
        req.setClientRef(ref);
        RecipeResponse saved = recipes.create(owner, req);
        return ActionPayload.of("id", saved.getId().toString(), "state", fingerprint(saved));
    }

    /** The recipe goes, the foods stay on his shelf. Cooked, eaten or edited since: it is his now. */
    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        UUID id = new ActionPayload(undo).requireUuid("id");
        Optional<RecipeResponse> now = recipes.find(owner, id);
        if (now.isEmpty()) {
            return;
        }
        if (!fingerprint(now.get()).equals(undo.get("state")) || !eaten
                .findByRecipeIdAndCreatedByAndDeletedFalseOrderByMeal_LoggedAtDesc(id, owner).isEmpty()) {
            throw ChatActionErrors.changed();
        }
        recipes.delete(owner, id);
    }

    private static String fingerprint(RecipeResponse r) {
        return r.getName() + "|" + r.getCategory() + "|" + r.getServings() + "|"
            + (r.getSteps() == null ? 0 : r.getSteps().hashCode()) + "|" + r.getIngredients().stream()
            .map(i -> i.getName() + " " + i.getAmount().stripTrailingZeros().toPlainString() + i.getUnit())
            .collect(Collectors.joining(";"));
    }

    @Override
    public String line(Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        double kcal = p.list("items").stream().map(ActionPayload::new).mapToDouble(i -> i.decimal("kcal").doubleValue()
            * i.decimal("amount").doubleValue() / i.decimal("per").doubleValue()).sum();
        int servings = p.requireInteger("servings", 1, 12);
        return "recept: " + payload.get("name") + ", " + servings + " adag, egy adag kb. " + Math.round(kcal / servings)
            + " kcal; hozzávalók: " + p.list("items").stream()
            .map(i -> i.get("name") + " " + i.get("amount") + " " + i.get("unit")).collect(Collectors.joining(", "))
            + (payload.get("note") == null ? "" : "; " + payload.get("note"));
    }

    @Override
    public boolean sameThing(Map<String, Object> a, Map<String, Object> b) {
        return Objects.equals(a.get("name"), b.get("name"));
    }
}
