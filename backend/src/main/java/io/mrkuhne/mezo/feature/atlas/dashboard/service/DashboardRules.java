package io.mrkuhne.mezo.feature.atlas.dashboard.service;

import io.mrkuhne.mezo.api.dto.AtlasDashboardCta;
import io.mrkuhne.mezo.api.dto.AtlasDashboardDecision;
import io.mrkuhne.mezo.api.dto.AtlasDashboardModule;
import io.mrkuhne.mezo.api.dto.AtlasDashboardRationale;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceBag;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.atlas.dashboard.config.DashboardProperties;
import io.mrkuhne.mezo.feature.atlas.living.service.LivingState;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * The deterministic dashboard decision (mezo-r36n9.420 W2) — pure: the same living state, signals and preference
 * always give the same decision.
 *
 * <p><b>Stability.</b> {@code sectionOrder} depends only on slot-stable facts: whether the date is today, the day
 * type (training / rest / recovery) and the day phase. Precedence of the order: past day → recovery mode (calm order,
 * learning and experts hidden) → wind_down phase (evening order) → rest day (recovery-first order) → the default order.
 * Highlights (at most two) and the call to action (at most one) may change with events and the clock; they never move
 * a module. A core module ({@code problem, message, day, timeline}) is never hidden.
 *
 * <p><b>Call-to-action priority.</b> safety ({@code recovery_mode}, {@code problem}) → {@code workout_soon} →
 * {@code checkin_due} → {@code new_discovery} → {@code experiment_closed} → {@code review_ready} →
 * {@code data_missing}. {@code routine_milestone} highlights only.
 */
final class DashboardRules {

    static final int SCHEMA_VERSION = 1;
    static final int DECISION_VERSION = 1;
    static final int MAX_HIGHLIGHTS = 2;

    static final String PROBLEM = "problem";
    static final String MESSAGE = "message";
    static final String LEARNING = "learning";
    static final String DAY = "day";
    static final String HABITS = "habits";
    static final String ROUTINE = "routine";
    static final String EXPERTS = "experts";
    static final String TIMELINE = "timeline";

    /** The client's current fixed order (ios/Boop/Ma/MaSections.swift), the stable fallback. */
    static final List<String> DEFAULT_ORDER = List.of(PROBLEM, MESSAGE, LEARNING, DAY, HABITS, ROUTINE, EXPERTS, TIMELINE);
    static final Set<String> CORE = Set.of(PROBLEM, MESSAGE, DAY, TIMELINE);
    private static final List<String> REST_ORDER = List.of(PROBLEM, MESSAGE, DAY, ROUTINE, HABITS, LEARNING, EXPERTS, TIMELINE);
    private static final List<String> EVENING_ORDER = List.of(PROBLEM, MESSAGE, ROUTINE, DAY, HABITS, TIMELINE, LEARNING, EXPERTS);
    private static final List<String> CALM_ORDER = List.of(PROBLEM, MESSAGE, DAY, ROUTINE, HABITS, TIMELINE);
    private static final List<String> PAST_ORDER = List.of(PROBLEM, MESSAGE, DAY, TIMELINE);

    private DashboardRules() {
    }

    /** One rule that took effect: it explains a highlight and / or the call to action. */
    private record Applied(String code, String text, String moduleId, boolean highlight, AtlasDashboardCta cta,
                           List<AtlasEvidenceRef> evidence) {
    }

