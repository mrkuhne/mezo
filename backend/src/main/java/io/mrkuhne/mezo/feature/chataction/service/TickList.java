package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.api.dto.IntakeResponse;
import io.mrkuhne.mezo.api.dto.ShoppingItem;
import io.mrkuhne.mezo.feature.chataction.config.ChatActionsEnabled;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.fuel.entity.ProtocolItemEntity;
import io.mrkuhne.mezo.feature.fuel.repository.ProtocolItemRepository;
import io.mrkuhne.mezo.feature.fuel.repository.ProtocolRepository;
import io.mrkuhne.mezo.feature.fuel.service.IntakeService;
import io.mrkuhne.mezo.feature.habit.config.HabitProperties;
import io.mrkuhne.mezo.feature.habit.entity.HabitDayEntity;
import io.mrkuhne.mezo.feature.habit.entity.HabitDefEntity;
import io.mrkuhne.mezo.feature.habit.repository.HabitDayRepository;
import io.mrkuhne.mezo.feature.habit.service.HabitCatalogService;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.feature.pantry.repository.PantryItemRepository;
import io.mrkuhne.mezo.feature.season.service.ShoppingListService;
import java.time.DayOfWeek;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/** What can be ticked on a day: his hand-ticked habits, his supplements and this and next week's shopping list. Reads only. */
@Component
@RequiredArgsConstructor
@ChatActionsEnabled
public class TickList {

    private static final Set<String> TAKEN = Set.of("supplement", "stim"); // a medicine's dose is never a card

    /** {@code id}: the habit's key, the shelf item's or the list row's id. */
    public record Item(String kind, String id, String name, String sub, String slotKey, String dose, boolean done) {

        String key() {
            return TickList.key(kind, id, slotKey);
        }
    }

    private final ObjectProvider<HabitCatalogService> catalog;
    private final HabitDayRepository habitDays;
    private final HabitProperties habitProperties;
    private final ProtocolRepository protocols;
    private final ProtocolItemRepository protocolItems;
    private final PantryItemRepository shelf;
    private final IntakeService intakes;
    private final ShoppingListService shopping;
    private final OwnerToday today;

    static String key(Map<String, Object> row) {
        return key(String.valueOf(row.get("kind")), String.valueOf(row.get("id")), new ActionPayload(row).text("slotKey"));
    }

    private static String key(String kind, String id, String slotKey) {
        return kind + "|" + id + "|" + (slotKey == null ? "" : slotKey);
    }

    @Transactional(readOnly = true)
    public List<Item> of(UUID owner, LocalDate date) {
        List<Item> out = new ArrayList<>(habits(owner, date));
        out.addAll(supplements(owner, date));
        out.addAll(shopping(owner, monday()));
        return out;
    }

    private List<Item> habits(UUID owner, LocalDate date) {
        HabitCatalogService service = catalog.getIfAvailable();
        if (service == null || date.isBefore(today.today().minusDays(habitProperties.backfillDays()))) {
            return List.of();
        }
        Set<String> done = habitDays.findByCreatedByAndHabitDate(owner, date).stream()
            .filter(d -> HabitDayEntity.STATUS_DONE.equals(d.getStatus())).map(HabitDayEntity::getHabitKey).collect(Collectors.toSet());
        return service.activeOrderedWithoutBootstrap(owner).stream()
            .filter(d -> HabitDefEntity.MODE_MANUAL.equals(d.getMode()))
            .map(d -> new Item(TickActionHandler.HABIT, d.getHabitKey(), d.getTitle(), "Szokás", null, null,
                done.contains(d.getHabitKey()))).toList();
    }

    /** Every place of a supplement in his day, then the ones that only stand on the shelf. */
    private List<Item> supplements(UUID owner, LocalDate date) {
        Map<UUID, PantryItemEntity> mine = shelf.findByCreatedByAndDeletedFalseOrderByNameAsc(owner).stream()
            .filter(i -> TAKEN.contains(i.getCatalog().getKind()))
            .collect(Collectors.toMap(PantryItemEntity::getId, Function.identity(), (a, b) -> a, java.util.LinkedHashMap::new));
        Set<String> taken = new HashSet<>();
        for (IntakeResponse i : intakes.listForDay(owner, date).getIntakes()) {
            taken.add(i.getPantryItemId() + "|" + i.getSlotKey());
        }
        List<Item> out = new ArrayList<>();
        Set<UUID> placed = new HashSet<>();
        for (ProtocolItemEntity p : active(owner)) {
            PantryItemEntity item = mine.get(p.getPantryItemId());
            if (item != null && p.getSlotKey() != null) {
                placed.add(item.getId());
                out.add(supplement(item, p.getSlotKey(), p.getDose() == null || p.getDose().isBlank() ? item.getDose() : p.getDose(), taken));
            }
        }
        mine.values().stream().filter(i -> !placed.contains(i.getId()))
            .forEach(i -> out.add(supplement(i, null, i.getDose(), taken)));
        return out;
    }

    List<ProtocolItemEntity> active(UUID owner) {
        return protocols.findByCreatedByAndStatusAndDeletedFalse(owner, "active")
            .map(p -> protocolItems.findByProtocolIdAndDeletedFalseOrderByItemOrderAsc(p.getId())).orElse(List.of());
    }

    private static Item supplement(PantryItemEntity item, String slotKey, String dose, Set<String> taken) {
        String said = dose == null || dose.isBlank() ? null : dose;
        String sub = java.util.stream.Stream.of(said, StackSlots.title(slotKey)).filter(Objects::nonNull)
            .collect(Collectors.joining(" · "));
        return new Item(TickActionHandler.SUPPLEMENT, item.getId().toString(), item.getCatalog().getName(),
            sub.isEmpty() ? "Kiegészítő" : sub, slotKey, said, taken.contains(item.getId() + "|" + slotKey));
    }

    private LocalDate monday() {
        return today.today().with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
    }

    /** The lists from the week of {@code from} on, the earliest first. */
    private List<Item> shopping(UUID owner, LocalDate from) {
        LocalDate monday = monday();
        return shopping.lists(owner).stream().filter(l -> !l.getWeekStart().isBefore(from))
            .sorted(java.util.Comparator.comparing(l -> l.getWeekStart()))
            .flatMap(l -> shopping.get(owner, l.getWeekStart()).getItems().stream()
                .filter(i -> !Boolean.TRUE.equals(i.getRemoved()))
                .map(i -> new Item(TickActionHandler.SHOPPING, i.getId().toString(), i.getName(),
                    amount(i, l.getWeekStart().isAfter(monday)), null, null, Boolean.TRUE.equals(i.getChecked())))).toList();
    }

    private static String amount(ShoppingItem i, boolean nextWeek) {
        String list = nextWeek ? "Jövő heti lista" : "Bevásárlólista";
        return i.getAmountText() == null || i.getAmountText().isBlank() ? list : i.getAmountText() + " · " + list;
    }

    @Transactional(readOnly = true)
    public Optional<Instant> doneAt(UUID owner, String habitKey, LocalDate date) {
        return habitDays.findByCreatedByAndHabitDateAndHabitKey(owner, date, habitKey)
            .filter(d -> HabitDayEntity.STATUS_DONE.equals(d.getStatus())).map(HabitDayEntity::getDoneAt);
    }

    @Transactional(readOnly = true)
    public boolean bought(UUID owner, UUID itemId) {
        return shopping(owner, monday().minusWeeks(1)).stream() // ticked on Sunday, taken back on Monday
            .anyMatch(i -> i.id().equals(itemId.toString()) && i.done());
    }
}
