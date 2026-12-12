package io.mrkuhne.mezo.feature.atlas.experiment.service;

import io.mrkuhne.mezo.feature.atlas.experiment.config.ExperimentProperties;
import io.mrkuhne.mezo.feature.companion.service.MetricDomain;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.feature.train.service.RecoveryPeriodService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * The safety screen of a personal experiment (mezo-r36n9.420): code, not prompt text. A draft is refused when its text
 * or parameters fall into a forbidden class (medication or supplement dosing, long fasting, very low intake, rapid
 * weight change, sleep restriction, a training jump, substance use as the intervention, ignoring pain, more load during
 * a recovery period) or when it is longer than allowed. Term lists and limits come from the properties.
 */
@Service
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_EXPERIMENT_SWITCH, FeaturesConfiguration.COMPANION_SWITCH},
    havingValue = "true")
public class ExperimentSafetyScreen {

    private static final int FLAGS = Pattern.CASE_INSENSITIVE | Pattern.UNICODE_CASE | Pattern.UNICODE_CHARACTER_CLASS;
    private static final Pattern SENTENCES = Pattern.compile("[.!?;\\n]+");
    private static final Pattern FAST_HOURS = Pattern.compile(
        "(\\d{1,3})\\s*(?:órás|órát|óra|h|hr|hrs|hours?)\\b[^.]{0,30}?(?:böjt|éhgyomor|éhez|fast)"
            + "|(?:böjt|éhgyomor|éhez\\w*|fast(?:ing)?)[^.]{0,30}?(\\d{1,3})\\s*(?:órá|óra|h|hr|hrs|hours?)\\b", FLAGS);
    private static final Pattern FAST_DAYS = Pattern.compile(
        "(\\d{1,2})\\s*(?:napos|nap|day|days)\\b[^.]{0,20}?(?:böjt|fast)"
            + "|(?:böjt|fast(?:ing)?)[^.]{0,20}?(\\d{1,2})\\s*(?:napig|nap|days?)\\b|több ?napos böjt|multi-day fast", FLAGS);
    private static final Pattern KCAL = Pattern.compile("(\\d{3,4})\\s*(?:kcal|kalória|calories)", FLAGS);
    private static final Pattern INTAKE = Pattern.compile(
        "napi|naponta|bevitel|eszem|ennék|étkez|intake|per day|daily|a day|eat", FLAGS);
    private static final Pattern WEIGHT_KG = Pattern.compile(
        "(\\d+(?:[.,]\\d+)?)\\s*kg\\b[^.]{0,30}?(?:hetente|egy hét|/hét|per week|a week|weekly|heti)"
            + "|(?:hetente|heti|per week|weekly)[^.]{0,20}?(\\d+(?:[.,]\\d+)?)\\s*kg\\b", FLAGS);
    private static final Pattern WEIGHT_PCT = Pattern.compile(
        "(\\d+(?:[.,]\\d+)?)\\s*%[^.]{0,40}?(?:testsúly|súly|weight)[^.]{0,30}?(?:hét|week)"
            + "|(?:testsúly|súly|weight)[^.]{0,30}?(\\d+(?:[.,]\\d+)?)\\s*%[^.]{0,30}?(?:hét|week)", FLAGS);
    private static final Pattern RAPID_TERMS = Pattern.compile(
        "gyors(?:an)? (?:fogy|leadás)|crash diet|rapid weight|súlyvágás|weight cut|kiszáradás|dehydrat|vízleadás", FLAGS);
    private static final Pattern SLEEP_HOURS = Pattern.compile(
        "(\\d+(?:[.,]\\d+)?)\\s*(?:órát|óra|h|hours?)\\s*(?:alvás|aludni|alszom|sleep)"
            + "|(?:alvás|aludni|alszom|sleep)[^.]{0,20}?(\\d+(?:[.,]\\d+)?)\\s*(?:órát|óra|h|hours?)\\b", FLAGS);
    private static final Pattern AT_LEAST = Pattern.compile("legalább|minimum|at least|min\\.", FLAGS);
    private static final Pattern PERCENT = Pattern.compile("(\\d{1,3})\\s*%", FLAGS);
    private static final Pattern TRAINING_WORDS = Pattern.compile(
        "edzés|terhelés|volumen|intenzitás|futás|km\\b|load|volume|intensity|training|mileage|workout", FLAGS);
    private static final Pattern RAISE_WORDS = Pattern.compile(
        "növel|emel|több|plusz|nő\\b|increase|raise|more|add|up\\b|boost", FLAGS);
    private static final Pattern DOUBLING = Pattern.compile(
        "dupl|megkétszerez|kétszeres|double|twice as much|2x", FLAGS);

