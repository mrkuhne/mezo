package io.mrkuhne.mezo.feature.atlas.review.service;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.api.dto.AtlasChoicePayload;
import io.mrkuhne.mezo.api.dto.AtlasChoicePayloadOptionsInner;
import io.mrkuhne.mezo.api.dto.AtlasComparisonPayload;
import io.mrkuhne.mezo.api.dto.AtlasComparisonSide;
import io.mrkuhne.mezo.api.dto.AtlasDataTablePayload;
import io.mrkuhne.mezo.api.dto.AtlasDataTablePayloadColumnsInner;
import io.mrkuhne.mezo.api.dto.AtlasDataTablePayloadRowsInner;
import io.mrkuhne.mezo.api.dto.AtlasDelta;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasExperimentMetricResult;
import io.mrkuhne.mezo.api.dto.AtlasExperimentResultPayload;
import io.mrkuhne.mezo.api.dto.AtlasInsightPayload;
import io.mrkuhne.mezo.api.dto.AtlasMetricGroupPayload;
import io.mrkuhne.mezo.api.dto.AtlasMetricPayload;
import io.mrkuhne.mezo.api.dto.AtlasRecommendationPayload;
import io.mrkuhne.mezo.api.dto.AtlasRoutineProgressPayload;
import io.mrkuhne.mezo.api.dto.AtlasRoutineProgressPayloadDaysInner;
import io.mrkuhne.mezo.api.dto.AtlasSeries;
import io.mrkuhne.mezo.api.dto.AtlasSeriesPoint;
import io.mrkuhne.mezo.api.dto.AtlasTimeSeriesPayload;
import io.mrkuhne.mezo.api.dto.AtlasTimelinePayload;
import io.mrkuhne.mezo.api.dto.AtlasTimelinePayloadItemsInner;
import io.mrkuhne.mezo.api.dto.AtlasUncertainty;
import io.mrkuhne.mezo.api.dto.AtlasValue;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlocks;
import io.mrkuhne.mezo.feature.atlas.core.block.StandardBlockPayloads;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.core.stats.UncertaintyRules;
import io.mrkuhne.mezo.feature.atlas.review.config.ReviewProperties;
import io.mrkuhne.mezo.feature.atlas.review.model.Fmt;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.DiscoveryFact;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.EventFact;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.ExperimentFact;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.MedalFact;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.MetricFact;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.QuoteFact;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.RoutineFact;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.SignalFact;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.StreakFact;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewMetric;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewPeriod;
import io.mrkuhne.mezo.feature.atlas.review.model.SceneDraft;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * Turns the computed facts of a period into the scenes of the story: a computed narrative, the fact lines it rests on,
 * and the typed blocks. A scene is built only when the data gives it something to say, so two periods do not share a
 * skeleton. No model is involved; every number is formatted from {@link ReviewFacts}.
 */
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_REVIEW_SWITCH, havingValue = "true")
public class ReviewSceneBuilder {

    public static final String OPENING = "opening_summary";
    public static final String KEY_METRICS = "key_metrics";
    public static final String EVENTS = "significant_events";
    public static final String MILESTONES = "milestones";
    public static final String TRENDS = "trend_comparison";
    public static final String DISCOVERIES = "discoveries";
    public static final String EXPERIMENTS = "experiment_results";
    public static final String ROUTINES = "routine_development";
    public static final String REFLECTION = "reflection";
    public static final String UPCOMING = "upcoming_focus";
    public static final String NEXT = "next_actions";

    private static final int DAILY_POINTS_MAX = 92;
    private static final int MAX_EVENTS = 40;

    private final UncertaintyRules uncertaintyRules;
    private final ReviewProperties properties;

    public List<SceneDraft> build(ReviewFacts f, String language) {
        Fmt fmt = new Fmt(language);
        List<SceneDraft> scenes = new ArrayList<>();
        add(scenes, opening(f, fmt));
        add(scenes, keyMetrics(f, fmt));
        add(scenes, events(f, fmt));
        add(scenes, milestones(f, fmt));
        add(scenes, trends(f, fmt));
        add(scenes, discoveries(f, fmt));
        add(scenes, experiments(f, fmt));
        add(scenes, routines(f, fmt));
        add(scenes, reflection(f, fmt));
        add(scenes, upcoming(f, fmt));
        add(scenes, next(f, fmt));
        boolean hasMilestones = scenes.stream().anyMatch(s -> MILESTONES.equals(s.kind()));
        List<SceneDraft> out = new ArrayList<>();
        for (SceneDraft s : scenes) {
            String emphasis = switch (s.kind()) {
                case MILESTONES -> "lead";
                case OPENING -> hasMilestones ? "normal" : "lead";
                case NEXT, UPCOMING, REFLECTION -> "quiet";
                default -> "normal";
            };
            out.add(s.withEmphasis(emphasis));
        }
        return out;
    }

    /** The storyboard title in the owner's language. */
    public String title(ReviewPeriod p, String language, int refYear) {
        Fmt fmt = new Fmt(language);
        return switch (p.kind()) {
            case ReviewPeriod.WEEK -> fmt.t("Heti áttekintés: ", "Week in review: ") + fmt.range(p.from(), p.to(), refYear);
            case ReviewPeriod.MONTH -> fmt.t("Havi áttekintés: ", "Month in review: ") + fmt.monthName(p.from());
            case ReviewPeriod.YEAR -> fmt.t("Éves áttekintés: ", "Year in review: ") + p.from().getYear();
            default -> fmt.t("Áttekintés: ", "Review: ") + fmt.range(p.from(), p.to(), refYear);
        };
    }

    private static void add(List<SceneDraft> scenes, SceneDraft scene) {
        if (scene != null) {
            scenes.add(scene);
        }
    }

    // ---- opening ---------------------------------------------------------------------------------------------------

