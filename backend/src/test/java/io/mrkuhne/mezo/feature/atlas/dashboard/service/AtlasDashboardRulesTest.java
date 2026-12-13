package io.mrkuhne.mezo.feature.atlas.dashboard.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasDashboardDecision;
import io.mrkuhne.mezo.api.dto.AtlasDashboardModule;
import io.mrkuhne.mezo.api.dto.AtlasDashboardRationale;
import io.mrkuhne.mezo.api.dto.AtlasUncertainty;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.atlas.dashboard.config.DashboardProperties;
import io.mrkuhne.mezo.feature.atlas.living.service.LivingState;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.Test;

/** The pure dashboard rules over hand-built living states: every rule on and off, and the invariants of every combination. */
class AtlasDashboardRulesTest {

    private static final DashboardProperties PROPS = new DashboardProperties(
        new DashboardProperties.Routine(List.of(3, 7, 14, 30, 60, 100)), new DashboardProperties.Events(7));
    private static final LocalDate DAY = LocalDate.of(2026, 12, 14);
    private static final Instant NOW = Instant.parse("2026-12-14T09:00:00Z");
    private static final Set<String> ALLOWLIST = Set.of("problem", "message", "learning", "day", "habits", "routine", "experts", "timeline");
    private static final Set<String> CORE = Set.of("problem", "message", "day", "timeline");

    private record Flags(boolean today, String phase, String dayType, boolean recovery, boolean problem, boolean soon,
                         boolean checkin, boolean missing) {
    }

    private static LivingState living(Flags f) {
        LivingState.Facts facts = new LivingState.Facts(f.today(), "en", f.dayType(), f.recovery(), f.problem(), f.soon(),
            f.soon() ? 30 : null, false, f.checkin(), f.checkin() ? LocalTime.of(10, 0) : null,
            f.missing() ? List.of("sleep", "meals") : List.of(), NOW.plusSeconds(3600), NOW.plusSeconds(7200));
        return new LivingState(DAY, "morning", f.phase(), "unknown", "unknown", "unknown", "idle", "none", "steady", "calm",
            "gentle", new LivingState.Progress(0, 0, 0), null, 0.5,
            AtlasUncertainty.builder().level("insufficient").build(), List.of(), NOW, NOW.plusSeconds(1800), facts);
    }

    private static LivingState training() {
        return living(new Flags(true, "day", "training", false, false, false, false, false));
    }

    private static DashboardSignals.Hit hit(String type) {
        return new DashboardSignals.Hit(UUID.randomUUID(), type, UUID.randomUUID(), NOW);
    }

    private static DashboardSignals signals(int streak, String... types) {
        List<DashboardSignals.Hit> hits = new ArrayList<>();
        for (String type : types) {
            hits.add(hit(type));
        }
        return new DashboardSignals(hits, streak, streak > 0 ? DAY.minusDays(streak - 1L) : null);
    }

    private static AtlasDashboardDecision decide(LivingState s, DashboardSignals g, boolean pref) {
        return DashboardRules.decide(s, g, pref, PROPS);
    }

    // ------------------------------------------------------------------ the default and each rule

    @Test
    void testDecide_shouldGiveTheDefaultOrderWithNoHighlightsAndNoCta_whenNothingApplies() {
        AtlasDashboardDecision d = decide(training(), DashboardSignals.none(), true);

        assertThat(d.getSectionOrder()).containsExactly("problem", "message", "learning", "day", "habits", "routine", "experts", "timeline");
        assertThat(d.getPersonalised()).isTrue();
        assertThat(d.getHighlightedModules()).isEmpty();
        assertThat(d.getPrimaryCta()).isNull();
        assertThat(d.getUrgency()).isEqualTo("none");
        assertThat(d.getRationale()).extracting(AtlasDashboardRationale::getCode).containsExactly("default_order");
    }

