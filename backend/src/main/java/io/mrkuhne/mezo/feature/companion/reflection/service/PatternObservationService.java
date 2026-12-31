package io.mrkuhne.mezo.feature.companion.reflection.service;

import io.mrkuhne.mezo.api.dto.PatternObservationDay;
import io.mrkuhne.mezo.api.dto.PatternObservationExample;
import io.mrkuhne.mezo.api.dto.PatternObservationLine;
import io.mrkuhne.mezo.api.dto.PatternObservationResponse;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.TestPlanEnvelope;
import io.mrkuhne.mezo.feature.companion.reflection.config.ReflectionProperties;
import io.mrkuhne.mezo.feature.companion.reflection.service.PatternObservationDays.Day;
import io.mrkuhne.mezo.feature.companion.reflection.service.PatternObservationDays.Split;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.companion.service.MetricValueKind;
import io.mrkuhne.mezo.feature.companion.service.PatternGate;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * mezo-r36n9.599: „Mire alapozom" — everything behind one pattern on a page of its own. Computed on
 * read from the row's OWN test plan over the same window and the same series as the nightly
 * {@link HypothesisEvaluationService}, so a day shown to the owner is a day the engine counted.
 * Read-only: no event, no tally, no model call.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.REFLECTION_SWITCH},
        havingValue = "true")
public class PatternObservationService {

    private final PatternRepository patternRepository;
    private final DerivedSeriesService derivedSeriesService;
    private final PatternObservationNotes notes;
    private final ReflectionProperties properties;

