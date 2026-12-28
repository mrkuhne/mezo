package io.mrkuhne.mezo.feature.companion.context;

import io.mrkuhne.mezo.feature.companion.tools.ToolText;
import java.time.DateTimeException;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.Month;
import java.time.YearMonth;
import java.time.temporal.TemporalAdjusters;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.function.BiFunction;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Atlas 4.2 (mezo-r36n9.485.13): the period a question names, resolved in code from the owner's today (HU + EN, no
 * model call). A wrong period would hide the right memory, so a phrase is explicit only when it can hardly mean
 * anything else: what is also used for the present or the future („ma”, „kedden”, „márciusban”, „két hete”) needs a
 * past-tense word in the sentence, and a starting point („tegnap óta”, "since March") is only ever a hint. Future
 * phrases name no memories at all. Weeks start on Monday.
 */
public final class RelativeDates {

    /** How far back „mostanában” / "lately" reaches. */
    static final int RECENT_DAYS = 30;
    /** „a napokban” / "the other day". */
    static final int THESE_DAYS = 14;

    private static final Map<String, Integer> NUMBERS = Map.ofEntries(Map.entry("egy", 1), Map.entry("ket", 2),
            Map.entry("ketto", 2), Map.entry("harom", 3), Map.entry("negy", 4), Map.entry("ot", 5),
            Map.entry("hat", 6), Map.entry("het", 7), Map.entry("nyolc", 8), Map.entry("kilenc", 9),
            Map.entry("tiz", 10), Map.entry("a", 1), Map.entry("an", 1), Map.entry("one", 1), Map.entry("two", 2),
            Map.entry("three", 3), Map.entry("four", 4), Map.entry("five", 5), Map.entry("six", 6),
            Map.entry("seven", 7), Map.entry("eight", 8), Map.entry("nine", 9), Map.entry("ten", 10));
    private static final String HU_NUM = "(\\d{1,3}|egy|ketto|ket|harom|negy|ot|hat|het|nyolc|kilenc|tiz)";
    private static final String EN_NUM = "(\\d{1,3}|an|a|one|two|three|four|five|six|seven|eight|nine|ten)";

    private static final List<String> HU_MONTHS = List.of("januar", "februar", "marcius", "aprilis", "majus", "junius",
            "julius", "augusztus", "szeptember", "oktober", "november", "december");
    private static final List<String> EN_MONTHS = List.of("january", "february", "march", "april", "may", "june",
            "july", "august", "september", "october", "november", "december");
    private static final String HU_MONTH = "(" + String.join("|", HU_MONTHS) + ")";
    private static final String EN_MONTH = "(" + String.join("|", EN_MONTHS) + ")";

    private static final List<String> HU_DAYS =
            List.of("hetfo", "kedd", "szerda", "csutortok", "pentek", "szombat", "vasarnap");
    private static final List<String> EN_DAYS =
            List.of("monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday");
    private static final String HU_DAY = "(hetfo|kedd|szerda|csutortok|pentek|szombat|vasarnap)";
    private static final String EN_DAY = "(monday|tuesday|wednesday|thursday|friday|saturday|sunday)";