    private SceneDraft opening(ReviewFacts f, Fmt fmt) {
        ReviewPeriod p = f.period();
        String range = rangeOf(f, fmt);
        int span = Math.max(0, p.dataDays());
        List<String> facts = new ArrayList<>();
        List<AtlasBlock> blocks = new ArrayList<>();
        List<AtlasEvidenceRef> evidence = new ArrayList<>(List.of(periodRef(f, fmt)));
        String narrative;
        if (!f.hasData()) {
            narrative = fmt.t("Erre az időszakra (" + range + ") nincs rögzített adat, ezért nincs mit összehasonlítani.",
                "There is no recorded data for this period (" + range + "), so there is nothing to compare.");
            facts.add(fmt.t("Adatos napok: 0 / " + span, "Days with data: 0 of " + span));
            blocks.add(insight(fmt.t("Nincs adat az időszakban", "No data in this period"), narrative, "measured",
                evidence, uncertaintyRules.of(0, 0.0)));
            return new SceneDraft(OPENING, OPENING, fmt.t("Összkép", "The big picture"), narrative, facts, blocks, evidence, "normal");
        }
        String days = fmt.t(f.daysWithData() + " napon van adat a(z) " + span + " napból", "there is data on " + f.daysWithData() + " of " + span + " days");
        facts.add(fmt.t("Adatos napok: " + f.daysWithData() + " / " + span, "Days with data: " + f.daysWithData() + " of " + span));
        List<MetricFact> movers = f.metrics().stream()
            .filter(m -> m.changePct() != null && !"flat".equals(m.direction()))
            .sorted(Comparator.comparingDouble((MetricFact m) -> Math.abs(m.changePct())).reversed()
                .thenComparing(m -> m.metric().name()))
            .limit(3).toList();
        StringBuilder text = new StringBuilder();
        text.append(fmt.t("A(z) " + range + " időszakban ", "In " + range + ", ")).append(days).append(". ");
        if (movers.isEmpty()) {
            boolean anyPrev = f.metrics().stream().anyMatch(m -> m.prevMean() != null);
            text.append(anyPrev
                ? fmt.t("Az előző időszakhoz képest nincs érdemi elmozdulás a mért értékekben.", "Compared with the previous period, the measured values barely moved.")
                : fmt.t("Az előző időszakból nincs elég adat az összehasonlításhoz.", "There is not enough data from the previous period to compare."));
        } else {
            for (int i = 0; i < movers.size(); i++) {
                MetricFact m = movers.get(i);
                String change = changePhrase(m, fmt);
                if (i == 0) {
                    text.append(fmt.t("A legnagyobb változás: ", "The biggest change: ")).append(change).append(". ");
                } else if (i == 1) {
                    text.append(fmt.t("Emellett ", "Also, ")).append(change).append(". ");
                } else {
                    text.append(fmt.t("Végül ", "Finally, ")).append(change).append(". ");
                }
                facts.add(changeFact(m, fmt));
            }
        }
        narrative = text.toString().strip();
        AtlasUncertainty u = uncertaintyRules.of(f.daysWithData(), (double) f.daysWithData() / Math.max(1, span));
        blocks.add(insight(fmt.t("Az időszak fedettsége", "Coverage of the period"),
            fmt.t(f.daysWithData() + " napon van adat a(z) " + span + " napból.", "There is data on " + f.daysWithData() + " of " + span + " days."),
            "measured", evidence, u));
        if (!movers.isEmpty()) {
            List<AtlasMetricPayload> payloads = new ArrayList<>();
            for (MetricFact m : movers) {
                payloads.add(metricPayload(m, f, fmt));
                evidence.add(metricRef(m, f, fmt));
            }
            blocks.add(AtlasBlocks.of(StandardBlockPayloads.METRIC_GROUP, fmt.t("A legnagyobb változások", "The biggest changes"),
                payloads.stream().map(x -> x.getLabel() + ": " + x.getValue().getFormatted() + (x.getDelta() == null ? "" : " (" + x.getDelta().getFormatted() + ")"))
                    .reduce((a, b) -> a + "; " + b).orElse(""),
                AtlasMetricGroupPayload.builder().metrics(payloads).build(), evidence.subList(1, evidence.size()), u));
        }
        return new SceneDraft(OPENING, OPENING, fmt.t("Összkép", "The big picture"), narrative, facts, blocks, evidence, "normal");
    }

    private String changePhrase(MetricFact m, Fmt fmt) {
        String label = m.metric().label(fmt.language());
        double pct = m.changePct();
        String size = size(Math.abs(pct), fmt);
        boolean up = pct > 0;
        String pctText = fmt.signed(pct, decimalsFor(pct)) + " %";
        return fmt.t(
            label + " átlaga " + fmt.withUnit(m.mean(), m.metric().decimals(), m.metric().unit()) + ", ami " + size + (up ? " magasabb" : " alacsonyabb") + " az előzőnél (" + pctText + ")",
            "average " + label + " was " + fmt.withUnit(m.mean(), m.metric().decimals(), m.metric().unit()) + ", " + size + (up ? " higher" : " lower") + " than before (" + pctText + ")");
    }

    private String changeFact(MetricFact m, Fmt fmt) {
        return m.metric().label(fmt.language()) + ": " + fmt.withUnit(m.mean(), m.metric().decimals(), m.metric().unit())
            + fmt.t(" (előző időszak: ", " (previous period: ") + fmt.withUnit(m.prevMean(), m.metric().decimals(), m.metric().unit())
            + fmt.t("), változás: ", "), change: ") + fmt.signed(m.changePct(), decimalsFor(m.changePct())) + " %";
    }

    private static int decimalsFor(double pct) {
        return Math.abs(pct) >= 10 ? 0 : 1;
    }

    private static String size(double absPct, Fmt fmt) {
        if (absPct >= 15) {
            return fmt.t("jelentősen", "markedly");
        }
        return absPct >= 7 ? fmt.t("érezhetően", "noticeably") : fmt.t("kissé", "slightly");
    }

    // ---- key metrics -------------------------------------------------------------------------------------------------

    private SceneDraft keyMetrics(ReviewFacts f, Fmt fmt) {
        boolean sessions = f.sessions() != null && f.sessions().count() > 0;
        if (f.metrics().isEmpty() && !sessions) {
            return null;
        }
        List<AtlasMetricPayload> payloads = new ArrayList<>();
        List<AtlasEvidenceRef> evidence = new ArrayList<>();
        List<String> facts = new ArrayList<>();
        List<AtlasUncertainty> uncertainties = new ArrayList<>();
        for (MetricFact m : f.metrics()) {
            payloads.add(metricPayload(m, f, fmt));
            evidence.add(metricRef(m, f, fmt));
            uncertainties.add(uncertaintyRules.of(m.n(), m.coverage()));
            facts.add(metricFactLine(m, fmt));
        }
        if (sessions) {
            var s = f.sessions();
            AtlasDelta delta = s.prevCount() > 0 ? delta(s.count() - s.prevCount(), percent(s.count(), s.prevCount()), "", 0, compared(f, fmt), fmt) : null;
            payloads.add(AtlasMetricPayload.builder().metric("TRAINING_SESSIONS").label(fmt.t("edzések", "training sessions"))
                .value(value(s.count(), fmt.t("db", "sessions"), 0, fmt)).delta(delta)
                .from(f.period().from()).to(f.period().dataTo()).sampleSize(s.activeDays()).build());
            facts.add(fmt.t("Edzések: " + s.count() + " db, " + s.activeDays() + " napon, összesen " + s.minutes() + " perc; előző időszak: " + s.prevCount() + " db",
                "Training sessions: " + s.count() + ", on " + s.activeDays() + " days, " + s.minutes() + " minutes in total; previous period: " + s.prevCount()));
            uncertainties.add(uncertaintyRules.of(s.activeDays(), (double) s.activeDays() / Math.max(1, f.period().dataDays())));
        }
        evidence.add(0, periodRef(f, fmt));
        AtlasUncertainty u = uncertaintyRules.worst(uncertainties);
        List<MetricFact> byStanding = f.metrics().stream().filter(m -> m.zOfMean() != null)
            .sorted(Comparator.comparingDouble((MetricFact m) -> Math.abs(m.zOfMean())).reversed()).limit(3).toList();
        StringBuilder text = new StringBuilder();
        if (byStanding.isEmpty()) {
            MetricFact first = f.metrics().isEmpty() ? null : f.metrics().getFirst();
            text.append(first == null
                ? fmt.t("Ebben az időszakban " + f.sessions().count() + " edzést naplóztál.", "You logged " + f.sessions().count() + " training sessions in this period.")
                : metricSentence(first, fmt));
        } else {
            for (MetricFact m : byStanding) {
                text.append(metricSentence(m, fmt)).append(' ');
            }
        }
        if (!f.thinMetrics().isEmpty()) {
            String names = f.thinMetrics().stream().map(m -> m.label(fmt.language())).reduce((a, b) -> a + ", " + b).orElse("");
            text.append(fmt.t("Kevés adat miatt nem szerepel: " + names + ".", "Left out for too little data: " + names + "."));
            facts.add(fmt.t("Kevés adat: " + names, "Too little data: " + names));
        }
        AtlasBlock block = AtlasBlocks.of(StandardBlockPayloads.METRIC_GROUP, fmt.t("Fő mérőszámok", "Key numbers"),
            fallback(payloads), AtlasMetricGroupPayload.builder().metrics(payloads.subList(0, Math.min(8, payloads.size()))).build(),
            evidence.subList(1, evidence.size()), u);
        return new SceneDraft(KEY_METRICS, KEY_METRICS, fmt.t("Fő mérőszámok", "Key numbers"), text.toString().strip(), facts,
            List.of(block), evidence, "normal");
    }