    @Transactional(readOnly = true)
    public PatternObservationResponse observation(UUID userId, UUID patternId) {
        PatternEntity row = patternRepository.findByIdAndCreatedByAndDeletedFalse(patternId, userId)
                .filter(p -> !p.isForgotten())
                .orElseThrow(() -> new SystemRuntimeErrorException(
                        SystemMessage.error("COMPANION_PATTERN_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
        List<String> references = row.getEvidence() == null ? List.of() : row.getEvidence().items();
        var response = PatternObservationResponse.builder()
                .since(row.getCreatedAt().atZone(ZoneId.systemDefault()).toLocalDate())
                // The stored critique is the judge's own working note, full of field names: not for him.
                .reasoning(row.getMechanism() == null || row.getMechanism().isBlank() ? null : row.getMechanism().strip());
        TestPlanEnvelope plan = row.getTestPlan();
        if (plan == null) {
            return response.basis("notes").need(0).paired(0).strong(false).days(List.of()).trend(List.of()).method(List.of())
                    .examples(notes.of(userId, references)).build();
        }

        LocalDate to = LocalDate.now().minusDays(1);
        LocalDate from = to.minusDays(plan.windowDays() - 1L);
        // Today is not over: the engine reads it at dawn, when it is empty, he opens the page at noon.
        // So nothing of it counts, and a cause whose later day has not passed yet is neither a day nor a gap.
        LocalDate lastCause = to.minusDays(plan.lagDays());
        Map<LocalDate, Double> a = derivedSeriesService.series(userId, plan.seriesA(), from, to);
        Map<LocalDate, Double> b = derivedSeriesService.series(userId, plan.seriesB(), from, to);
        boolean claimHigh = !TestPlanEnvelope.DIRECTION_NEGATIVE.equals(plan.expectedDirection());
        PatternObservationDays days = PatternObservationDays.of(a, b, plan.lagDays(), binary(plan.seriesA()),
                binary(plan.seriesB()), claimHigh, from, lastCause);
        PatternObservationWords cause = PatternObservationWords.of(plan.seriesA());
        PatternObservationWords effect = PatternObservationWords.of(plan.seriesB());

        List<PatternObservationExample> examples = days.examples(plan.minN()).stream()
                .map(d -> example(d, cause, effect, plan.lagDays())).toList();
        return response.basis("days").need(plan.minN()).paired(days.paired().size())
                .strong(strong(plan, a, b))
                .effectWord(claimHigh ? effect.high() : effect.low())
                .causeLabel(PatternObservationWords.dayLabel(cause.high(), plan.lagDays()))
                .otherLabel(PatternObservationWords.dayLabel(cause.low(), plan.lagDays()))
                .days(days.days().stream().map(d -> PatternObservationDay.builder()
                        .date(d.date()).cause(d.cause()).effect(d.effect()).build()).toList())
                // before the first whole day, the entries the pattern came from are all there is to show
                .examples(days.paired().isEmpty() ? notes.of(userId, references) : examples)
                .trend(days.trend(plan.minN()))
                .method(method(plan, days, cause, effect))
                .missing(missing(plan, days, cause, effect))
                .build();
    }

    /** The nightly test's own verdict on today's data: live, clear, and in the claimed direction. */
    private boolean strong(TestPlanEnvelope plan, Map<LocalDate, Double> a, Map<LocalDate, Double> b) {
        PatternGate.Outcome outcome = PatternGate.evaluate(a, b, plan.lagDays(), plan.minN(), plan.minGroupN(),
                derivedSeriesService.valueKindOf(plan.seriesA()));
        return outcome.verdict() == PatternGate.Verdict.LIVE && outcome.result() != null
                && HypothesisLifecycle.strong(outcome.result().r(), outcome.result().p(), properties.lifecycle())
                && plan.directionMatches(outcome.result().r());
    }

    private boolean binary(String key) {
        return derivedSeriesService.valueKindOf(key) == MetricValueKind.BINARY;
    }

    private static PatternObservationExample example(Day day, PatternObservationWords cause,
                                                     PatternObservationWords effect, int lagDays) {
        return PatternObservationExample.builder().date(day.date()).lines(List.of(
                PatternObservationLine.builder().icon(cause.icon()).text(cause.line(day.causeValue(), 0)).build(),
                PatternObservationLine.builder().icon(effect.icon()).text(effect.line(day.effectValue(), lagDays)).build()))
                .build();
    }

    private static List<String> method(TestPlanEnvelope plan, PatternObservationDays days,
                                       PatternObservationWords cause, PatternObservationWords effect) {
        var out = new ArrayList<String>();
        sideSentence(cause, days.causeSplit(), out);
        sideSentence(effect, days.effectSplit(), out);
        String when = switch (plan.lagDays()) {
            case 0 -> "A kettőt ugyanazon a napon nézem.";
            case 1 -> "A másodikat mindig a következő napon nézem.";
            default -> "A másodikat mindig " + plan.lagDays() + " nappal később nézem.";
        };
        out.add(when);
        out.add("Ha a kettő együtt jár, vagy egyik sincs meg, az a megfigyelés mellett szól. Ha csak az egyik, az ellenpélda.");
        out.add("Az utolsó " + plan.windowDays() + " napot nézem, és csak azokat a napokat számolom, amelyekről mindkét adat megvan.");
        return List.copyOf(out);
    }

    /** „Több lépés: a szokásos értéked 8400 lépés, ide az tartozik, ami ennél nagyobb." */
    private static void sideSentence(PatternObservationWords words, Split split, List<String> out) {
        if (words.value() == null || split.constant()) {
            return; // a yes/no day needs no threshold, an unchanging series has none
        }
        String usual = words.value().apply(split.at());
        String side = words.clock() ? (split.high() ? "későbbi" : "korábbi") : (split.high() ? "nagyobb" : "kisebb");
        String word = split.high() ? words.high() : words.low();
        out.add(PatternObservationWords.capital(word) + ": a szokásos értéked " + usual + ", "
                + (split.inclusive() ? "ide tartozik ez és ami ennél " + side + "." : "ide az tartozik, ami ennél " + side + "."));
    }

    private static String missing(TestPlanEnvelope plan, PatternObservationDays days,
                                  PatternObservationWords cause, PatternObservationWords effect) {
        var out = new ArrayList<String>();
        int paired = days.paired().size();
        long due = plan.windowDays() - plan.lagDays();
        if (due > paired) {
            var why = new ArrayList<String>();
            absent(plan.seriesA(), due - days.days().stream().filter(d -> d.causeValue() != null).count(), why);
            absent(plan.seriesB(), due - days.days().stream().filter(d -> d.effectValue() != null).count(), why);
            out.add((due - paired) + " napot nem tudok számolni az utolsó " + plan.windowDays() + " napból: "
                    + String.join(", ", why) + ".");
        }
        if (paired > 1) {
            for (var side : List.of(Map.entry(cause, days.causeSplit()), Map.entry(effect, days.effectSplit()))) {
                if (side.getValue().constant()) {
                    out.add(PatternObservationWords.capital(side.getKey().label())
                            + ": a számolható napokon eddig mindig ugyanaz volt, ezért még nincs mit összevetnem.");
                }
            }
        }
        return out.isEmpty() ? null : String.join(" ", out);
    }

    private static void absent(String key, long days, List<String> out) {
        if (days > 0) {
            out.add(days + " napon " + PatternObservationWords.absence(key));
        }
    }
}