    @Test
    void testDecide_shouldHighlightDayAndOfferTheWorkout_whenAWorkoutIsSoon() {
        LivingState s = living(new Flags(true, "day", "training", false, false, true, false, false));

        AtlasDashboardDecision d = decide(s, DashboardSignals.none(), true);

        assertThat(d.getHighlightedModules()).containsExactly("day");
        assertThat(d.getPrimaryCta().getKind()).isEqualTo("start_workout");
        assertThat(d.getUrgency()).isEqualTo("medium");
        assertThat(d.getSectionOrder()).containsExactly("problem", "message", "learning", "day", "habits", "routine", "experts", "timeline");
        assertThat(d.getRationale()).anyMatch(r -> r.getCode().equals("workout_soon") && "day".equals(r.getModuleId()));
    }

    @Test
    void testDecide_shouldOfferTheCheckin_whenOneIsDue() {
        AtlasDashboardDecision d = decide(living(new Flags(true, "day", "training", false, false, false, true, false)),
            DashboardSignals.none(), true);

        assertThat(d.getPrimaryCta().getKind()).isEqualTo("open_checkin");
        assertThat(d.getHighlightedModules()).isEmpty();
        assertThat(d.getUrgency()).isEqualTo("medium");
    }

    @Test
    void testDecide_shouldOfferLoggingTheMissingSignals_whenDataIsMissing() {
        AtlasDashboardDecision d = decide(living(new Flags(true, "day", "training", false, false, false, false, true)),
            DashboardSignals.none(), true);

        assertThat(d.getPrimaryCta().getKind()).isEqualTo("log_missing");
        assertThat(d.getPrimaryCta().getSignals()).containsExactly("sleep", "meals");
        assertThat(d.getUrgency()).isEqualTo("low");
    }

    @Test
    void testDecide_shouldHighlightTheRoutine_whenTheStreakIsAMilestone() {
        AtlasDashboardDecision milestone = decide(training(), signals(7), true);
        AtlasDashboardDecision none = decide(training(), signals(6), true);

        assertThat(milestone.getHighlightedModules()).containsExactly("routine");
        assertThat(milestone.getPrimaryCta()).isNull();
        assertThat(milestone.getEvidenceRefs()).anyMatch(e -> e.getId().startsWith("metric:RITUAL_CLOSED:"));
        assertThat(none.getHighlightedModules()).isEmpty();
    }

    @Test
    void testDecide_shouldHighlightLearningAndOpenTheObject_whenAnUnseenEventExists() {
        for (String[] row : new String[][] {
            {AtlasEventService.DISCOVERY_NEW, "new_discovery", "open_discovery"},
            {AtlasEventService.EXPERIMENT_CLOSED, "experiment_closed", "open_experiment"},
            {AtlasEventService.REVIEW_READY, "review_ready", "open_review"}}) {
            DashboardSignals g = signals(0, row[0]);
            AtlasDashboardDecision d = decide(training(), g, true);

            assertThat(d.getHighlightedModules()).containsExactly("learning");
            assertThat(d.getPrimaryCta().getKind()).isEqualTo(row[2]);
            assertThat(d.getPrimaryCta().getObjectId()).isEqualTo(g.unseen().getFirst().objectId());
            assertThat(d.getRationale()).anyMatch(r -> r.getCode().equals(row[1]));
            assertThat(d.getEvidenceRefs()).anyMatch(e -> e.getId().startsWith("event:"));
        }
    }

    @Test
    void testDecide_shouldUseTheRestOrder_whenTheDayHasNothingPlanned() {
        AtlasDashboardDecision d = decide(living(new Flags(true, "day", "rest", false, false, false, false, false)),
            DashboardSignals.none(), true);

        assertThat(d.getSectionOrder()).containsExactly("problem", "message", "day", "routine", "habits", "learning", "experts", "timeline");
        assertThat(d.getRationale()).anyMatch(r -> r.getCode().equals("rest_day"));
    }

    @Test
    void testDecide_shouldUseTheEveningOrder_whenTheDayWindsDown() {
        AtlasDashboardDecision d = decide(living(new Flags(true, "wind_down", "training", false, false, false, false, false)),
            DashboardSignals.none(), true);

        assertThat(d.getSectionOrder()).containsExactly("problem", "message", "routine", "day", "habits", "timeline", "learning", "experts");
        assertThat(d.getRationale()).anyMatch(r -> r.getCode().equals("wind_down"));
    }