    private String metricSentence(MetricFact m, Fmt fmt) {
        String label = m.metric().label(fmt.language());
        String mean = fmt.withUnit(m.mean(), m.metric().decimals(), m.metric().unit());
        String standing = switch (m.standing()) {
            case "above" -> fmt.t(", a saját szokásos szinted fölött", ", above your own usual level");
            case "below" -> fmt.t(", a saját szokásos szinted alatt", ", below your own usual level");
            case "within" -> fmt.t(", a saját szokásos sávodon belül", ", within your own usual range");
            default -> "";
        };
        String base = fmt.t("A(z) " + label + " átlaga " + mean + standing + ".", "Average " + label + " was " + mean + standing + ".");
        if (m.changePct() != null && !"flat".equals(m.direction())) {
            base += fmt.t(" Az előző időszakhoz képest " + fmt.signed(m.changePct(), decimalsFor(m.changePct())) + " %.",
                " " + fmt.signed(m.changePct(), decimalsFor(m.changePct())) + " % against the previous period.");
        }
        return base;
    }

    private String metricFactLine(MetricFact m, Fmt fmt) {
        StringBuilder b = new StringBuilder(m.metric().label(fmt.language())).append(": ")
            .append(fmt.withUnit(m.mean(), m.metric().decimals(), m.metric().unit()))
            .append(fmt.t(", mért napok: ", ", measured days: ")).append(m.n());
        if (m.prevMean() != null) {
            b.append(fmt.t(", előző időszak: ", ", previous period: ")).append(fmt.withUnit(m.prevMean(), m.metric().decimals(), m.metric().unit()));
        }
        if (m.changePct() != null) {
            b.append(fmt.t(", változás: ", ", change: ")).append(fmt.signed(m.changePct(), decimalsFor(m.changePct()))).append(" %");
        }
        if (m.baselineMean() != null) {
            b.append(fmt.t(", saját szokásos szint: ", ", own usual level: ")).append(fmt.withUnit(m.baselineMean(), m.metric().decimals(), m.metric().unit()));
        }
        return b.toString();
    }

    // ---- significant events ---------------------------------------------------------------------------------------------

    private SceneDraft events(ReviewFacts f, Fmt fmt) {
        List<EventFact> events = f.events();
        if (events.isEmpty()) {
            return null;
        }
        List<AtlasTimelinePayloadItemsInner> items = new ArrayList<>();
        List<String> facts = new ArrayList<>();
        List<AtlasEvidenceRef> evidence = new ArrayList<>(List.of(periodRef(f, fmt)));
        List<String> highlights = new ArrayList<>();
        for (EventFact e : events.stream().limit(MAX_EVENTS).toList()) {
            String[] text = eventText(e, fmt);
            items.add(AtlasTimelinePayloadItemsInner.builder().date(e.date()).kind(eventKind(e)).title(cutTo(text[0], 120))
                .detail(text[1].isEmpty() ? null : cutTo(text[1], 240)).build());
            facts.add(fmt.day(e.date()) + ": " + text[0] + (text[1].isEmpty() ? "" : " (" + text[1] + ")"));
            if (("best_day".equals(e.type()) || "hardest_day".equals(e.type()))) {
                evidence.add(EvidenceRefs.metric(MetricKey.DAY_SCORE, e.date(), e.date(), fmt.t("Napi pontszám", "Day score")));
            }
            if (highlights.size() < 3) {
                highlights.add(text[0] + " (" + fmt.day(e.date()) + ")");
            }
        }
        String text = fmt.t(events.size() + " említésre méltó pillanat volt az időszakban: ", "There were " + events.size() + " moments worth noting: ")
            + String.join("; ", highlights) + (events.size() > highlights.size() ? "…" : ".");
        AtlasBlock block = AtlasBlocks.of(StandardBlockPayloads.TIMELINE, fmt.t("Az időszak fontos pillanatai", "Moments of the period"),
            text, AtlasTimelinePayload.builder().items(items).build(), evidence, null);
        return new SceneDraft(EVENTS, EVENTS, fmt.t("Fontos pillanatok", "Moments that mattered"), text, facts, List.of(block), evidence, "normal");
    }

    private static String eventKind(EventFact e) {
        return switch (e.type()) {
            case "best_day", "hardest_day" -> "day";
            case "record" -> "workout";
            case "recovery" -> "recovery";
            case "gap" -> "gap";
            default -> "habit";
        };
    }

    private String[] eventText(EventFact e, Fmt fmt) {
        return switch (e.type()) {
            case "best_day" -> new String[] {fmt.t("A legmagasabb pontszámú nap", "The highest-scoring day"),
                fmt.t("napi pontszám: " + Math.round(e.value()), "day score: " + Math.round(e.value()))};
            case "hardest_day" -> new String[] {fmt.t("A legalacsonyabb pontszámú nap", "The lowest-scoring day"),
                fmt.t("napi pontszám: " + Math.round(e.value()), "day score: " + Math.round(e.value()))};
            case "record" -> new String[] {fmt.t("Új rekord: " + e.subject(), "New record: " + e.subject()),
                e.value() == null ? "" : fmt.num(e.value(), 1)};
            case "recovery" -> new String[] {recoveryTitle(e.subject(), fmt),
                fmt.t(Math.round(e.value()) + " nap (" + fmt.day(e.date()) + " – " + fmt.day(e.endDate()) + ")",
                    Math.round(e.value()) + " days (" + fmt.day(e.date()) + " – " + fmt.day(e.endDate()) + ")")};
            case "gap" -> new String[] {fmt.t("Naplózási szünet", "Logging gap"),
                fmt.t(Math.round(e.value()) + " nap adat nélkül", Math.round(e.value()) + " days without data")};
            case "routine_started" -> new String[] {fmt.t("Új rutin indult: " + e.subject(), "A new routine started: " + e.subject()), ""};
            default -> new String[] {fmt.t("Abbamaradt rutin: " + e.subject(), "A routine stopped: " + e.subject()),
                fmt.t("az előző időszakban " + Math.round(e.value()) + " napon ment", "it ran on " + Math.round(e.value()) + " days in the previous period")};
        };
    }