    /** The sentence is about something that already happened. */
    private static final Pattern PAST = Pattern.compile("\\b(volt|volta\\w*|voltunk|tortent\\w*|ment|jott|lett|evett|ivott"
            + "|(?!(?:szeretem|ertem|szeretnek|tetem|hitem|esetek|veletek|hozzatok|mellettem|mellettunk|elottem|kozottunk"
            + "|miattam|alattam|felettem|helyettem|mutatunk|tartunk|futunk|latunk|jutunk|alkotunk|szeretunk|ismertetem"
            + "|szoktam|szoktal|szoktunk|szoktatok|testek|receptek|tesztek|szintek|projektek|koncertek|kertek|altal|asztal"
            + "|system|mental|dental|portal|postal)\\b)"
            // the mark is „-tt-” after a vowel, so „étel”, „ital”, „hotel”, „hivatal” are no verbs
            + "\\w*[b-df-hj-np-tv-z]t(?:am|em|al|el|unk|uk|ek|ak|atok|etek)"
            + "|did|was|were|had|ate|slept|said|told|went|ran|drank|felt|wrote"
            + "|(?!(?:tired|stressed|speed|bored|scared|worried|relaxed|injured|exhausted|interested|supposed|hundred"
            + "|indeed|exceed|proceed|advanced|recommended|needed|based|balanced|limited|combined|mixed|fried|baked"
            + "|smoked|grilled|married|need|breed)\\b)\\w{3,}ed)\\b");
    /** He asks what to do now: the period he names tells about his state, it does not bound what matters. */
    private static final Pattern ADVICE = Pattern.compile("\\b(?:should|shall|can|could|may|must) (?:i|we)\\b"
            + "|\\bwhat to\\b|\\b(?:johet|mehet|erdemes|kell|kellene|kene)\\b|\\b\\w{1,}hetek\\b"
            + "|\\b(?:mit|mennyit|hogyan|hogy|mikor|melyik\\w*|milyen|mire|mibol|hova)\\b.*"
            + "\\b\\w*(?:j|zz|ddz|gy|ssz|ss|nny)(?:ak|ek|am|em|unk)\\b");

    private static final String FUTURE_BEFORE = "(?<!jovo )(?<!kovetkezo )(?<!next )(?<!minden )(?<!every )(?<!each )";

    private RelativeDates() {
    }

    private record Rule(Pattern pattern, boolean needsPast, BiFunction<Matcher, LocalDate, DateWindow> at) {
    }

    private static final List<Rule> RULES = rules();

    /** Whether the sentence speaks about the past (a past-tense word). */
    static boolean pastTense(String question) {
        return PAST.matcher(ToolText.fold(question)).find();
    }

    /** The period the question names; empty when it names none, or only a future one. */
    public static Optional<DateWindow> find(String question, LocalDate today) {
        if (question == null || question.isBlank() || today == null) {
            return Optional.empty();
        }
        StringBuilder text = new StringBuilder(ToolText.fold(question));
        boolean past = PAST.matcher(text).find();
        boolean advice = ADVICE.matcher(text).find();
        DateWindow found = null;
        for (Rule rule : RULES) {
            Matcher matcher = rule.pattern().matcher(text);
            while (matcher.find()) {
                DateWindow window = resolve(rule, matcher, today);
                String after = text.substring(matcher.end());
                String before = text.substring(0, matcher.start());
                blank(text, matcher.start(), matcher.end());
                matcher.reset(text);
                if (window == null || window.from().isAfter(today)) {
                    continue;
                }
                boolean since = after.matches("(?s)[\\w-]{0,4} ota\\b.*") || before.matches("(?s).*\\bsince (the )?$")
                        || after.matches("(?s)-?(tol|tol kezdve)\\b.*");
                DateWindow bounded = new DateWindow(window.from(),
                        since || window.to().isAfter(today) ? today : window.to(),
                        window.explicit() && !since && !advice && (past || !rule.needsPast()));
                found = found == null ? bounded : found.and(bounded);
            }
        }
        return Optional.ofNullable(found);
    }

    private static DateWindow resolve(Rule rule, Matcher matcher, LocalDate today) {
        try {
            return rule.at().apply(matcher, today);
        } catch (DateTimeException | IllegalArgumentException e) {
            return null; // date-shaped, but no such day
        }
    }

    /** A phrase is read once: the more specific rules come first and take their words with them. */
    private static void blank(StringBuilder text, int from, int to) {
        for (int i = from; i < to; i++) {
            text.setCharAt(i, '#');
        }
    }