    @Test
    void testDecide_shouldKeepItCalmWithoutPerformancePrompts_whenInRecoveryMode() {
        LivingState s = living(new Flags(true, "day", "recovery", true, true, true, false, true));

        AtlasDashboardDecision d = decide(s, signals(0, AtlasEventService.DISCOVERY_NEW), true);

        assertThat(d.getSectionOrder()).containsExactly("problem", "message", "day", "routine", "habits", "timeline");
        assertThat(d.getModules()).filteredOn(m -> !m.getVisible()).extracting(AtlasDashboardModule::getId)
            .containsExactlyInAnyOrder("learning", "experts");
        assertThat(d.getPrimaryCta().getKind()).isEqualTo("open_recovery");
        assertThat(d.getHighlightedModules()).containsExactly("problem");
        assertThat(d.getUrgency()).isEqualTo("high");
    }

    @Test
    void testDecide_shouldReadTheOnlyThingThatBelongsToThatDay_whenTheDateIsInThePast() {
        LivingState s = living(new Flags(false, "wind_down", "training", false, false, false, false, false));

        AtlasDashboardDecision d = decide(s, signals(7, AtlasEventService.DISCOVERY_NEW), true);

        assertThat(d.getPersonalised()).isFalse();
        assertThat(d.getSectionOrder()).containsExactly("problem", "message", "day", "timeline");
        assertThat(d.getHighlightedModules()).isEmpty();
        assertThat(d.getPrimaryCta()).isNull();
        assertThat(d.getRationale()).extracting(AtlasDashboardRationale::getCode).containsExactly("past_day");
    }

    @Test
    void testDecide_shouldGiveTheDefaultOrderAndOnlyASafetyCta_whenPersonalisationIsOff() {
        LivingState soon = living(new Flags(true, "wind_down", "rest", false, false, true, true, true));
        AtlasDashboardDecision off = decide(soon, signals(7, AtlasEventService.DISCOVERY_NEW), false);

        assertThat(off.getPersonalised()).isFalse();
        assertThat(off.getSectionOrder()).containsExactly("problem", "message", "learning", "day", "habits", "routine", "experts", "timeline");
        assertThat(off.getHighlightedModules()).isEmpty();
        assertThat(off.getPrimaryCta()).isNull();
        assertThat(off.getRationale()).extracting(AtlasDashboardRationale::getCode).containsExactly("personalisation_off");

        AtlasDashboardDecision safe = decide(living(new Flags(true, "day", "recovery", true, false, false, false, false)),
            DashboardSignals.none(), false);
        assertThat(safe.getPrimaryCta().getKind()).isEqualTo("open_recovery");
        assertThat(safe.getRationale()).extracting(AtlasDashboardRationale::getCode).contains("personalisation_off", "recovery_mode");
    }

    @Test
    void testDecide_shouldKeepAtMostTwoHighlightsAndOneCta_whenManyRulesApply() {
        LivingState s = living(new Flags(true, "day", "training", false, false, true, true, true));

        AtlasDashboardDecision d = decide(s, signals(7, AtlasEventService.DISCOVERY_NEW, AtlasEventService.REVIEW_READY), true);

        assertThat(d.getHighlightedModules()).hasSize(2).containsExactly("day", "learning");
        assertThat(d.getPrimaryCta().getKind()).isEqualTo("start_workout");
    }

    // ------------------------------------------------------------------ identity

    @Test
    void testDecide_shouldGiveTheSameIdForTheSameInputsAndAnotherOne_whenAnEventChangesTheHighlights() {
        DashboardSignals event = signals(0, AtlasEventService.DISCOVERY_NEW);

        String first = decide(training(), event, true).getDecisionId();
        String again = decide(training(), event, true).getDecisionId();
        String changed = decide(training(), DashboardSignals.none(), true).getDecisionId();

        assertThat(again).isEqualTo(first);
        assertThat(changed).isNotEqualTo(first);
    }