    private static String recoveryTitle(String category, Fmt fmt) {
        return switch (category) {
            case "illness", "stomach" -> fmt.t("Betegség miatti szünet", "A break for illness");
            case "injury" -> fmt.t("Sérülés miatti szünet", "A break for an injury");
            case "travel" -> fmt.t("Utazás", "Travel");
            default -> fmt.t("Kímélő időszak", "A recovery period");
        };
    }

    // ---- milestones ------------------------------------------------------------------------------------------------------

    private SceneDraft milestones(ReviewFacts f, Fmt fmt) {
        if (f.medals().isEmpty() && f.streaks().isEmpty()) {
            return null;
        }
        List<AtlasBlock> blocks = new ArrayList<>();
        List<String> facts = new ArrayList<>();
        List<AtlasEvidenceRef> evidence = new ArrayList<>(List.of(periodRef(f, fmt)));
        List<String> parts = new ArrayList<>();
        if (!f.medals().isEmpty()) {
            List<AtlasDataTablePayloadRowsInner> rows = new ArrayList<>();
            for (MedalFact m : f.medals().stream().limit(12).toList()) {
                Map<String, String> cells = new LinkedHashMap<>();
                cells.put("exercise", m.exercise());
                cells.put("kind", medalLabel(m.type(), fmt));
                cells.put("value", fmt.num(m.value(), 1) + " " + m.unit());
                cells.put("date", fmt.day(m.date()));
                rows.add(AtlasDataTablePayloadRowsInner.builder().cells(cells).build());
                facts.add(fmt.day(m.date()) + ": " + m.exercise() + ", " + medalLabel(m.type(), fmt) + " " + fmt.num(m.value(), 1) + " " + m.unit());
            }
            List<AtlasDataTablePayloadColumnsInner> columns = List.of(
                column("exercise", fmt.t("Gyakorlat", "Exercise"), false), column("kind", fmt.t("Rekord", "Record"), false),
                column("value", fmt.t("Érték", "Value"), true), column("date", fmt.t("Nap", "Day"), false));
            blocks.add(AtlasBlocks.of(StandardBlockPayloads.DATA_TABLE, fmt.t("Elért rekordok", "Records reached"),
                fmt.t(f.medals().size() + " új rekord az időszakban.", f.medals().size() + " new records in the period."),
                AtlasDataTablePayload.builder().columns(columns).rows(rows).build(), evidence, null));
            parts.add(fmt.t(f.medals().size() + " új rekordot értél el (pl. " + f.medals().getFirst().exercise() + ")",
                "you reached " + f.medals().size() + " new records (e.g. " + f.medals().getFirst().exercise() + ")"));
        }
        for (StreakFact s : f.streaks().stream().limit(3).toList()) {
            String text = fmt.t("A(z) " + s.routine() + " rutin sorozata " + s.days() + " napig tart.", "The streak of " + s.routine() + " now runs " + s.days() + " days.");
            blocks.add(insight(fmt.t("Sorozat", "Streak"), text, "measured", evidence, null));
            facts.add(text);
        }
        if (!f.streaks().isEmpty()) {
            StreakFact s = f.streaks().getFirst();
            parts.add(fmt.t("a(z) " + s.routine() + " sorozata elérte a " + s.days() + " napot", "the streak of " + s.routine() + " reached " + s.days() + " days"));
        }
        String text = fmt.t("Az időszakban ", "In this period ") + String.join(fmt.t(", és ", ", and "), parts) + ".";
        return new SceneDraft(MILESTONES, MILESTONES, fmt.t("Elért mérföldkövek", "Milestones reached"), text, facts, blocks, evidence, "normal");
    }

    private static String medalLabel(String type, Fmt fmt) {
        return switch (type) {
            case "WEIGHT" -> fmt.t("legnagyobb súly", "heaviest weight");
            case "REPS_AT_WEIGHT" -> fmt.t("legtöbb ismétlés adott súllyal", "most reps at a weight");
            case "E1RM" -> fmt.t("becsült egyismétléses maximum", "estimated one-rep max");
            case "SESSION_VOLUME" -> fmt.t("edzésvolumen", "session volume");
            default -> type.toLowerCase();
        };
    }

    private static AtlasDataTablePayloadColumnsInner column(String key, String label, boolean numeric) {
        return AtlasDataTablePayloadColumnsInner.builder().key(key).label(label).numeric(numeric).build();
    }

    // ---- trends --------------------------------------------------------------------------------------------------------------

    private SceneDraft trends(ReviewFacts f, Fmt fmt) {
        List<MetricFact> movers = f.metrics().stream()
            .filter(m -> m.standardizedChange() != null && Math.abs(m.standardizedChange()) >= properties.minChange())
            .sorted(Comparator.comparingDouble((MetricFact m) -> Math.abs(m.standardizedChange())).reversed().thenComparing(m -> m.metric().name()))
            .limit(properties.maxTrends()).toList();
        if (movers.isEmpty()) {
            return null;
        }
        List<AtlasBlock> blocks = new ArrayList<>();
        List<AtlasEvidenceRef> evidence = new ArrayList<>(List.of(periodRef(f, fmt)));
        List<String> facts = new ArrayList<>();
        List<String> parts = new ArrayList<>();
        List<AtlasUncertainty> us = new ArrayList<>();
        for (MetricFact m : movers) {
            AtlasEvidenceRef ref = metricRef(m, f, fmt);
            evidence.add(ref);
            AtlasUncertainty u = uncertaintyRules.of(Math.min(m.n(), m.prevN()), Math.min(m.coverage(), m.prevCoverage()));
            us.add(u);
            String label = m.metric().label(fmt.language());
            AtlasComparisonSide a = side(fmt.t("Előző időszak", "Previous period"), f.previous().from(), f.previous().to(), m.prevMean(), m.prevN(), m, fmt);
            AtlasComparisonSide b = side(fmt.t("Ez az időszak", "This period"), f.period().from(), f.period().dataTo(), m.mean(), m.n(), m, fmt);
            AtlasDelta d = delta(m.mean() - m.prevMean(), m.changePct(), m.metric().unit(), m.metric().decimals(), compared(f, fmt), fmt);
            String fb = label + ": " + b.getValue().getFormatted() + fmt.t(" (előző: ", " (previous: ") + a.getValue().getFormatted() + ")";
            blocks.add(AtlasBlocks.of(StandardBlockPayloads.COMPARISON, label, fb,
                AtlasComparisonPayload.builder().metric(m.metric().key().name()).label(label).a(a).b(b).difference(d).build(),
                List.of(ref), u));
            blocks.add(AtlasBlocks.of(StandardBlockPayloads.TIME_SERIES, label,
                fmt.t(label + " napról napra", label + " day by day"), timeSeries(m, f, fmt), List.of(ref), u));
            parts.add(label + " (" + fmt.signed(m.changePct() == null ? m.mean() - m.prevMean() : m.changePct(), m.changePct() == null ? m.metric().decimals() : decimalsFor(m.changePct()))
                + (m.changePct() == null ? " " + m.metric().unit() : " %") + ")");
            facts.add(metricFactLine(m, fmt) + fmt.t(", szórásnyi elmozdulás: ", ", standardised change: ") + fmt.num(m.standardizedChange(), 1));
        }
        String lead = movers.getFirst().metric().label(fmt.language());
        String text = fmt.t("A legnagyobb elmozdulás a(z) " + lead + " volt", "The biggest shift was in " + lead)
            + (parts.size() > 1 ? fmt.t(", utána: ", ", then: ") + String.join(", ", parts.subList(1, parts.size())) : "")
            + fmt.t(". Ez leírás, nem magyarázat: azt nem mutatja meg, mi okozta.", ". This describes the change; it does not say what caused it.");
        return new SceneDraft(TRENDS, TRENDS, fmt.t("Ami a legtöbbet mozdult", "What moved most"), text, facts, blocks, evidence, "normal");
    }

