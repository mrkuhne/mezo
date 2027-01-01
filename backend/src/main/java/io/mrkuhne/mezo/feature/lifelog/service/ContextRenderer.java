package io.mrkuhne.mezo.feature.lifelog.service;

import io.mrkuhne.mezo.feature.lifelog.context.ContextProfile;
import io.mrkuhne.mezo.feature.lifelog.context.Detail;
import io.mrkuhne.mezo.feature.lifelog.fact.FactStatus;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.techcore.text.HuText;
import io.mrkuhne.mezo.techcore.text.SafeTruncate;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.EnumMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import java.util.regex.Pattern;
import java.util.stream.Collectors;

/**
 * Puts the facts into words within the profile's length. The day in question comes first, then what is ahead, then the
 * past from the newest. When it is too long, the oldest days lose their details first, then become a count; the day in
 * question never becomes a count.
 */
final class ContextRenderer {

    private static final int NOTE_MAX_CHARS = 1_000;
    private static final int OLDER_NOTE_MAX_CHARS = 120;
    /** Without it a text says "in the evening" of an entry that has no hour. */
    private static final String NO_HOUR =
        "Ahol nem áll óra, ott nem tudni, mikor történt: napszakot és sorrendet ne írj hozzá.";
    private static final Pattern BREAKS = Pattern.compile("[\\s\\p{Cc}\\p{Cf}\\u2028\\u2029]+");

    private final ContextProfile profile;
    private final LocalDate anchorDay;
    private final List<String> standing;
    private final List<String> unavailable;
    private final List<LocalDate> emptyDays;
    private final Map<LocalDate, List<LifeFact>> days;
    private final Map<LocalDate, Shown> shown = new LinkedHashMap<>();

    ContextRenderer(ContextProfile profile, LocalDate anchorDay, List<String> standing, List<LifeFact> facts,
                    List<String> unavailable, List<LocalDate> emptyDays) {
        this.profile = profile;
        this.anchorDay = anchorDay;
        this.standing = standing;
        this.unavailable = unavailable;
        this.emptyDays = emptyDays;
        this.days = facts.stream().collect(Collectors.groupingBy(LifeFact::day, TreeMap::new, Collectors.toList()));
        readingOrder().forEach(day -> shown.put(day, detailOf(day) == Detail.FULL ? Shown.FULL : Shown.HEADLINE));
    }

    /** @param omitted what a day lost to the length, one entry per day */
    record Result(String text, Map<FactType, Integer> included, List<String> omitted) {
    }

    private enum Shown { COUNT, HEADLINE, FULL }

    Result render() {
        List<LocalDate> shrinkOrder = shrinkOrder();
        String text = text();
        for (Step step : steps(shrinkOrder)) {
            if (text.length() <= profile.budgetChars()) {
                break;
            }
            if (shown.get(step.day()).compareTo(step.to()) > 0) {
                shown.put(step.day(), step.to());
                text = text();
            }
        }
        return new Result(text, included(), omitted(shrinkOrder));
    }

    /** One line: the headline, then what belongs to it. */
    static String line(String headline, String detail) {
        return "- " + oneLine(headline) + (detail.isBlank() ? "" : "; " + oneLine(detail));
    }

    private record Step(LocalDate day, Shown to) {
    }

    private List<Step> steps(List<LocalDate> shrinkOrder) {
        List<Step> steps = new ArrayList<>();
        shrinkOrder.forEach(day -> steps.add(new Step(day, Shown.HEADLINE)));
        shrinkOrder.forEach(day -> steps.add(new Step(day, Shown.COUNT)));
        if (days.containsKey(anchorDay)) {
            steps.add(new Step(anchorDay, Shown.HEADLINE));
        }
        return steps;
    }

    private List<LocalDate> readingOrder() {
        List<LocalDate> order = new ArrayList<>(days.keySet().stream().filter(d -> !d.isBefore(anchorDay)).toList());
        order.addAll(days.keySet().stream().filter(d -> d.isBefore(anchorDay)).sorted(Comparator.reverseOrder())
            .toList());
        return order;
    }

    /** The oldest day first, then the ones ahead from the farthest; the day in question is not in it. */
    private List<LocalDate> shrinkOrder() {
        List<LocalDate> order = new ArrayList<>(readingOrder());
        order.remove(anchorDay);
        Collections.reverse(order);
        return order;
    }

    private Detail detailOf(LocalDate day) {
        return profile.detailAt((int) ChronoUnit.DAYS.between(anchorDay, day)).orElse(Detail.HEADLINE);
    }