    private static List<Rule> rules() {
        List<Rule> rules = new ArrayList<>();
        // whole dates
        always(rules, "(?<!\\d)(\\d{4})-(\\d{2})-(\\d{2})(?!\\d)", (m, t) -> day(date(m, 1, 2, 3)));
        always(rules, "(?<!\\d)(\\d{4})\\. ?(\\d{1,2})\\. ?(\\d{1,2})\\.?(?!\\d)", (m, t) -> day(date(m, 1, 2, 3)));
        always(rules, "\\b(\\d{4})\\.? " + HU_MONTH + " (\\d{1,2})(?!\\d)",
                (m, t) -> day(LocalDate.of(number(m.group(1)), huMonth(m.group(2)), number(m.group(3)))));
        always(rules, "\\b" + EN_MONTH + " (\\d{1,2})(?:st|nd|rd|th)?,? (\\d{4})\\b",
                (m, t) -> day(LocalDate.of(number(m.group(3)), enMonth(m.group(1)), number(m.group(2)))));
        // a day without its year: the last one; a day still ahead this year is a plan unless the sentence is past
        past(rules, "\\b" + HU_MONTH + " (\\d{1,2})(?!\\d)",
                (m, t) -> day(lastDay(huMonth(m.group(1)), number(m.group(2)), t)));
        past(rules, "\\b" + EN_MONTH + " (\\d{1,2})(?:st|nd|rd|th)?\\b(?!:)",
                (m, t) -> day(lastDay(enMonth(m.group(1)), number(m.group(2)), t)));
        past(rules, "\\b(\\d{1,2})(?:st|nd|rd|th)? (?:of )?" + EN_MONTH + "\\b",
                (m, t) -> day(lastDay(enMonth(m.group(2)), number(m.group(1)), t)));
        always(rules, "(?<![\\d.])(1[0-2]|0?[1-9])\\. ?(3[01]|[12]\\d|0?[1-9])(?:\\.(?!\\d)|(?=-(?:an|en|i|ai|ei|jan|jen)\\b))",
                (m, t) -> day(lastDay(Month.of(number(m.group(1))), number(m.group(2)), t)));
        // a month or a season of a named year
        always(rules, "\\b(\\d{4})\\.? " + HU_MONTH + "\\w*",
                (m, t) -> month(YearMonth.of(number(m.group(1)), huMonth(m.group(2)))));
        always(rules, "\\b" + EN_MONTH + " (?:of )?(\\d{4})\\b",
                (m, t) -> month(YearMonth.of(number(m.group(2)), enMonth(m.group(1)))));
        always(rules, "\\btavaly " + HU_MONTH + "(?:ban|ben|i)?\\b",
                (m, t) -> month(YearMonth.of(t.getYear() - 1, huMonth(m.group(1)))));
        always(rules, "\\btavaly (tavasszal|nyaron|osszel|telen)\\b", (m, t) -> season(m.group(1), t.getYear() - 1));
        always(rules, "\\b(?:mult|elozo) (tavasszal|nyaron|osszel|telen)\\b|\\blast (spring|summer|fall|autumn|winter)\\b",
                (m, t) -> seasonBefore(first(m), t));
        // days
        always(rules, "\\btegnapelott(?:i|rol)?\\b|\\bthe day before yesterday\\b", (m, t) -> day(t.minusDays(2)));
        always(rules, "\\btegnap (?:ejjel|ejszaka)\\b|\\blast night\\b", (m, t) -> new DateWindow(t.minusDays(1), t, true));
        always(rules, "\\btegnap(?:i|rol|it)?\\b|\\byesterday\\b", (m, t) -> day(t.minusDays(1)));
        // N units back, as a length: the whole stretch
        always(rules, "\\b(?:elmult|utobbi|utolso) " + HU_NUM + " (nap|het|honap|ev)\\w*",
                (m, t) -> new DateWindow(back(t, number(m.group(1)), m.group(2)), t, true));
        always(rules, "\\b(?:last|past|previous) " + EN_NUM + " (day|week|month|year)s?\\b",
                (m, t) -> new DateWindow(back(t, number(m.group(1)), m.group(2)), t, true));
        // N units back, as a point; „két hete fáj” is a length up to today, and needs no past word to be a hint
        always(rules, "\\b" + HU_NUM + " (nap|het|honap|ev)(?:pal|tel|vel) ezelott\\w*",
                (m, t) -> around(back(t, number(m.group(1)), m.group(2)), m.group(2)));
        always(rules, "\\b" + EN_NUM + " (day|week|month|year)s? ago\\b",
                (m, t) -> around(back(t, number(m.group(1)), m.group(2)), m.group(2)));
        past(rules, "\\b" + HU_NUM + " (nap|het|honap|ev)(?:ja|e)\\b",
                (m, t) -> around(back(t, number(m.group(1)), m.group(2)), m.group(2)));
        // weeks
        always(rules, "\\b(?:mult|elozo) hetvege\\w*|\\blast weekend\\b", (m, t) -> weekendBefore(t));
        always(rules, "\\b(?:mult|elozo) het(?:en|i|rol|et|ben)?\\b|\\blast week\\b", (m, t) -> {
            LocalDate monday = monday(t).minusWeeks(1);
            return new DateWindow(monday, monday.plusDays(6), true);
        });
        always(rules, "\\b(?:elmult|utobbi) (?:egy )?het\\w*|\\b(?:the )?past week\\b",
                (m, t) -> new DateWindow(t.minusWeeks(1), t, true));
        past(rules, "\\b(?:ezen a|e|a) het(?:en|i)\\b|\\bthis week\\b", (m, t) -> new DateWindow(monday(t), t, true));
        past(rules, "(?<!jovo )(?<!kovetkezo )(?<!minden )\\bhetvegen\\b|\\b(?:on|over|at|during) the weekend\\b|\\bthis weekend\\b",
                (m, t) -> lastWeekend(t));
        // „múlt kedden” is last week's Tuesday for one, the latest Tuesday for the other: both
        always(rules, "\\b(?:mult|elozo) (?:heten )?" + HU_DAY + "(?:n|en|on|i)?\\b|\\blast " + EN_DAY + "\\b", (m, t) -> {
            LocalDate latest = lastWeekday(first(m), t);
            LocalDate ofLastWeek = monday(t).minusWeeks(1).with(TemporalAdjusters.nextOrSame(latest.getDayOfWeek()));
            return new DateWindow(ofLastWeek.isBefore(latest) ? ofLastWeek : latest, latest, true);
        });
        past(rules, FUTURE_BEFORE + "\\b" + HU_DAY + "(?:n|en|on|i)\\b|" + FUTURE_BEFORE + "\\bvasarnap\\b|\\bon "
                + EN_DAY + "\\b", (m, t) -> day(lastWeekday(first(m) == null ? "vasarnap" : first(m), t)));
        // months; „múlt decemberben” said in December is last year's
        always(rules, "\\b(?:mult|elozo) " + HU_MONTH + "(?:ban|ben|i)?\\b|\\blast " + EN_MONTH + "\\b", (m, t) -> {
            Month named = m.group(1) != null ? huMonth(m.group(1)) : enMonth(m.group(2));
            YearMonth latest = lastMonth(named, t);
            return month(latest.equals(YearMonth.from(t)) ? latest.minusYears(1) : latest);
        });
        always(rules, "\\b(?:mult|elozo) honap\\w*|\\blast month\\b", (m, t) -> month(YearMonth.from(t).minusMonths(1)));
        always(rules, "\\b(?:elmult|utobbi) (?:egy )?honap\\w*|\\b(?:the )?past month\\b",
                (m, t) -> new DateWindow(t.minusMonths(1), t, true));
        past(rules, "\\b(?:ebben a|e) honap(?:ban)?\\b|\\bthis month\\b", (m, t) -> month(YearMonth.from(t)));
        past(rules, FUTURE_BEFORE + "\\b" + HU_MONTH + "(?:ban|ben|i|rol)?\\b",
                (m, t) -> month(lastMonth(huMonth(m.group(1)), t)));
        past(rules, "\\b(?:in|during|since|of) " + EN_MONTH + "\\b",
                (m, t) -> month(lastMonth(enMonth(m.group(1)), t)));
        // seasons and years
        past(rules, "(?<!jovo )(?<!kovetkezo )(?<!minden )\\b(tavasszal|nyaron|osszel|telen)\\b"
                + "|\\b(?:in the|this) (spring|summer|fall|autumn|winter)\\b", (m, t) -> lastSeason(first(m), t));
        always(rules, "\\btavalyelott\\w*|\\bthe year before last\\b", (m, t) -> year(t.getYear() - 2));
        always(rules, "\\btavaly(?:i|rol)?\\b|\\b(?:mult|elozo) ev(?:ben|i)?\\b|\\blast year\\b",
                (m, t) -> year(t.getYear() - 1));
        always(rules, "\\b(?:elmult|utobbi) (?:egy )?ev\\w*|\\b(?:the )?past year\\b",
                (m, t) -> new DateWindow(t.minusYears(1), t, true));
        past(rules, "\\biden\\b|\\bebben az evben\\b|\\bthis year\\b", (m, t) -> year(t.getYear()));
        // "in 2000 kcal" is no year: the sentence ends after it, or speaks about the past
        always(rules, "\\b(20\\d{2})-?(?:ben|ban)\\b|\\bin (20\\d{2})(?=\\s*(?:[?.!,;:)]|$))",
                (m, t) -> year(number(first(m))));
        past(rules, "\\bin (20\\d{2})\\b(?! ?(?:k?cal|kilo|gram|g\\b|mg|ml|step|meter|metre|m\\b|km|word|second|minute))",
                (m, t) -> year(number(m.group(1))));
        // today: "what should I eat today" is only a hint
        past(rules, "\\bma\\b|\\bmai\\b|\\btoday\\b", (m, t) -> day(t));
        // hints
        hint(rules, "\\bmostanaban\\b|\\bmostanság\\b|\\bnemreg\\w*|\\b(?:elmult|utobbi) ido\\w*|\\blately\\b|\\brecently\\b",
                RECENT_DAYS);
        hint(rules, "\\ba napokban\\b|\\b(?:elmult|utobbi) napok\\w*|\\bthe other day\\b|\\bthese days\\b"
                + "|\\b(?:last|past) (?:few|couple of) days\\b", THESE_DAYS);
        hint(rules, "\\b(?:elmult|utobbi) hetek\\w*|\\b(?:last|past) (?:few|couple of) weeks\\b", RECENT_DAYS);
        hint(rules, "\\b(?:elmult|utobbi) honapok\\w*|\\b(?:last|past) (?:few|couple of) months\\b", 120);
        return List.copyOf(rules);
    }