    private AtlasComparisonSide side(String label, LocalDate from, LocalDate to, Double mean, int n, MetricFact m, Fmt fmt) {
        return AtlasComparisonSide.builder().label(label).from(from).to(to)
            .value(mean == null ? AtlasValue.builder().formatted("–").build() : value(mean, m.metric().unit(), m.metric().decimals(), fmt))
            .sampleSize(n).build();
    }

    private AtlasTimeSeriesPayload timeSeries(MetricFact m, ReviewFacts f, Fmt fmt) {
        List<AtlasSeriesPoint> points = new ArrayList<>();
        LocalDate from = f.period().from();
        LocalDate to = f.period().dataTo();
        if (f.period().dataDays() <= DAILY_POINTS_MAX) {
            for (LocalDate d = from; !d.isAfter(to); d = d.plusDays(1)) {
                Double v = m.series().get(d);
                points.add(AtlasSeriesPoint.builder().date(d).value(v == null ? null : round(v, m.metric().decimals() + 1)).build());
            }
        } else {
            Map<LocalDate, List<Double>> byMonth = new TreeMap<>();
            m.series().forEach((d, v) -> byMonth.computeIfAbsent(d.withDayOfMonth(1).isBefore(from) ? from : d.withDayOfMonth(1), k -> new ArrayList<>()).add(v));
            byMonth.forEach((d, vs) -> points.add(AtlasSeriesPoint.builder().date(d)
                .value(round(vs.stream().mapToDouble(Double::doubleValue).average().orElse(0), m.metric().decimals() + 1)).build()));
        }
        AtlasSeries series = AtlasSeries.builder().metric(m.metric().key().name()).label(m.metric().label(fmt.language()))
            .unit(m.metric().unit().isEmpty() ? null : m.metric().unit()).points(points).build();
        return AtlasTimeSeriesPayload.builder().from(from).to(to).series(List.of(series))
            .baseline(m.baselineMean() == null ? null : round(m.baselineMean(), m.metric().decimals() + 1)).build();
    }

    // ---- discoveries --------------------------------------------------------------------------------------------------------------

    private SceneDraft discoveries(ReviewFacts f, Fmt fmt) {
        if (f.discoveries().isEmpty()) {
            return null;
        }
        List<AtlasBlock> blocks = new ArrayList<>();
        List<AtlasEvidenceRef> evidence = new ArrayList<>(List.of(periodRef(f, fmt)));
        List<String> facts = new ArrayList<>();
        int answered = 0;
        for (DiscoveryFact d : f.discoveries().stream().limit(5).toList()) {
            String title = NarrationGuard.containsAny(d.title(), properties.guard().causalTerms())
                ? fmt.t("két mérésed együtt mozog", "two of your measurements move together") : d.title();
            String stat = d.r() == null || d.n() == null ? ""
                : fmt.t(" (r = " + fmt.num(d.r(), 2) + ", " + d.n() + " nap)", " (r = " + fmt.num(d.r(), 2) + ", " + d.n() + " days)");
            String lead = switch (d.state()) {
                case "confirmed" -> fmt.t("Megerősítetted: ", "You confirmed: ");
                case "rejected" -> fmt.t("Elvetetted: ", "You dismissed: ");
                case "monitoring" -> fmt.t("Figyelni kezdted: ", "You began to watch: ");
                default -> fmt.t("Új megfigyelt összefüggés: ", "A newly observed association: ");
            };
            if (!"listable".equals(d.state())) {
                answered++;
            }
            String text = lead + title + stat + fmt.t(". Együttjárás, nem bizonyított ok.", ". An association, not a proven cause.");
            AtlasEvidenceRef ref = EvidenceRefs.pattern(d.id(), cutTo(title, 180));
            evidence.add(ref);
            AtlasUncertainty u = d.n() == null ? uncertaintyRules.of(0, 0.0) : uncertaintyRules.of(d.n(), Math.min(1.0, d.n() / 60.0));
            blocks.add(insight(fmt.t("Felfedezés", "Discovery"), text, "statistical", List.of(ref), u));
            facts.add(text + " " + fmt.day(d.date()));
        }
        int fresh = f.discoveries().size() - answered;
        String text = fmt.t("Az időszakban " + f.discoveries().size() + " felfedezés került elő vagy kapott választ (" + fresh + " új, " + answered + " megválaszolt). Ezek megfigyelt együttjárások, nem bizonyított okok.",
            f.discoveries().size() + " discoveries surfaced or were answered (" + fresh + " new, " + answered + " answered). They are observed associations, not proven causes.");
        return new SceneDraft(DISCOVERIES, DISCOVERIES, fmt.t("Felfedezések", "Discoveries"), text, facts, blocks, evidence, "normal");
    }

    // ---- experiments ----------------------------------------------------------------------------------------------------------------