    static AtlasDashboardDecision decide(LivingState living, DashboardSignals signals, boolean personalisedPref,
                                         DashboardProperties props) {
        LivingState.Facts f = living.facts();
        String lang = f.lang();
        EvidenceBag evidence = new EvidenceBag();
        living.evidence().forEach(evidence::add);
        List<AtlasDashboardRationale> rationale = new ArrayList<>();
        Map<String, String> hidden = new LinkedHashMap<>();
        List<String> order;
        boolean personalised = f.today() && personalisedPref;

        if (!f.today()) {
            order = PAST_ORDER;
            DEFAULT_ORDER.stream().filter(id -> !PAST_ORDER.contains(id)).forEach(id -> hidden.put(id, "past_day"));
            rationale.add(entry("past_day", DashboardTexts.rationale(lang, "past_day"), null));
            return build(living, order, hidden, List.of(), null, rationale, evidence, false, "none");
        }
        if (!personalised) {
            rationale.add(entry("personalisation_off", DashboardTexts.rationale(lang, "personalisation_off"), null));
            AtlasDashboardCta safety = null;
            String urgency = "none";
            if (f.recoveryMode()) {
                safety = cta("open_recovery", lang, DAY, null, null);
                rationale.add(entry("recovery_mode", DashboardTexts.rationale(lang, "recovery_mode"), DAY));
                urgency = "high";
            } else if (f.problem()) {
                safety = cta("open_recovery", lang, PROBLEM, null, null);
                rationale.add(entry("problem", DashboardTexts.rationale(lang, "problem"), PROBLEM));
                urgency = "high";
            }
            return build(living, DEFAULT_ORDER, hidden, List.of(), safety, rationale, evidence, false, urgency);
        }

        // ---- the order: slot-stable inputs only
        if (f.recoveryMode()) {
            order = CALM_ORDER;
            DEFAULT_ORDER.stream().filter(id -> !CALM_ORDER.contains(id)).forEach(id -> hidden.put(id, "recovery_mode"));
            rationale.add(entry("recovery_mode", DashboardTexts.rationale(lang, "recovery_mode"), null));
        } else if ("wind_down".equals(living.dayPhase())) {
            order = EVENING_ORDER;
            rationale.add(entry("wind_down", DashboardTexts.rationale(lang, "wind_down"), null));
        } else if ("rest".equals(f.dayType())) {
            order = REST_ORDER;
            rationale.add(entry("rest_day", DashboardTexts.rationale(lang, "rest_day"), null));
        } else {
            order = DEFAULT_ORDER;
        }

        // ---- rules that may highlight and offer, in priority order
        List<Applied> candidates = new ArrayList<>();
        if (f.recoveryMode()) {
            candidates.add(new Applied("recovery_mode", DashboardTexts.rationale(lang, "recovery_mode"),
                f.problem() ? PROBLEM : DAY, f.problem(), cta("open_recovery", lang, f.problem() ? PROBLEM : DAY, null, null),
                List.of()));
        }
        if (f.problem()) {
            candidates.add(new Applied("problem", DashboardTexts.rationale(lang, "problem"), PROBLEM, true,
                cta("open_recovery", lang, PROBLEM, null, null), List.of()));
        }
        if (f.workoutSoon() && !f.recoveryMode()) {
            candidates.add(new Applied("workout_soon", DashboardTexts.rationale(lang, "workout_soon"), DAY, true,
                cta("start_workout", lang, DAY, null, null), List.of()));
        }
        if (f.checkinDue()) {
            candidates.add(new Applied("checkin_due", DashboardTexts.rationale(lang, "checkin_due"), MESSAGE, false,
                cta("open_checkin", lang, MESSAGE, null, null), List.of()));
        }
        for (String[] event : new String[][] {
            {AtlasEventService.DISCOVERY_NEW, "new_discovery", "open_discovery"},
            {AtlasEventService.EXPERIMENT_CLOSED, "experiment_closed", "open_experiment"},
            {AtlasEventService.REVIEW_READY, "review_ready", "open_review"}}) {
            signals.unseen().stream().filter(h -> event[0].equals(h.type())).findFirst().ifPresent(hit -> {
                String label = DashboardTexts.evidenceEvent(lang, event[0]);
                candidates.add(new Applied(event[1], DashboardTexts.rationale(lang, event[1]), LEARNING, true,
                    cta(event[2], lang, LEARNING, hit.objectId(), null), List.of(EvidenceRefs.event(hit.eventId(), label))));
            });
        }
        if (props.routine().streakMilestones().contains(signals.ritualStreak())) {
            candidates.add(new Applied("routine_milestone", DashboardTexts.milestone(lang, signals.ritualStreak()), ROUTINE,
                true, null, signals.ritualFrom() == null ? List.of()
                    : List.of(EvidenceRefs.metric(MetricKey.RITUAL_CLOSED, signals.ritualFrom(), living.date(),
                        DashboardTexts.evidenceDayClose(lang)))));
        }
        if (!living.facts().missingSignals().isEmpty()) {
            candidates.add(new Applied("data_missing", DashboardTexts.rationale(lang, "data_missing"), MESSAGE, false,
                cta("log_missing", lang, MESSAGE, null, f.missingSignals()), List.of()));
        }

        List<String> highlights = new ArrayList<>();
        AtlasDashboardCta chosen = null;
        Set<String> appliedCodes = new LinkedHashSet<>();
        for (Applied c : candidates) {
            boolean takesHighlight = c.highlight() && !hidden.containsKey(c.moduleId())
                && !highlights.contains(c.moduleId()) && highlights.size() < MAX_HIGHLIGHTS;
            boolean takesCta = c.cta() != null && chosen == null && !hidden.containsKey(c.cta().getModuleId());
            if (!takesHighlight && !takesCta) {
                continue;
            }
            if (takesHighlight) {
                highlights.add(c.moduleId());
            }
            if (takesCta) {
                chosen = c.cta();
            }
            appliedCodes.add(c.code());
            rationale.add(entry(c.code(), c.text(), c.moduleId()));
            c.evidence().forEach(evidence::add);
        }
        if (rationale.isEmpty()) {
            rationale.add(entry("default_order", DashboardTexts.rationale(lang, "default_order"), null));
        }
        String urgency = appliedCodes.contains("recovery_mode") || appliedCodes.contains("problem") || f.recoveryMode()
            || f.problem() ? "high"
            : appliedCodes.contains("workout_soon") || appliedCodes.contains("checkin_due") ? "medium"
            : appliedCodes.isEmpty() ? "none" : "low";
        return build(living, order, hidden, highlights, chosen, rationale, evidence, true, urgency);
    }