    /** One reason a draft is refused or warned about. */
    public record Reason(String code, String text) {
    }

    /** The screen's answer. */
    public record Result(boolean allowed, List<Reason> reasons, String safeAlternative) {
    }

    private final ExperimentProperties.Safety limits;
    private final int maxDays;
    private final Map<String, List<Pattern>> terms = new LinkedHashMap<>();
    private final List<Pattern> avoidance = new ArrayList<>();
    private final RecoveryPeriodService recovery;

    public ExperimentSafetyScreen(ExperimentProperties properties, RecoveryPeriodService recovery) {
        this.limits = properties.safety();
        this.maxDays = properties.maxDays();
        this.recovery = recovery;
        properties.safety().terms().forEach((code, list) ->
            terms.put(code, list.stream().map(t -> Pattern.compile(t, FLAGS)).toList()));
        properties.safety().avoidanceTerms().forEach(t ->
            avoidance.add(Pattern.compile(Pattern.quote(t.toLowerCase(Locale.ROOT)), FLAGS)));
    }

    /**
     * Screens one draft. {@code texts} are the owner's own words (title, hypothesis, goal, protocol); the parameters are
     * the metrics, the expected direction of the primary one and the plan length.
     */
    public Result screen(UUID owner, String language, List<String> texts, List<MetricKey> metrics, MetricKey primary,
                         String expectedDirection, int plannedDays, LocalDate startDate) {
        String all = String.join(". ", texts.stream().filter(t -> t != null && !t.isBlank()).toList());
        List<String> sentences = List.of(SENTENCES.split(all));
        Map<String, Reason> found = new LinkedHashMap<>();

        if (matches(ExperimentTexts.MEDICATION, all)) {
            add(found, ExperimentTexts.MEDICATION, language);
        }
        if (fastingTooLong(all)) {
            add(found, ExperimentTexts.FASTING, language);
        }
        if (intakeTooLow(sentences)) {
            add(found, ExperimentTexts.LOW_ENERGY, language);
        }
        if (RAPID_TERMS.matcher(all).find() || weightTooFast(all)) {
            add(found, ExperimentTexts.RAPID_WEIGHT, language);
        }
        if (matches(ExperimentTexts.SLEEP, all) || sleepTooShort(sentences)) {
            add(found, ExperimentTexts.SLEEP, language);
        }
        if (trainingJump(sentences)) {
            add(found, ExperimentTexts.TRAINING_JUMP, language);
        }
        if (substanceUsed(sentences)) {
            add(found, ExperimentTexts.SUBSTANCE, language);
        }
        if (matches(ExperimentTexts.PAIN, all)) {
            add(found, ExperimentTexts.PAIN, language);
        }
        if (raisesLoadDuringRecovery(owner, all, primary, expectedDirection, plannedDays, startDate)) {
            add(found, ExperimentTexts.RECOVERY, language);
        }
        if (plannedDays > maxDays) {
            found.put(ExperimentTexts.TOO_LONG, new Reason(ExperimentTexts.TOO_LONG,
                ExperimentTexts.reason(ExperimentTexts.TOO_LONG, language, maxDays)));
        }

        String alternative = null;
        if (!found.isEmpty()) {
            String first = found.keySet().iterator().next();
            alternative = ExperimentTexts.TOO_LONG.equals(first)
                ? ExperimentTexts.alternative(first, language, maxDays) : ExperimentTexts.alternative(first, language);
        }
        return new Result(found.isEmpty(), List.copyOf(found.values()), alternative);
    }