    private SceneDraft experiments(ReviewFacts f, Fmt fmt) {
        if (f.experiments().isEmpty()) {
            return null;
        }
        List<AtlasBlock> blocks = new ArrayList<>();
        List<AtlasEvidenceRef> evidence = new ArrayList<>(List.of(periodRef(f, fmt)));
        List<String> facts = new ArrayList<>();
        List<String> parts = new ArrayList<>();
        for (ExperimentFact e : f.experiments().stream().limit(4).toList()) {
            AtlasEvidenceRef ref = EvidenceRefs.experiment(e.id(), cutTo(e.title(), 180));
            evidence.add(ref);
            List<AtlasExperimentMetricResult> metrics = new ArrayList<>();
            for (SignalFact s : e.signals().stream().limit(6).toList()) {
                metrics.add(signal(e, s, fmt));
            }
            AtlasExperimentResultPayload payload = AtlasExperimentResultPayload.builder().experimentId(e.id())
                .title(cutTo(e.title(), 120)).hypothesis(e.hypothesis() == null ? null : cutTo(e.hypothesis(), 400))
                .from(e.from()).to(e.to()).verdict(e.verdict())
                .adherence(e.adherence() == null ? null : round(e.adherence(), 2)).metrics(metrics).decision(e.decision()).build();
            int sample = e.signals().stream().mapToInt(s -> s.nBefore() + s.nAfter()).sum();
            AtlasUncertainty u = e.adherence() != null && e.adherence() < 0.6
                ? uncertaintyRules.of(sample, e.adherence(), "not_followed")
                : uncertaintyRules.of(sample, e.adherence() == null ? 1.0 : e.adherence());
            String verdict = verdictText(e.verdict(), fmt);
            blocks.add(AtlasBlocks.of(StandardBlockPayloads.EXPERIMENT_RESULT, cutTo(e.title(), 120),
                e.title() + ": " + verdict, payload, List.of(ref), u));
            parts.add(e.title() + " – " + verdict);
            facts.add(e.title() + " (" + fmt.day(e.from()) + " – " + fmt.day(e.to()) + "): " + verdict
                + (e.adherence() == null ? "" : fmt.t(", betartás: ", ", adherence: ") + Math.round(e.adherence() * 100) + " %")
                + e.signals().stream().map(s -> " | " + s.key() + (s.before() == null ? "" : " " + fmt.num(s.before(), 1)) + (s.after() == null ? "" : " → " + fmt.num(s.after(), 1))).reduce("", String::concat));
        }
        String text = fmt.t(f.experiments().size() + " kísérlet zárult az időszakban: ", f.experiments().size() + " experiments ended in the period: ")
            + String.join("; ", parts) + fmt.t(". Egy kísérlet eredménye sem bizonyítja az okot.", ". No experiment result proves a cause.");
        return new SceneDraft(EXPERIMENTS, EXPERIMENTS, fmt.t("Kísérletek eredménye", "Experiment results"), text, facts, blocks, evidence, "normal");
    }

    private AtlasExperimentMetricResult signal(ExperimentFact e, SignalFact s, Fmt fmt) {
        String label = labelOfKey(s.key(), fmt);
        AtlasComparisonSide before = AtlasComparisonSide.builder().label(fmt.t("Előtte", "Before")).from(e.from()).to(e.to())
            .value(s.before() == null ? AtlasValue.builder().formatted("–").build() : value(s.before(), "", 1, fmt)).sampleSize(s.nBefore()).build();
        AtlasComparisonSide during = AtlasComparisonSide.builder().label(fmt.t("Közben", "During")).from(e.from()).to(e.to())
            .value(s.after() == null ? AtlasValue.builder().formatted("–").build() : value(s.after(), "", 1, fmt)).sampleSize(s.nAfter()).build();
        AtlasDelta diff = s.before() != null && s.after() != null
            ? delta(s.after() - s.before(), s.before() == 0 ? null : (s.after() - s.before()) / Math.abs(s.before()) * 100, "", 1, fmt.t("a kísérlet előtt", "before the experiment"), fmt) : null;
        String magnitude = "unknown";
        if (s.cliffsDelta() != null) {
            double a = Math.abs(s.cliffsDelta());
            magnitude = a < 0.147 ? "negligible" : a < 0.33 ? "small" : a < 0.474 ? "medium" : "large";
        }
        return AtlasExperimentMetricResult.builder().metric(s.key()).label(label).baseline(before).during(during).difference(diff)
            .effectSize(s.cliffsDelta() == null ? null : round(s.cliffsDelta(), 2)).magnitude(magnitude).build();
    }

    private static String labelOfKey(String key, Fmt fmt) {
        try {
            MetricKey k = MetricKey.valueOf(key);
            return fmt.en() ? k.name().toLowerCase().replace('_', ' ') : k.labelHu();
        } catch (IllegalArgumentException | NullPointerException ex) {
            return key == null ? "" : key;
        }
    }

    private static String verdictText(String verdict, Fmt fmt) {
        return switch (verdict) {
            case "supported" -> fmt.t("a mért irány a várt volt", "the measured direction was the expected one");
            case "not_supported" -> fmt.t("a mérés nem a várt irányba mozdult", "the measurement did not move the expected way");
            case "no_change" -> fmt.t("nem látszott változás", "no change showed");
            case "insufficient_data" -> fmt.t("kevés volt az adat a következtetéshez", "there was too little data to conclude");
            case "not_followed" -> fmt.t("a protokollt kevés napon követted, ezért nincs eredmény", "the protocol was followed on too few days, so there is no result");
            default -> fmt.t("nem dönthető el", "it cannot be decided");
        };
    }

    // ---- routines ----------------------------------------------------------------------------------------------------------------------

    private SceneDraft routines(ReviewFacts f, Fmt fmt) {
        if (f.routines().isEmpty()) {
            return null;
        }
        List<AtlasBlock> blocks = new ArrayList<>();
        List<String> facts = new ArrayList<>();
        List<AtlasEvidenceRef> evidence = new ArrayList<>(List.of(periodRef(f, fmt)));
        for (RoutineFact r : f.routines()) {
            List<AtlasRoutineProgressPayloadDaysInner> days = new ArrayList<>();
            r.states().forEach((d, s) -> days.add(AtlasRoutineProgressPayloadDaysInner.builder().date(d).state(s).build()));
            AtlasRoutineProgressPayload payload = AtlasRoutineProgressPayload.builder().name(cutTo(r.name(), 80)).from(f.period().from())
                .to(f.period().dataTo()).doneDays(r.doneDays()).plannedDays(r.plannedDays()).streak(r.streak()).days(days).build();
            blocks.add(AtlasBlocks.of(StandardBlockPayloads.ROUTINE_PROGRESS, cutTo(r.name(), 120),
                r.name() + ": " + r.doneDays() + "/" + r.plannedDays(), payload, evidence,
                uncertaintyRules.of(r.plannedDays(), 1.0)));
            facts.add(fmt.t(r.name() + ": " + r.doneDays() + " kész nap a(z) " + r.plannedDays() + " tervezettből, sorozat: " + r.streak(),
                r.name() + ": " + r.doneDays() + " done days of " + r.plannedDays() + " planned, streak: " + r.streak()));
        }
        RoutineFact top = f.routines().getFirst();
        String text = fmt.t(f.routines().size() + " rutin követhető ebben az időszakban. A legtöbbet a(z) " + top.name() + " ment: " + top.doneDays() + " napon a(z) " + top.plannedDays() + " tervezettből.",
            f.routines().size() + " routines can be followed in this period. " + top.name() + " ran the most: " + top.doneDays() + " of " + top.plannedDays() + " planned days.");
        return new SceneDraft(ROUTINES, ROUTINES, fmt.t("Rutinok", "Routines"), text, facts, blocks, evidence, "normal");
    }