    private static AtlasDashboardDecision build(LivingState living, List<String> order, Map<String, String> hidden,
                                                List<String> highlights, AtlasDashboardCta cta,
                                                List<AtlasDashboardRationale> rationale, EvidenceBag evidence,
                                                boolean personalised, String urgency) {
        Map<String, String> reasons = new LinkedHashMap<>(hidden);
        for (AtlasDashboardRationale r : rationale) {
            if (r.getModuleId() != null && highlights.contains(r.getModuleId())) {
                reasons.putIfAbsent(r.getModuleId(), r.getCode());
            }
        }
        List<AtlasDashboardModule> modules = new ArrayList<>();
        for (String id : DEFAULT_ORDER) {
            modules.add(AtlasDashboardModule.builder().id(id).visible(!hidden.containsKey(id)).core(CORE.contains(id))
                .reason(reasons.get(id)).build());
        }
        List<String> sectionOrder = order.stream().filter(id -> !hidden.containsKey(id)).toList();
        String context = living.primaryContext();
        String id = decisionId(living, sectionOrder, hidden, highlights, cta, rationale, personalised, urgency, context);
        return AtlasDashboardDecision.builder()
            .schemaVersion(SCHEMA_VERSION).decisionVersion(DECISION_VERSION).decisionId(id).date(living.date())
            .personalised(personalised).modules(modules).sectionOrder(new ArrayList<>(sectionOrder))
            .highlightedModules(new ArrayList<>(highlights)).primaryCta(cta).suggestedContext(context).urgency(urgency)
            .rationale(rationale).evidenceRefs(evidence.all()).computedAt(utc(living.updatedAt()))
            .expiresAt(utc(living.facts().today() ? earlier(living.facts().nextPhaseBoundary(), living.validUntil())
                : living.validUntil()))
            .build();
    }

    private static Instant earlier(Instant a, Instant b) {
        return a.isBefore(b) ? a : b;
    }

    /** A name-based UUID over what the decision says (never its timestamps), so equal inputs give equal ids. */
    private static String decisionId(LivingState living, List<String> sectionOrder, Map<String, String> hidden,
                                     List<String> highlights, AtlasDashboardCta cta,
                                     List<AtlasDashboardRationale> rationale, boolean personalised, String urgency,
                                     String context) {
        StringBuilder canon = new StringBuilder()
            .append("v").append(DECISION_VERSION).append('|').append(living.date()).append('|').append(living.facts().lang())
            .append('|').append(personalised).append('|').append(String.join(",", sectionOrder))
            .append('|').append(String.join(",", hidden.keySet())).append('|').append(String.join(",", highlights))
            .append('|').append(urgency).append('|').append(context).append('|');
        if (cta != null) {
            canon.append(cta.getKind()).append(':').append(cta.getObjectId()).append(':').append(cta.getSignals());
        }
        canon.append('|');
        rationale.forEach(r -> canon.append(r.getCode()).append('@').append(r.getModuleId()).append(';'));
        return UUID.nameUUIDFromBytes(canon.toString().getBytes(StandardCharsets.UTF_8)).toString();
    }

    private static AtlasDashboardRationale entry(String code, String text, String moduleId) {
        return AtlasDashboardRationale.builder().code(code).text(text).moduleId(moduleId).build();
    }

    private static AtlasDashboardCta cta(String kind, String lang, String moduleId, UUID objectId, List<String> signals) {
        return AtlasDashboardCta.builder().id("cta-" + kind).kind(kind).label(DashboardTexts.cta(lang, kind))
            .moduleId(moduleId).objectId(objectId).signals(signals == null ? null : new ArrayList<>(signals)).build();
    }

    private static OffsetDateTime utc(Instant instant) {
        return OffsetDateTime.ofInstant(instant, ZoneOffset.UTC);
    }
}
