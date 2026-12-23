package io.mrkuhne.mezo.feature.companion.tools;

import io.mrkuhne.mezo.feature.companion.service.SensitivityGate;
import io.mrkuhne.mezo.feature.companion.service.OpenAreas;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryFence;
import io.mrkuhne.mezo.feature.companion.service.history.FactHistoryService;
import io.mrkuhne.mezo.feature.companion.service.history.FactHistoryService.FactPast;
import io.mrkuhne.mezo.feature.companion.service.history.FactHistoryService.Version;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.Arrays;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * Atlas 3.3 (mezo-r36n9.485.11, switch {@code change-history}): the model's read of what a fact said before. The
 * registry offers it only while the switch is on, so the planner's tool catalogue is unchanged when it is off.
 * Identity comes from the {@link ToolContext}, never from an argument. Every line it returns is dated and labelled —
 * „Most” for the present wording, „korábban” for an earlier one, „Már nem érvényes” for a fact that ended — and the
 * whole answer is fenced as data: an earlier value must never be told as true now. A fact the owner switched off
 * („Most ne használd”) is not returned, a forgotten one cannot be (its rows and revisions are gone).
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class FactHistoryTools {

    public static final String TOOL_NAME = "read_fact_history";
    public static final String HEADER = "[Tények korábbi változatai]";
    /** Facts returned per call (those that match best, then the most recently changed). */
    static final int MAX_FACTS = 6;

    static final Map<String, String> HOW_HU = Map.of(
            "replaced", "újabb váltotta",
            "corrected", "javítás előtti megfogalmazás",
            "refined", "pontosítás előtti megfogalmazás",
            "edited", "átírás előtti megfogalmazás",
            "merged", "összevonva ezzel",
            "closed", "a felhasználó lezárta",
            "expired", "lejárt");

    /** Words that say "the past" rather than name a topic — they must not decide which fact matches. */
    private static final Set<String> NOISE = Set.of("korábban", "korabban", "régen", "regen", "előtte", "elotte",
            "volt", "voltak", "most", "mikor", "hogy", "régebben", "regebben", "azelőtt", "azelott", "változott",
            "valtozott", "before", "earlier", "previously", "used", "what", "was", "were", "when", "did", "the",
            "changed", "history");

    private final FactHistoryService history;
    private final MemoryFence memoryFence;
    private final SensitivityGate gate;
    private final io.mrkuhne.mezo.feature.companion.service.OwnerToday ownerToday;

    @Tool(name = TOOL_NAME, description = "A felhasználóról tudott tények KORÁBBI változatai: mi volt előtte, "
            + "meddig állt, és hogyan változott (újabb váltotta, javítás, pontosítás, átírás, lezárta, lejárt). "
            + "Használd, amikor a kérdés a múltra vagy a változásra vonatkozik („mi volt korábban…”, „régen…”, "
            + "„mióta…”, „mikor változott…”). A „korábban” és a „Már nem érvényes” sorok múltbeli állapotok: "
            + "soha ne mondd őket jelenleg igaznak; ami most igaz, az a „Most” sor. query nélkül a legutóbbi "
            + "változások. Ez csak olvasás.")
    public String readFactHistory(
            @ToolParam(required = false, description = "Téma vagy szó a tényből (pl. cél, munkahely); üres: a legutóbbi változások")
            String query,
            @ToolParam(required = false, description = "Egy tény UUID-ja, ha pontosan azt kéred")
            String factId,
            ToolContext context) {
        UUID user = ToolContexts.userId(context);
        OpenAreas areas = gate.forTool(context, query); // Atlas 4.2
        List<FactPast> pasts = history.pasts(user).stream()
                .filter(p -> p.fact().isIncludeInPrompt())
                .filter(p -> areas.allows(p.fact()))
                .map(p -> areas.all() ? p : allowed(p, areas))
                .toList();
        if (factId != null && !factId.isBlank()) {
            pasts = pasts.stream().filter(p -> p.fact().getId().toString().equalsIgnoreCase(factId.trim())).toList();
        }
        if (pasts.isEmpty()) {
            return ToolText.NO_DATA;
        }
        List<String> stems = stems(query);
        Comparator<FactPast> newestChange = Comparator.comparing(FactHistoryTools::lastChange,
                Comparator.nullsLast(Comparator.reverseOrder()));
        List<FactPast> matching = stems.isEmpty() ? List.of() : pasts.stream()
                .filter(p -> score(p, stems) > 0)
                .sorted(Comparator.comparingInt((FactPast p) -> -score(p, stems)).thenComparing(newestChange))
                .toList();
        boolean exact = !matching.isEmpty();
        List<FactPast> shown = (exact ? matching : pasts.stream().sorted(newestChange).toList())
                .stream().limit(MAX_FACTS).toList();
        StringBuilder out = new StringBuilder(HEADER).append('\n');
        if (!stems.isEmpty() && !exact) {
            out.append("(A keresett szóra nincs pontos találat — a legutóbbi változások:)\n");
        }
        LocalDate today = ownerToday.today();
        shown.forEach(p -> render(out, p, today));
        return memoryFence.wrap("Tények története", out.toString());
    }

    /** The fact with the earlier versions an open area holds: a version has no label, its own words decide. */
    private static FactPast allowed(FactPast past, OpenAreas areas) {
        var kept = past.history().earlier().stream().filter(v -> areas.allows(null, v.text())).toList();
        return new FactPast(past.fact(), past.history().withEarlier(kept));
    }

    static void render(StringBuilder out, FactPast past, LocalDate today) {
        KnowledgeFactEntity fact = past.fact();
        if (past.history().ended()) {
            out.append("- Már nem érvényes (").append(span(fact.getValidFrom(), fact.getValidTo())).append(", ")
                    .append(HOW_HU.get(past.history().endedHow())).append("): ").append(oneLine(fact.getFactText()))
                    .append('\n');
        } else if (fact.getValidFrom() != null && fact.getValidFrom().isAfter(today)) {
            // not true yet (CurrentFactRule): „Most" would state it as the present
            out.append("- Még nem érvényes (").append(fact.getValidFrom()).append(" naptól): ")
                    .append(oneLine(fact.getFactText())).append('\n');
        } else {
            out.append("- Most: ").append(oneLine(fact.getFactText()));
            if (fact.getValidFrom() != null) {
                out.append(" (").append(fact.getValidFrom()).append(" óta)");
            }
            out.append('\n');
        }
        for (Version version : past.history().earlier()) {
            out.append("  · korábban (").append(span(version.from(), version.until())).append(", ")
                    .append(HOW_HU.getOrDefault(version.how(), "megváltozott")).append("): ")
                    .append(oneLine(version.text())).append('\n');
        }
    }

    /** A wording on one line: a line break inside a fact must not start a line that reads as another label. */
    static String oneLine(String text) {
        return text == null ? "" : text.replaceAll("\\s+", " ").strip();
    }

    private static String span(LocalDate from, LocalDate until) {
        if (from != null && until != null) {
            return from + " – " + until;
        }
        return until != null ? until + "-ig" : from != null ? from + " óta, a vége ismeretlen" : "dátum ismeretlen";
    }

    /** The day of the newest change in a fact's past (its own end, or its newest earlier version). */
    private static LocalDate lastChange(FactPast past) {
        LocalDate newest = past.history().ended() ? past.fact().getValidTo() : null;
        for (Version version : past.history().earlier()) {
            if (version.until() != null && (newest == null || version.until().isAfter(newest))) {
                newest = version.until();
            }
        }
        return newest;
    }

    private static int score(FactPast past, List<String> stems) {
        StringBuilder all = new StringBuilder(past.fact().getFactText());
        past.history().earlier().forEach(v -> all.append('\n').append(v.text()));
        String text = all.toString().toLowerCase(Locale.ROOT);
        return (int) stems.stream().filter(text::contains).count();
    }

    /** The topic words of a query as short stems (Hungarian inflects at the end of the word: „célom” is „cél”). */
    static List<String> stems(String query) {
        if (query == null || query.isBlank()) {
            return List.of();
        }
        return Arrays.stream(query.toLowerCase(Locale.ROOT).split("[^\\p{L}\\p{Nd}]+"))
                .filter(w -> w.length() >= 3 && !NOISE.contains(w))
                .map(w -> w.substring(0, w.length() <= 3 ? w.length() : w.length() <= 5 ? 3 : w.length() <= 8 ? 4 : 5))
                .distinct().toList();
    }
}