    private static void always(List<Rule> rules, String regex,
            BiFunction<Matcher, LocalDate, DateWindow> at) {
        rules.add(new Rule(Pattern.compile(regex), false, at));
    }

    private static void past(List<Rule> rules, String regex,
            BiFunction<Matcher, LocalDate, DateWindow> at) {
        rules.add(new Rule(Pattern.compile(regex), true, at));
    }

    private static void hint(List<Rule> rules, String regex, int days) {
        rules.add(new Rule(Pattern.compile(regex), false, (m, t) -> new DateWindow(t.minusDays(days), t, false)));
    }

    private static String first(Matcher matcher) {
        for (int i = 1; i <= matcher.groupCount(); i++) {
            if (matcher.group(i) != null) {
                return matcher.group(i);
            }
        }
        return null;
    }

    private static int number(String word) {
        Integer named = NUMBERS.get(word);
        return named != null ? named : Integer.parseInt(word);
    }

    private static Month huMonth(String name) {
        return Month.of(HU_MONTHS.indexOf(name) + 1);
    }

    private static Month enMonth(String name) {
        return Month.of(EN_MONTHS.indexOf(name) + 1);
    }

    private static LocalDate date(Matcher matcher, int year, int month, int day) {
        return LocalDate.of(number(matcher.group(year)), number(matcher.group(month)), number(matcher.group(day)));
    }

