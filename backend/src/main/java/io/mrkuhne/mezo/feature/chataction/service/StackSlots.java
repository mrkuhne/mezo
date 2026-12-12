package io.mrkuhne.mezo.feature.chataction.service;

import io.mrkuhne.mezo.feature.fuel.entity.StackZone;
import java.time.LocalTime;
import java.util.Arrays;
import java.util.List;
import java.util.Map;

/** The supplement dayparts as a card names them, with the hour they usually fall on. */
final class StackSlots {

    private record Slot(String title, int hour) {
    }

    private static final Map<StackZone, Slot> SLOTS = Map.of(
        StackZone.WAKE, new Slot("Ébredéskor", 7), StackZone.BREAKFAST, new Slot("Reggeli mellé", 8),
        StackZone.PRE_WORKOUT, new Slot("Edzés előtt", 16), StackZone.POST_WORKOUT, new Slot("Edzés után", 18),
        StackZone.LUNCH, new Slot("Ebéd mellé", 13), StackZone.DINNER, new Slot("Vacsora mellé", 19),
        StackZone.EVENING, new Slot("Este", 20), StackZone.BEDTIME, new Slot("Lefekvés előtt", 22));

    private StackSlots() {
    }

    /** {@code null} for an unknown or missing key. */
    static StackZone zone(String key) {
        return Arrays.stream(StackZone.values()).filter(z -> z.key().equals(key)).findFirst().orElse(null);
    }

    static String title(String key) {
        StackZone zone = zone(key);
        return zone == null ? null : SLOTS.get(zone).title();
    }

    static LocalTime hour(String key) {
        StackZone zone = zone(key);
        return zone == null ? LocalTime.NOON : LocalTime.of(SLOTS.get(zone).hour(), 0);
    }

    /** The dayparts in the day's order, for the card's chooser. */
    static List<Map<String, Object>> choices() {
        return Arrays.stream(StackZone.values()).map(z -> ActionPayload.of("key", z.key(), "title", title(z.key()))).toList();
    }
}
