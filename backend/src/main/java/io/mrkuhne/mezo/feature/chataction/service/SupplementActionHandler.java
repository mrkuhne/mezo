package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.PantryItemRequest;
import io.mrkuhne.mezo.api.dto.ProtocolItemCreateRequest;
import io.mrkuhne.mezo.api.dto.ProtocolItemPatchRequest;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.fuel.entity.ProtocolItemEntity;
import io.mrkuhne.mezo.feature.fuel.service.ProtocolService;
import io.mrkuhne.mezo.feature.fuel.service.ProtocolService.Placed;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.feature.pantry.repository.PantryItemRepository;
import io.mrkuhne.mezo.feature.pantry.service.PantryService;
import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;

/**
 * His supplements' day: {@code {action: add|change|remove, name, dose?, fromDose?, slotKey, slotTitle, fromSlotTitle?,
 * slots, itemId?, pantryItemId?}}. The daypart is always given, so the tap never asks the placing AI. A dose nobody said
 * stays blank: Boop never makes one up. Medicines are not handled here at all.
 */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class SupplementActionHandler implements ChatActionHandler {

    private static final String ADD = "add";
    private static final String CHANGE = "change";
    private static final String REMOVE = "remove";
    private static final Set<String> KINDS = Set.of("supplement", "stim");
    private static final int MAX_DOSE = 60;
    private static final TypeReference<java.util.LinkedHashMap<String, Object>> MAP = new TypeReference<>() {
    };

    private final ProtocolService protocol;
    private final TickList ticks;
    private final PantryItemRepository shelf;
    private final PantryService pantry;
    private final ObjectMapper objectMapper;

    /** A place in his day with the shelf row behind it. */
    private record Place(ProtocolItemEntity item, PantryItemEntity food) {

        String name() {
            return food.getCatalog().getName();
        }

        String dose() {
            return item.getDose() == null || item.getDose().isBlank() ? food.getDose() : item.getDose();
        }

        String label() {
            return name() + " (" + StackSlots.title(item.getSlotKey()) + (dose() == null ? "" : ", " + dose()) + ")";
        }
    }

    @Override
    public String type() {
        return "supplement";
    }

    @Override
    public Map<String, Object> prepare(UUID owner, Map<String, Object> input) {
        ActionPayload in = new ActionPayload(input);
        String action = in.has("action") ? in.text("action") : ADD;
        String slotKey = in.text("slotKey");
        if (slotKey != null && StackSlots.zone(slotKey) == null) {
            throw ChatActionErrors.field("slotKey");
        }
        String dose = in.text("dose");
        if (dose != null && dose.length() > MAX_DOSE) {
            throw ChatActionErrors.field("dose");
        }
        List<PantryItemEntity> mine = shelf.findByCreatedByAndDeletedFalseOrderByNameAsc(owner);
        List<Place> places = places(owner, mine);
        if (ADD.equals(action)) {
            return add(in, mine, places, slotKey, dose);
        }
        if (!CHANGE.equals(action) && !REMOVE.equals(action)) {
            throw ChatActionErrors.field("action");
        }
        Place was = place(in, mine, places);
        boolean remove = REMOVE.equals(action);
        String to = remove || slotKey == null ? was.item().getSlotKey() : slotKey;
        boolean moved = !to.equals(was.item().getSlotKey());
        boolean dosed = !remove && dose != null && !dose.equals(was.dose());
        if (!remove && !moved && !dosed) {
            throw ChatActionErrors.stale("CHAT_ACTION_NOTHING_CHANGES");
        }
        if (moved && places.stream().anyMatch(p -> p.food().getId().equals(was.food().getId()) && to.equals(p.item().getSlotKey()))) {
            throw ChatActionErrors.stale("CHAT_ACTION_SUPPLEMENT_THERE");
        }
        return ActionPayload.of("action", action, "itemId", was.item().getId().toString(), "name", was.name(),
            "dose", dosed ? dose : was.dose(), "fromDose", dosed ? was.dose() : null, "slotKey", to,
            "slotTitle", StackSlots.title(to), "fromSlotTitle", moved ? StackSlots.title(was.item().getSlotKey()) : null,
            "slots", remove ? null : StackSlots.choices());
    }

    private Map<String, Object> add(ActionPayload in, List<PantryItemEntity> mine, List<Place> places, String slotKey, String dose) {
        String name = in.requireText("name");
        if (name.length() > 80) {
            throw ChatActionErrors.field("name");
        }
        if (slotKey == null) {
            throw ChatActionErrors.field("slotKey");
        }
        PantryItemEntity known = in.has("pantryItemId")
            ? mine.stream().filter(i -> i.getId().toString().equals(in.text("pantryItemId"))).findFirst().orElseThrow(ChatActionErrors::notFound)
            : known(name, mine);
        if (known != null && places.stream().anyMatch(p -> p.food().getId().equals(known.getId()) && slotKey.equals(p.item().getSlotKey()))) {
            throw ChatActionErrors.stale("CHAT_ACTION_SUPPLEMENT_THERE");
        }
        return ActionPayload.of("action", ADD, "pantryItemId", known == null ? null : known.getId().toString(),
            "name", known == null ? name : known.getCatalog().getName(),
            "dose", dose != null || known == null ? dose : known.getDose(), "slotKey", slotKey,
            "slotTitle", StackSlots.title(slotKey), "slots", StackSlots.choices());
    }

    /** His own shelf row of this name; a medicine of the name stops the card. */
    private static PantryItemEntity known(String name, List<PantryItemEntity> mine) {
        List<PantryItemEntity> hits = EntryWords.find(name, mine.stream().filter(i -> !"food".equals(i.getCatalog().getKind())).toList(),
            i -> i.getCatalog().getName());
        if (hits.stream().anyMatch(i -> !KINDS.contains(i.getCatalog().getKind()))) {
            throw ChatActionErrors.stale("CHAT_ACTION_MEDICINE");
        }
        if (hits.size() > 1) {
            throw EntryChoice.several(hits.stream().map(i -> i.getCatalog().getName()).toList());
        }
        return hits.isEmpty() ? null : hits.getFirst();
    }

    private List<Place> places(UUID owner, List<PantryItemEntity> mine) {
        Map<UUID, PantryItemEntity> byId = mine.stream().filter(i -> KINDS.contains(i.getCatalog().getKind()))
            .collect(Collectors.toMap(PantryItemEntity::getId, i -> i));
        return ticks.active(owner).stream().filter(p -> p.getSlotKey() != null && byId.containsKey(p.getPantryItemId()))
            .map(p -> new Place(p, byId.get(p.getPantryItemId()))).toList();
    }

    private static Place place(ActionPayload in, List<PantryItemEntity> mine, List<Place> places) {
        if (in.has("itemId")) {
            return places.stream().filter(p -> p.item().getId().toString().equals(in.text("itemId"))).findFirst()
                .orElseThrow(ChatActionErrors::notFound);
        }
        List<Place> hits = EntryWords.find(in.requireText("name"), places, Place::name);
        if (hits.size() > 1 && in.has("fromSlotKey")) {
            hits = hits.stream().filter(p -> in.text("fromSlotKey").equals(p.item().getSlotKey())).toList();
        }
        if (hits.isEmpty()) {
            known(in.text("name"), mine); // a medicine says so
            throw EntryChoice.none(places.stream().map(Place::label).toList());
        }
        if (hits.size() > 1) {
            throw EntryChoice.several(hits.stream().map(Place::label).toList());
        }
        return hits.getFirst();
    }

    @Override
    public Map<String, Object> execute(UUID owner, UUID ref, Map<String, Object> payload) {
        ActionPayload p = new ActionPayload(payload);
        String dose = p.text("dose");
        String slotKey = p.requireText("slotKey");
        if (ADD.equals(p.text("action"))) {
            UUID food = p.uuid("pantryItemId");
            boolean created = food == null;
            if (created) {
                PantryItemRequest req = new PantryItemRequest();
                req.setKind(PantryItemRequest.KindEnum.SUPPLEMENT);
                req.setName(p.requireText("name"));
                req.setDose(dose);
                if (dose == null) { // the shelf wants a dose or a portion; a portion claims nothing
                    req.setPer(BigDecimal.ONE);
                    req.setUnit("adag");
                }
                food = pantry.createItem(owner, req).getId();
            }
            UUID item = protocol.addItem(owner, new ProtocolItemCreateRequest().pantryItemId(food).slotKey(slotKey).dose(dose)).getId();
            return ActionPayload.of("itemId", item.toString(), "foodId", created ? food.toString() : null,
                "foodState", created ? food(owner, food) : null, "state", state(owner, item));
        }
        UUID item = p.requireUuid("itemId");
        Map<String, Object> before = objectMapper.convertValue(protocol.placed(owner, item).orElseThrow(ChatActionErrors::notFound), MAP);
        before.values().removeIf(Objects::isNull);
        if (REMOVE.equals(p.text("action"))) {
            protocol.deleteItem(owner, item);
        } else {
            ProtocolItemPatchRequest patch = new ProtocolItemPatchRequest();
            if (p.has("fromSlotTitle")) {
                patch.setSlotKey(slotKey);
            }
            patch.setDose(dose);
            protocol.patchItem(owner, item, patch);
        }
        return ActionPayload.of("itemId", item.toString(), "before", before, "state", state(owner, item));
    }

    /** The shelf row's own details; filled in since, it is his. */
    private String food(UUID owner, UUID id) {
        return shelf.findByIdAndCreatedByAndDeletedFalse(id, owner).map(PantryActionHandler::state).orElse(null);
    }

    private String state(UUID owner, UUID item) {
        return protocol.placed(owner, item).map(i -> i.slotKey() + "|" + i.dose()).orElse("gone");
    }

    @Override
    public void undo(UUID owner, Map<String, Object> payload, Map<String, Object> undo) {
        ActionPayload u = new ActionPayload(undo);
        UUID item = u.requireUuid("itemId");
        String now = state(owner, item);
        if (ADD.equals(payload.get("action"))) {
            if (!"gone".equals(now)) {
                if (!now.equals(undo.get("state"))) {
                    throw ChatActionErrors.changed();
                }
                protocol.deleteItem(owner, item);
            }
            UUID food = u.uuid("foodId"); // the shelf row this card made, unless he already took it or placed it elsewhere
            if (food != null && Objects.equals(food(owner, food), undo.get("foodState")) && !shelf.inUse(food)) {
                pantry.deleteItem(owner, food);
            }
            return;
        }
        if (!now.equals(undo.get("state"))) {
            throw ChatActionErrors.changed();
        }
        Placed before = objectMapper.convertValue(undo.get("before"), Placed.class);
        if (ticks.active(owner).stream().anyMatch(i -> !i.getId().equals(before.id())
                && i.getPantryItemId().equals(before.pantryItemId()) && Objects.equals(i.getSlotKey(), before.slotKey()))) {
            throw ChatActionErrors.changed(); // he put it back himself
        }
        protocol.putBack(owner, before);
    }

    @Override
    public boolean sameThing(Map<String, Object> a, Map<String, Object> b) {
        return Objects.equals(a.get("action"), b.get("action"));
    }

    @Override
    public String line(Map<String, Object> p) {
        String what = p.get("name") + ", " + p.get("slotTitle") + (p.get("dose") == null ? ", adag nélkül" : ", " + p.get("dose"));
        return switch (String.valueOf(p.get("action"))) {
            case REMOVE -> "kiegészítő levétele a napjáról: " + what;
            case CHANGE -> "kiegészítő átírása: " + what + (p.get("fromDose") == null ? "" : " (eddig " + p.get("fromDose") + ")")
                + (p.get("fromSlotTitle") == null ? "" : " (eddig " + p.get("fromSlotTitle") + ")");
            default -> "új kiegészítő a napjába: " + what;
        };
    }
}