    private static DateWindow day(LocalDate date) {
        return new DateWindow(date, date, true);
    }

    private static DateWindow month(YearMonth month) {
        return new DateWindow(month.atDay(1), month.atEndOfMonth(), true);
    }

    private static DateWindow year(int year) {
        return new DateWindow(LocalDate.of(year, 1, 1), LocalDate.of(year, 12, 31), true);
    }

    private static LocalDate monday(LocalDate date) {
        return date.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
    }

    /** The last such day of the year; 29 February finds the last leap year. */
    private static LocalDate lastDay(Month month, int day, LocalDate today) {
        for (int year = today.getYear(); year > today.getYear() - 9; year--) {
            if (day <= YearMonth.of(year, month).lengthOfMonth()) {
                LocalDate date = LocalDate.of(year, month, day);
                if (!date.isAfter(today)) {
                    return date;
                }
            }
        }
        throw new DateTimeException("no such day");
    }

    /** The month that is running counts as the last one. */
    private static YearMonth lastMonth(Month month, LocalDate today) {
        YearMonth thisYear = YearMonth.of(today.getYear(), month);
        return thisYear.isAfter(YearMonth.from(today)) ? thisYear.minusYears(1) : thisYear;
    }

    /** „kedden” said on a Tuesday is last week's: today is called today. */
    private static LocalDate lastWeekday(String name, LocalDate today) {
        int index = HU_DAYS.contains(name) ? HU_DAYS.indexOf(name) : EN_DAYS.indexOf(name);
        return today.with(TemporalAdjusters.previous(DayOfWeek.of(index + 1)));
    }