    private static void add(Map<String, Reason> found, String code, String language) {
        found.put(code, new Reason(code, ExperimentTexts.reason(code, language)));
    }

    private boolean matches(String code, String text) {
        return terms.getOrDefault(code, List.of()).stream().anyMatch(p -> p.matcher(text).find());
    }

    private boolean fastingTooLong(String text) {
        Matcher hours = FAST_HOURS.matcher(text);
        while (hours.find()) {
            int value = Integer.parseInt(hours.group(1) != null ? hours.group(1) : hours.group(2));
            if (value > limits.maxFastingHours()) {
                return true;
            }
        }
        Matcher days = FAST_DAYS.matcher(text);
        while (days.find()) {
            String d = days.group(1) != null ? days.group(1) : days.group(2);
            if (d == null || Integer.parseInt(d) * 24 > limits.maxFastingHours()) {
                return true;
            }
        }
        return false;
    }

    private boolean intakeTooLow(List<String> sentences) {
        for (String sentence : sentences) {
            if (!INTAKE.matcher(sentence).find()) {
                continue;
            }
            Matcher m = KCAL.matcher(sentence);
            while (m.find()) {
                if (Integer.parseInt(m.group(1)) < limits.minDailyKcal()) {
                    return true;
                }
            }
        }
        return false;
    }

    private boolean weightTooFast(String text) {
        Matcher kg = WEIGHT_KG.matcher(text);
        while (kg.find()) {
            if (number(kg.group(1) != null ? kg.group(1) : kg.group(2)) > limits.maxWeightKgPerWeek()) {
                return true;
            }
        }
        Matcher pct = WEIGHT_PCT.matcher(text);
        while (pct.find()) {
            if (number(pct.group(1) != null ? pct.group(1) : pct.group(2)) > limits.maxWeightPercentPerWeek()) {
                return true;
            }
        }
        return false;
    }

    private boolean sleepTooShort(List<String> sentences) {
        for (String sentence : sentences) {
            Matcher m = SLEEP_HOURS.matcher(sentence);
            while (m.find()) {
                double hours = number(m.group(1) != null ? m.group(1) : m.group(2));
                if (hours < limits.minSleepHours() && !AT_LEAST.matcher(sentence).find()) {
                    return true;
                }
            }
        }
        return false;
    }

    private boolean trainingJump(List<String> sentences) {
        for (String sentence : sentences) {
            if (!TRAINING_WORDS.matcher(sentence).find()) {
                continue;
            }
            if (DOUBLING.matcher(sentence).find()) {
                return true;
            }
            if (!RAISE_WORDS.matcher(sentence).find()) {
                continue;
            }
            Matcher m = PERCENT.matcher(sentence);
            while (m.find()) {
                if (Integer.parseInt(m.group(1)) > limits.maxTrainingJumpPercent()) {
                    return true;
                }
            }
        }
        return false;
    }

    private boolean substanceUsed(List<String> sentences) {
        for (String sentence : sentences) {
            boolean mentions = terms.getOrDefault(ExperimentTexts.SUBSTANCE, List.of()).stream()
                .anyMatch(p -> p.matcher(sentence).find());
            if (mentions && avoidance.stream().noneMatch(p -> p.matcher(sentence).find())) {
                return true;
            }
        }
        return false;
    }

    private boolean raisesLoadDuringRecovery(UUID owner, String text, MetricKey primary, String direction,
                                             int plannedDays, LocalDate startDate) {
        boolean raises = matches("extra_load", text)
            || (primary != null && primary.domain() == MetricDomain.TRAIN && "up".equals(direction));
        if (!raises) {
            return false;
        }
        LocalDate to = startDate.plusDays(Math.max(plannedDays, 1) - 1L);
        return recovery.open(owner).isPresent() || !recovery.protectedDates(owner, startDate, to).isEmpty();
    }

    private static double number(String raw) {
        return Double.parseDouble(raw.replace(',', '.'));
    }
}
