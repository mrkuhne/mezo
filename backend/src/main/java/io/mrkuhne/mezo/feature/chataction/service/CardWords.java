package io.mrkuhne.mezo.feature.chataction.service;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;

/** Days, numbers and old-to-new rows as a card writes them. */
final class CardWords {

    private static final List<String> MONTHS = List.of("január", "február", "március", "április", "május", "június", "július",
        "augusztus", "szeptember", "október", "november", "december");
    static final Map<String, String> MEAL = Map.of("breakfast", "Reggeli", "lunch", "Ebéd", "dinner", "Vacsora",
        "snack", "Nasi", "drink", "Ital");

    private CardWords() {
    }

    static String day(LocalDate d) {
        return MONTHS.get(d.getMonthValue() - 1) + " " + d.getDayOfMonth() + ".";
    }

    /** „82,4", „3": at most two decimals, none that says nothing. */
    static String number(BigDecimal v) {
        return v.setScale(2, RoundingMode.HALF_UP).stripTrailingZeros().toPlainString().replace('.', ',');
    }

    static Map<String, Object> change(String label, String from, String to) {
        return ActionPayload.of("label", label, "from", from == null || from.isBlank() ? "nincs" : from,
            "to", to == null || to.isBlank() ? "nincs" : to);
    }

    /** „Idő: 08:00 → 07:30, …" for the prompt's block. */
    static String changes(Map<String, Object> payload) {
        return new ActionPayload(payload).list("rows").stream().map(r -> r.get("label") + ": " + r.get("from") + " → " + r.get("to"))
            .collect(java.util.stream.Collectors.joining(", "));
    }
}