    @Test
    void testDecide_shouldKeepTheOrderWhenAnEventArrivesButChangeItAtAPhaseBoundary() {
        List<String> before = decide(training(), DashboardSignals.none(), true).getSectionOrder();
        List<String> withEvent = decide(training(), signals(0, AtlasEventService.DISCOVERY_NEW), true).getSectionOrder();
        List<String> evening = decide(living(new Flags(true, "wind_down", "training", false, false, false, false, false)),
            DashboardSignals.none(), true).getSectionOrder();

        assertThat(withEvent).isEqualTo(before);
        assertThat(evening).isNotEqualTo(before);
    }

    // ------------------------------------------------------------------ every combination

    @Test
    void testDecide_shouldNeverHideACoreModuleAndAlwaysExplain_whenEveryRuleCombinationIsTried() {
        String[] phases = {"rise", "day", "wind_down"};
        String[] dayTypes = {"training", "rest", "recovery"};
        String[][] eventSets = {{}, {AtlasEventService.DISCOVERY_NEW}, {AtlasEventService.EXPERIMENT_CLOSED},
            {AtlasEventService.REVIEW_READY}, {AtlasEventService.DISCOVERY_NEW, AtlasEventService.EXPERIMENT_CLOSED,
            AtlasEventService.REVIEW_READY}};
        int combinations = 0;
        for (boolean today : new boolean[] {true, false}) {
            for (String phase : phases) {
                for (String dayType : dayTypes) {
                    for (int mask = 0; mask < 16; mask++) {
                        for (String[] events : eventSets) {
                            for (int streak : new int[] {0, 7}) {
                                for (boolean pref : new boolean[] {true, false}) {
                                    boolean recovery = "recovery".equals(dayType);
                                    Flags f = new Flags(today, phase, dayType, recovery, (mask & 1) != 0, (mask & 2) != 0,
                                        (mask & 4) != 0, (mask & 8) != 0);
                                    assertInvariants(decide(living(f), signals(streak, events), pref), today, pref);
                                    combinations++;
                                }
                            }
                        }
                    }
                }
            }
        }
        assertThat(combinations).isGreaterThan(1000);
    }

    private static void assertInvariants(AtlasDashboardDecision d, boolean today, boolean pref) {
        assertThat(d.getModules()).extracting(AtlasDashboardModule::getId).containsExactly(
            "problem", "message", "learning", "day", "habits", "routine", "experts", "timeline");
        for (AtlasDashboardModule m : d.getModules()) {
            assertThat(m.getCore()).isEqualTo(CORE.contains(m.getId()));
            if (m.getCore()) {
                assertThat(m.getVisible()).as("core module %s", m.getId()).isTrue();
            }
            if (!m.getVisible()) {
                assertThat(m.getReason()).as("hidden %s explained", m.getId()).isNotBlank();
            }
        }
        assertThat(d.getSectionOrder()).isSubsetOf(ALLOWLIST).doesNotHaveDuplicates().containsAll(CORE);
        assertThat(d.getSectionOrder()).containsExactlyElementsOf(d.getSectionOrder().stream().distinct().toList());
        List<String> visible = d.getModules().stream().filter(AtlasDashboardModule::getVisible).map(AtlasDashboardModule::getId).toList();
        assertThat(d.getSectionOrder()).containsExactlyInAnyOrderElementsOf(visible);
        assertThat(d.getHighlightedModules()).hasSizeLessThanOrEqualTo(2).doesNotHaveDuplicates().isSubsetOf(visible);
        for (String highlighted : d.getHighlightedModules()) {
            assertThat(d.getRationale()).as("highlight %s explained", highlighted).anyMatch(r -> highlighted.equals(r.getModuleId()));
        }
        if (d.getPrimaryCta() != null) {
            assertThat(d.getRationale()).as("cta explained").anyMatch(r -> d.getPrimaryCta().getModuleId().equals(r.getModuleId()));
        }
        assertThat(d.getRationale()).isNotEmpty();
        if (!today) {
            assertThat(d.getPersonalised()).isFalse();
            assertThat(d.getPrimaryCta()).isNull();
        }
        if (!(today && pref)) {
            assertThat(d.getHighlightedModules()).isEmpty();
            assertThat(d.getPrimaryCta() == null || "open_recovery".equals(d.getPrimaryCta().getKind())).isTrue();
        }
        if (!d.getPersonalised()) {
            assertThat(d.getSectionOrder().size()).isIn(4, 8);
        }
    }
}