    // ---- reflection ------------------------------------------------------------------------------------------------------------------------

    private SceneDraft reflection(ReviewFacts f, Fmt fmt) {
        if (f.quotes().isEmpty()) {
            return null;
        }
        List<AtlasTimelinePayloadItemsInner> items = new ArrayList<>();
        for (QuoteFact q : f.quotes()) {
            items.add(AtlasTimelinePayloadItemsInner.builder().date(q.date()).kind("journal")
                .title(cutTo("„" + q.text() + "”", 120)).detail(fmt.t("A saját jegyzeted", "Your own note")).build());
        }
        List<AtlasEvidenceRef> evidence = List.of(periodRef(f, fmt));
        String text = fmt.t("Az időszakból " + f.quotes().size() + " saját jegyzetedet idézem szó szerint; ezek a te szavaid, nem az enyémek.",
            "Quoting " + f.quotes().size() + " of your own notes from the period word for word; they are your words, not mine.");
        List<String> facts = List.of(fmt.t(f.quotes().size() + " saját jegyzet az időszakból", f.quotes().size() + " of your own notes from the period"));
        AtlasBlock block = AtlasBlocks.of(StandardBlockPayloads.TIMELINE, fmt.t("A saját szavaid", "In your own words"),
            fmt.t("A saját jegyzeteid az időszakból.", "Your own notes from the period."),
            AtlasTimelinePayload.builder().items(items).build(), evidence, null);
        return new SceneDraft(REFLECTION, REFLECTION, fmt.t("A saját szavaiddal", "In your own words"), text, facts, List.of(block), evidence, "normal");
    }

    // ---- upcoming ----------------------------------------------------------------------------------------------------------------------------

    private SceneDraft upcoming(ReviewFacts f, Fmt fmt) {
        var u = f.upcoming();
        if (u == null) {
            return null;
        }
        List<AtlasBlock> blocks = new ArrayList<>();
        List<String> facts = new ArrayList<>();
        List<AtlasEvidenceRef> evidence = new ArrayList<>(List.of(periodRef(f, fmt)));
        List<String> parts = new ArrayList<>();
        String when = fmt.range(u.from(), u.to(), f.period().to().getYear());
        if (u.plannedSessions() > 0 || !u.runningExperiments().isEmpty()) {
            StringBuilder b = new StringBuilder();
            if (u.plannedSessions() > 0) {
                b.append(fmt.t(u.plannedSessions() + " tervezett edzés vár rád (" + when + ").", u.plannedSessions() + " planned sessions await (" + when + ")."));
                parts.add(fmt.t(u.plannedSessions() + " tervezett edzés (" + when + ")", u.plannedSessions() + " planned sessions (" + when + ")"));
            }
            if (!u.runningExperiments().isEmpty()) {
                b.append(' ').append(fmt.t("Futó kísérlet: " + String.join(", ", u.runningExperiments()) + ".", "Running experiments: " + String.join(", ", u.runningExperiments()) + "."));
                parts.add(fmt.t("futó kísérlet: " + String.join(", ", u.runningExperiments()), "running: " + String.join(", ", u.runningExperiments())));
            }
            blocks.add(insight(fmt.t("Ami előtted áll", "What lies ahead"), b.toString().strip(), "measured", evidence, null));
            facts.add(b.toString().strip());
        }
        if (u.weakest() != null) {
            ReviewMetric w = u.weakest();
            MetricFact mf = f.metrics().stream().filter(m -> m.metric() == w).findFirst().orElse(null);
            String reason = mf == null ? null : fmt.t("A(z) " + w.label("hu") + " átlaga " + fmt.withUnit(mf.mean(), w.decimals(), w.unit())
                + " volt, a saját szokásos szinted " + (mf.baselineMean() == null ? "" : "(" + fmt.withUnit(mf.baselineMean(), w.decimals(), w.unit()) + ") ") + "alatt.",
                "Average " + w.label("en") + " was " + fmt.withUnit(mf.mean(), w.decimals(), w.unit()) + ", below your own usual level"
                    + (mf.baselineMean() == null ? "" : " (" + fmt.withUnit(mf.baselineMean(), w.decimals(), w.unit()) + ")") + ".");
            for (String suggestion : suggestions(w, fmt)) {
                blocks.add(AtlasBlocks.of(StandardBlockPayloads.RECOMMENDATION, fmt.t("Fókusz a következő időszakra", "Focus for the next period"),
                    suggestion, AtlasRecommendationPayload.builder().text(suggestion).reason(reason).build(), evidence, null));
                facts.add(suggestion);
            }
            if (reason != null) {
                facts.add(reason);
                parts.add(fmt.t("a legnagyobb figyelmet a(z) " + w.label("hu") + " érdemli", "the area to look after is " + w.label("en")));
            }
        }
        if (blocks.isEmpty()) {
            return null;
        }
        String text = fmt.t("Előretekintés: ", "Looking ahead: ") + String.join("; ", parts) + ".";
        return new SceneDraft(UPCOMING, UPCOMING, fmt.t("Ami következik", "What comes next"), text, facts, blocks, evidence, "normal");
    }

    private static List<String> suggestions(ReviewMetric metric, Fmt fmt) {
        return switch (metric) {
            case SLEEP -> List.of(fmt.t("Próbáld stabilan tartani a lefekvés idejét a következő napokban.", "Try to keep your bedtime steady over the next days."),
                fmt.t("Kezdd egy kicsivel korábban az esti lecsendesedést.", "Start winding down a little earlier in the evening."));
            case RESTING_HR, HRV -> List.of(fmt.t("Iktass be egy könnyebb napot a terhelés közé.", "Put an easier day between the heavier ones."),
                fmt.t("Figyeld a reggeli értékeidet, mielőtt emelnél a terhelésen.", "Watch your morning values before you raise the load."));
            case MOOD, ENERGY -> List.of(fmt.t("Szánj a nap végén egy pillanatot a lezárásra, hogy lásd, mi viszi az energiádat.", "Take a moment at the end of the day to see what drives your energy."),
                fmt.t("Tarts egy kis szünetet a napod közepén.", "Take a short break in the middle of your day."));
            default -> List.of();
        };
    }

    // ---- next actions ---------------------------------------------------------------------------------------------------------------------------