    /** The weekend that is running, or the one before. */
    private static DateWindow lastWeekend(LocalDate today) {
        LocalDate saturday = today.with(TemporalAdjusters.previousOrSame(DayOfWeek.SATURDAY));
        return new DateWindow(saturday, saturday.plusDays(1), true);
    }

    /** „múlt hétvégén”: asked on a Saturday or Sunday it is the weekend before the running one. */
    private static DateWindow weekendBefore(LocalDate today) {
        return lastWeekend(today.getDayOfWeek().getValue() >= DayOfWeek.SATURDAY.getValue() ? today.minusWeeks(1) : today);
    }

    private static DateWindow season(String name, int year) {
        int first = switch (name) {
            case "tavasszal", "spring" -> 3;
            case "nyaron", "summer" -> 6;
            case "osszel", "fall", "autumn" -> 9;
            default -> 12;
        };
        YearMonth start = YearMonth.of(year, first);
        return new DateWindow(start.atDay(1), start.plusMonths(2).atEndOfMonth(), true);
    }

    /** The season that is running, or the one before. */
    private static DateWindow lastSeason(String name, LocalDate today) {
        DateWindow thisYear = season(name, today.getYear());
        return thisYear.from().isAfter(today) ? season(name, today.getYear() - 1) : thisYear;
    }

    /** „múlt télen”, "last winter": a season that is still running is not the last one. */
    private static DateWindow seasonBefore(String name, LocalDate today) {
        DateWindow latest = lastSeason(name, today);
        return latest.to().isBefore(today) ? latest : season(name, latest.from().getYear() - 1);
    }

    private static LocalDate back(LocalDate today, int count, String unit) {
        return switch (unit) {
            case "nap", "day" -> today.minusDays(count);
            case "het", "week" -> today.minusWeeks(count);
            case "honap", "month" -> today.minusMonths(count);
            default -> today.minusYears(count);
        };
    }

    /** „három hete” is never meant to the day: the wider the unit, the wider the reach. */
    private static DateWindow around(LocalDate date, String unit) {
        int reach = switch (unit) {
            case "nap", "day" -> 0;
            case "het", "week" -> 3;
            case "honap", "month" -> 15;
            default -> 90;
        };
        return new DateWindow(date.minusDays(reach), date.plusDays(reach), true);
    }
}