    private String text() {
        List<String> parts = new ArrayList<>();
        if (!standing.isEmpty()) {
            parts.add("Ami most érvényes:\n" + String.join("\n", standing));
        }
        shown.forEach((day, how) -> parts.add(section(day, how)));
        if (shown.entrySet().stream().filter(s -> s.getValue() != Shown.COUNT)
            .flatMap(s -> days.get(s.getKey()).stream())
            .anyMatch(f -> f.at() == null && f.status() != FactStatus.PLANNED)) {
            parts.add(NO_HOUR);
        }
        if (!emptyDays.isEmpty()) {
            String what = profile.leavesFactsOut() ? "Nincs ide tartozó bejegyzés " : "Nincs bejegyzés ";
            parts.add(what + (emptyDays.size() == 1 ? "erre a napra: " : "ezeken a napokon: ")
                + emptyDays.stream().map(LocalDate::toString).collect(Collectors.joining(", ")) + ".");
        }
        if (!unavailable.isEmpty()) {
            parts.add("Nem elérhető most: " + String.join(", ", unavailable) + ".");
        }
        return String.join("\n\n", parts);
    }

    private String section(LocalDate day, Shown how) {
        String heading = day + ", " + HuText.weekday(day.getDayOfWeek().getValue() - 1) + ":";
        if (how == Shown.COUNT) {
            return heading + " " + counted(day);
        }
        return heading + "\n" + days.get(day).stream().map(f -> how == Shown.FULL ? full(f) : headline(f))
            .collect(Collectors.joining("\n"));
    }

    private String counted(LocalDate day) {
        Map<FactType, Integer> counts = new EnumMap<>(FactType.class);
        days.get(day).forEach(f -> counts.merge(f.type(), 1, Integer::sum));
        return counts.entrySet().stream().map(c -> "+" + c.getValue() + " " + c.getKey().label())
            .collect(Collectors.joining(", "));
    }

    private static String headline(LifeFact fact) {
        return line(timed(fact), ownWords(fact, OLDER_NOTE_MAX_CHARS));
    }

    private static String full(LifeFact fact) {
        List<String> more = new ArrayList<>();
        more.add(fact.detail());
        fact.measures().forEach((measure, value) -> {
            if (measure.derived()) {
                more.add(workedOut(measure, value));
            }
        });
        more.add(ownWords(fact, NOTE_MAX_CHARS));
        more.removeIf(String::isEmpty);
        return line(timed(fact), String.join("; ", more));
    }

    private static String timed(LifeFact fact) {
        return (fact.at() == null ? "" : fact.at() + " ") + fact.headline();
    }

    private static String workedOut(Measure measure, double value) {
        return switch (measure) {
            case KCAL_ESTIMATE -> "becsült " + HuText.num(value, 0) + " kcal";
            case MEAL_SCORE -> "az app pontszáma: " + HuText.num(value, 0);
            default -> HuText.num(value, 1) + " " + measure.unit();
        };
    }

    /** The owner's words, on one line and unable to close their own quotation; empty when there are none. */
    private static String ownWords(LifeFact fact, int maxChars) {
        if (fact.note().isEmpty()) {
            return "";
        }
        String words = oneLine(fact.note()).replace('”', '’');
        return "saját szavaival: „" + (words.length() <= maxChars ? words : SafeTruncate.truncate(words, maxChars) + "…") + "”";
    }

    private static String oneLine(String text) {
        return BREAKS.matcher(text).replaceAll(" ").strip();
    }

    private Map<FactType, Integer> included() {
        Map<FactType, Integer> included = new EnumMap<>(FactType.class);
        shown.forEach((day, how) -> {
            if (how != Shown.COUNT) {
                days.get(day).forEach(f -> included.merge(f.type(), 1, Integer::sum));
            }
        });
        return included;
    }

    private List<String> omitted(List<LocalDate> shrinkOrder) {
        List<String> omitted = new ArrayList<>();
        List<LocalDate> order = new ArrayList<>(shrinkOrder);
        if (days.containsKey(anchorDay)) {
            order.add(anchorDay);
        }
        for (LocalDate day : order) {
            if (shown.get(day) == Shown.COUNT) {
                omitted.add(day + ": " + counted(day));
            } else if (shown.get(day) == Shown.HEADLINE && detailOf(day) == Detail.FULL) {
                omitted.add(day + ": csak röviden");
            }
        }
        return omitted;
    }
}