    private SceneDraft next(ReviewFacts f, Fmt fmt) {
        String range = rangeOf(f, fmt);
        List<AtlasChoicePayloadOptionsInner> options = new ArrayList<>();
        if (!f.hasData()) {
            options.add(option("n1", fmt.t("Mit naplózzak?", "What should I log?"),
                fmt.t("Mit érdemes naplóznom, hogy a(z) " + range + " időszakról is legyen áttekintés?", "What should I log so there is a review for " + range + "?")));
            options.add(option("n2", fmt.t("Melyik időszakról van adat?", "Which periods have data?"),
                fmt.t("Melyik időszakaimról van elég adat egy áttekintéshez?", "Which of my periods have enough data for a review?")));
        } else {
            options.add(option("n1", fmt.t("Beszéljük meg", "Talk it through"),
                fmt.t("Beszéljük át a(z) " + range + " áttekintését.", "Let us talk through my review of " + range + ".")));
            MetricFact mover = f.metrics().stream().filter(m -> m.standardizedChange() != null)
                .max(Comparator.comparingDouble(m -> Math.abs(m.standardizedChange()))).orElse(null);
            if (mover != null) {
                options.add(option("n2", fmt.t("Nézzük a legnagyobb változást", "Look at the biggest change"),
                    fmt.t("Nézd meg az adataimban, mivel mozgott együtt a(z) " + mover.metric().label("hu") + " a(z) " + range + " időszakban. Csak összefüggést mondj, okot ne.",
                        "Look in my data at what moved together with " + mover.metric().label("en") + " in " + range + ". Name associations only, not causes.")));
            }
            options.add(option("n3", fmt.t("Tervezzük a következőt", "Plan what is next"),
                fmt.t("Segíts megtervezni a következő időszakot a(z) " + range + " áttekintése alapján.", "Help me plan the next period based on my review of " + range + ".")));
        }
        AtlasChoicePayload payload = AtlasChoicePayload.builder().text(fmt.t("Innen így mehetsz tovább:", "From here you can go on like this:")).options(options).build();
        AtlasBlock block = AtlasBlocks.of(StandardBlockPayloads.CHOICE, fmt.t("Következő lépések", "Next steps"),
            fmt.t("Innen így mehetsz tovább: ", "From here: ") + options.stream().map(AtlasChoicePayloadOptionsInner::getLabel).reduce((a, b) -> a + ", " + b).orElse(""),
            payload, List.of(), null);
        String narrative = fmt.t("Innen " + options.size() + " irányba mehetsz tovább; egyik sem történik meg, amíg te el nem indítod.",
            "From here you can go " + options.size() + " ways; none happens until you start it.");
        return new SceneDraft(NEXT, NEXT, fmt.t("Hogyan tovább", "What next"), narrative,
            List.of(fmt.t(options.size() + " ajánlott következő lépés", options.size() + " suggested next steps")),
            List.of(block), List.of(), "quiet");
    }

    private static AtlasChoicePayloadOptionsInner option(String id, String label, String message) {
        return AtlasChoicePayloadOptionsInner.builder().id(id).label(cutTo(label, 80)).message(cutTo(message, 300)).build();
    }

    // ---- shared helpers ------------------------------------------------------------------------------------------------------------------------------------

    private String rangeOf(ReviewFacts f, Fmt fmt) {
        ReviewPeriod p = f.period();
        int refYear = f.period().to().getYear();
        return switch (p.kind()) {
            case ReviewPeriod.MONTH -> fmt.monthName(p.from());
            case ReviewPeriod.YEAR -> String.valueOf(p.from().getYear());
            default -> fmt.range(p.from(), p.to(), refYear);
        };
    }

    private AtlasEvidenceRef periodRef(ReviewFacts f, Fmt fmt) {
        return EvidenceRefs.review(f.period().kind(), f.period().from(), f.period().to(), fmt.t("A teljes időszak", "The whole period"));
    }

    private AtlasEvidenceRef metricRef(MetricFact m, ReviewFacts f, Fmt fmt) {
        return EvidenceRefs.metric(m.metric().key(), f.period().from(), f.period().dataTo(), m.metric().label(fmt.language()));
    }

    private AtlasMetricPayload metricPayload(MetricFact m, ReviewFacts f, Fmt fmt) {
        ReviewMetric rm = m.metric();
        AtlasDelta delta = m.prevMean() == null ? null
            : delta(m.mean() - m.prevMean(), m.changePct(), rm.unit(), rm.decimals(), compared(f, fmt), fmt);
        if (delta != null) {
            delta.setDirection(m.direction());
        }
        return AtlasMetricPayload.builder().metric(rm.key().name()).label(rm.label(fmt.language()))
            .value(value(m.mean(), rm.unit(), rm.decimals(), fmt)).delta(delta)
            .baseline(m.baselineMean() == null ? null : value(m.baselineMean(), rm.unit(), rm.decimals(), fmt))
            .standing(m.standing()).from(f.period().from()).to(f.period().dataTo()).sampleSize(m.n()).build();
    }

    private AtlasValue value(double v, String unit, int decimals, Fmt fmt) {
        return AtlasValue.builder().value(round(v, decimals + 1)).unit(unit == null || unit.isEmpty() ? null : unit)
            .formatted(fmt.withUnit(v, decimals, unit)).build();
    }

    private AtlasDelta delta(double diff, Double pct, String unit, int decimals, String comparedTo, Fmt fmt) {
        String direction = Math.abs(pct == null ? diff * 100 : pct) < properties.flatPercent() ? "flat" : (diff > 0 ? "up" : "down");
        String formatted = fmt.signed(diff, decimals) + (unit.isEmpty() ? "" : " " + unit)
            + (pct == null ? "" : " (" + fmt.signed(pct, decimalsFor(pct)) + " %)");
        return AtlasDelta.builder().value(round(diff, decimals + 1)).percent(pct == null ? null : round(pct, 1))
            .formatted(cutTo(formatted, 60)).direction(direction).comparedTo(cutTo(comparedTo, 80)).build();
    }

    private static Double percent(double now, double before) {
        return before == 0 ? null : (now - before) / Math.abs(before) * 100.0;
    }

    private String compared(ReviewFacts f, Fmt fmt) {
        return switch (f.period().kind()) {
            case ReviewPeriod.WEEK -> fmt.t("az előző hét", "the previous week");
            case ReviewPeriod.MONTH -> fmt.t("az előző hónap", "the previous month");
            case ReviewPeriod.YEAR -> fmt.t("az előző év", "the previous year");
            default -> fmt.t("az előző azonos hosszú időszak", "the previous period of the same length");
        };
    }

    private AtlasBlock insight(String title, String text, String basis, List<AtlasEvidenceRef> evidence, AtlasUncertainty uncertainty) {
        return AtlasBlocks.of(StandardBlockPayloads.INSIGHT, title, text,
            AtlasInsightPayload.builder().text(cutTo(text, 600)).basis(basis).build(), evidence, uncertainty);
    }

    private static String fallback(List<AtlasMetricPayload> payloads) {
        return cutTo(payloads.stream().map(p -> p.getLabel() + ": " + p.getValue().getFormatted()).reduce((a, b) -> a + "; " + b).orElse("-"), 1100);
    }

    static BigDecimal round(double v, int scale) {
        return BigDecimal.valueOf(v).setScale(Math.max(0, scale), RoundingMode.HALF_UP);
    }

    static String cutTo(String text, int max) {
        if (text == null || text.length() <= max) {
            return text == null ? "" : text;
        }
        return text.substring(0, max - 1).strip() + "…";
    }
}
