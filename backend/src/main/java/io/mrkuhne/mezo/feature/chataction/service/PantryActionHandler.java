package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.PantryItemResponse;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.pantry.entity.PantryCatalogEntity;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.feature.pantry.repository.PantryItemRepository;
import io.mrkuhne.mezo.feature.pantry.service.PantryEstimateValidator.Facts;
import io.mrkuhne.mezo.feature.pantry.service.PantryQuickAddService;
import io.mrkuhne.mezo.feature.pantry.service.PantryQuickAddService.Found;
import io.mrkuhne.mezo.feature.pantry.service.PantryService;
import java.math.BigDecimal;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Component;

/**
 * A food for his shelf: {@code {name, source: catalog|estimate, catalogId?, per, unit, kcal, proteinG, carbsG, fatG, …}}.
 * A known food carries its own facts; a new one is estimated when the card is made, and only the tap saves it.
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class PantryActionHandler implements ChatActionHandler {

    private static final String ESTIMATE = "estimate";

    private final ObjectProvider<PantryQuickAddService> quickAdd;
    private final PantryService pantry;
    private final PantryItemRepository shelf;

    @Override
    public String type() {
        return "pantry";
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        String name = in.requireText("name");
        if (name.length() > 120) {
            throw ChatActionErrors.field("name");
        }
        Found food = ESTIMATE.equals(in.text("source")) ? shown(in)
            : in.has("catalogId") ? service().look(owner, in.requireUuid("catalogId")) : service().look(owner, name);
        boolean mine = food.catalogId() != null
            ? shelf.findByCreatedByAndCatalog_IdAndDeletedFalse(owner, food.catalogId()).isPresent()
            : shelf.findByCreatedByAndDeletedFalseOrderByNameAsc(owner).stream()
                .anyMatch(i -> i.getCatalog().getName().equalsIgnoreCase(food.name()));
        if (mine) {
            throw ChatActionErrors.stale("CHAT_ACTION_ON_SHELF");
        }
        Facts f = food.facts();
        return ActionPayload.of("name", food.name(), "source", food.catalogId() == null ? ESTIMATE : "catalog",
            "catalogId", food.catalogId() == null ? null : food.catalogId().toString(),
            "per", number(food.per()), "unit", food.unit(), "kcal", number(f.kcal()), "proteinG", number(f.proteinG()),
            "carbsG", number(f.carbsG()), "fatG", number(f.fatG()), "fiberG", number(f.fiberG()), "sugarG", number(f.sugarG()),
            "saltG", number(f.saltG()), "saturatedFatG", number(f.saturatedFatG()));
    }

    private static Double number(BigDecimal v) {
        return v == null ? null : v.doubleValue();
    }

    /** The estimate as the card holds it, with his edits: the tap never estimates again. */
    private static Found shown(ActionPayload in) {
        String unit = in.requireText("unit");
        BigDecimal kcal = in.requireDecimal("kcal", "0", "900");
        return new Found(null, in.requireText("name"), in.requireDecimal("per", "1", "100"), unit,
            new Facts(unit, kcal, grams(in, "proteinG"), grams(in, "carbsG"), grams(in, "fatG"), in.decimal("fiberG"),
                in.decimal("sugarG"), in.decimal("saltG"), in.decimal("saturatedFatG")));
    }

    private static BigDecimal grams(ActionPayload in, String key) {
        return in.requireDecimal(key, "0", "100");
    }

    private PantryQuickAddService service() {
        PantryQuickAddService service = quickAdd.getIfAvailable();
        if (service == null) {
            throw ChatActionErrors.unavailable();
        }
        return service;
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        UUID catalogId = p.uuid("catalogId");
        PantryItemResponse saved = catalogId != null ? pantry.addFromCatalog(owner, catalogId) : service().save(owner, shown(p));
        return ActionPayload.of("id", saved.getId().toString(), "state", state(owner, saved.getId()));
    }

    /** Off the shelf again, unless he built on it since: a recipe or a meal uses it, or he filled in its details. */
    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        UUID id = new ActionPayload(undo).requireUuid("id");
        String now = state(owner, id);
        if (now == null) {
            return;
        }
        if (!now.equals(undo.get("state")) || shelf.inUse(id)) {
            throw ChatActionErrors.changed();
        }
        pantry.deleteItem(owner, id);
    }

    private String state(UUID owner, UUID id) {
        return shelf.findByIdAndCreatedByAndDeletedFalse(id, owner).map(PantryActionHandler::state).orElse(null);
    }

    static String state(PantryItemEntity i) {
        PantryCatalogEntity c = i.getCatalog();
        return String.join("|", c.getName(), plain(c.getKcal()), plain(c.getProteinG()), plain(c.getCarbsG()), plain(c.getFatG()),
            plain(i.getStockQty()), Objects.toString(i.getPriceHuf()), Objects.toString(i.getNotes()), Objects.toString(i.getDose()));
    }

    private static String plain(BigDecimal v) {
        return v == null ? "-" : v.stripTrailingZeros().toPlainString();
    }

    @Override
    public boolean sameThing(Map<String, Object> a, Map<String, Object> b) {
        return true;
    }

    @Override
    public String line(Map<String, Object> p) {
        return "kamrába: " + p.get("name") + ", " + p.get("per") + " " + p.get("unit") + ": "
            + (ESTIMATE.equals(p.get("source")) ? "becsülve kb. " : "") + p.get("kcal") + " kcal, " + p.get("proteinG")
            + " g fehérje, " + p.get("carbsG") + " g szénhidrát, " + p.get("fatG") + " g zsír";
    }
}
