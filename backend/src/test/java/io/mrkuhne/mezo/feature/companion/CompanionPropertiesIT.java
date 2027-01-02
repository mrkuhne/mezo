package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.config.CompanionProperties;
import io.mrkuhne.mezo.feature.companion.config.LlmProvider;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.feature.llmlog.entity.CallKind;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import jakarta.validation.Validator;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

class CompanionPropertiesIT extends AbstractIntegrationTest {

    @Autowired private CompanionProperties properties;
    @Autowired private Validator validator;

    @Test
    void testLlmConfig_shouldBindModelTiersFromYaml_whenContextStarts() {
        assertThat(properties.llm().gemini().chatModel()).isEqualTo("gemini-2.5-flash");
        assertThat(properties.llm().gemini().smartModel()).isEqualTo("gemini-2.5-pro");
        assertThat(properties.llm().openai().chatModel()).isEqualTo("gpt-6-luna");
        assertThat(properties.llm().openai().smartModel()).isEqualTo("gpt-6.1-terra");
        assertThat(properties.llm().openai().requestTimeouts())
            .containsOnly(java.util.Map.entry("recipe_breakdown", java.time.Duration.ofSeconds(150)),
                java.util.Map.entry("recipe_card", java.time.Duration.ofSeconds(30)),
                java.util.Map.entry("meal_draft", java.time.Duration.ofSeconds(45)));
    }

    /** mezo-r36n9.503: the chat rules tuned for Claude belong to Claude alone; the other providers' prompts stay as measured. */
    @Test
    void testLlmConfig_shouldGiveOnlyClaudeItsOwnChatRules_whenContextStarts() {
        assertThat(properties.llm().openai().chatStyle()).isNull();
        assertThat(properties.llm().openai().plannerStyle()).isNull();
        assertThat(properties.llm().gemini().chatStyle()).isNull();
        assertThat(properties.llm().gemini().plannerStyle()).isNull();
        // mezo-r36n9.534: the per-function instruction map is Claude's alone, now and after tuning
        assertThat(properties.llm().openai().featureStyles()).isEmpty();
        assertThat(properties.llm().gemini().featureStyles()).isEmpty();
        assertThat(properties.llm().claude().featureStyles()).hasSize(53)
            .containsKeys("day_review/narrate", "meal_coach/verdict", "companion_profile/assemble")
            // measured without a gain: these run on the shared prompt alone
            .doesNotContainKeys("companion_chat/stream", "chat_fast_path/classify", "pantry_quick_add/estimate",
                // measured worse: more than half of its answers could not be read (mezo-r36n9.534)
                "companion_hypothesis/critique")
            .allSatisfy((key, text) -> assertThat(text).as(key).isNotBlank().doesNotContain("\n"));
        assertThat(properties.llm().openai().featureModels()).doesNotContainKey("companion_chat/conversation_plan");
        assertThat(properties.llm().claude().chatStyle()).startsWith("[Válaszforma adatkérdésnél]").contains("{{NÉV}}");
        assertThat(properties.llm().claude().plannerStyle()).startsWith("[Időablak a lekérésnél]");
        assertThat(properties.llm().claude().featureModels())
            .containsEntry("companion_chat/conversation_plan", "claude-haiku-5-5");
    }

    /** mezo-r36n9.534: three Claude texts misread their own figures on low effort; OpenAI keeps the measured low. */
    /** Two opposite rules for one title: the card's text forbade a question, the model's own note asked for one
     *  (mezo-r36n9.585). Every measured title came back as „Ha …" and stated a link the days did not show. */
    @Test
    void testLlmConfig_shouldAskTheFinderForTheTitleTheCardAccepts_whenContextStarts() {
        String note = properties.llm().claude().featureStyles().get("companion_hypothesis/propose");

        assertThat(io.mrkuhne.mezo.feature.companion.service.HypothesisPipelineService.CARD_WORDING_RULES)
            .contains("állító mondat", "nem kérdés");
        assertThat(note).doesNotContain("title kérdés", "feltételes mondat legyen")
            .contains("A title állító mondat", "lehet, hogy", "két leírt időpont");
    }

    /** Measured 2027-01-02: asked to name every exception, the model made up how many there were. */
    @Test
    void testLlmConfig_shouldLetTheFinderCountOnlyFromTheComputedLine_whenContextStarts() {
        String note = properties.llm().claude().featureStyles().get("companion_hypothesis/propose");

        assertThat(note).doesNotContain("nevezze meg az összes kivételt")
            .contains("csak a SZÁMOLT EGYÜTTÁLLÁSOK sorából írd", "ne írd, hogy hány kivétel van");
    }

    @Test
    void testLlmConfig_shouldRaiseOnlyClaudesEffortForTheThreeDayTexts_whenContextStarts() {
        for (String key : java.util.List.of("boop_brief/verdicts", "meal_coach/verdict", "day_review/narrate")) {
            assertThat(properties.llm().claude().reasoningEffort().features()).containsEntry(key, "high");
            assertThat(properties.llm().openai().reasoningEffort().features()).containsEntry(key, "low");
        }
        assertThat(properties.llm().claude().requestTimeouts())
            .containsEntry("meal_coach", java.time.Duration.ofSeconds(75));
        assertThat(properties.llm().openai().requestTimeouts()).doesNotContainKey("meal_coach");
    }

    /** mezo-r36n9.570 (owner, 2026-12-28): two measured functions run one model up on Claude; the rest and OpenAI stay. */
    @Test
    void testLlmConfig_shouldRunTheDayReviewOneModelUp_whenContextStarts() {
        assertThat(properties.llm().claude().featureModels())
            .containsEntry("day_review/narrate", "claude-sonnet-5-5")
            .containsEntry("proactive_feed", "claude-sonnet-5-5")
            // mezo-r36n9.574: the evening message is back on the feed's own model, for its price.
            .doesNotContainKeys("proactive_feed/evening", "day_review", "meal_coach/verdict", "character/skeptic");
        assertThat(properties.llm().openai().featureModels())
            .doesNotContainKeys("day_review/narrate");
    }

    /** mezo-r36n9.486: the bracketed "feature/operation" keys survive binding with their slash intact. */
    @Test
    void testLlmConfig_shouldBindThePerOperationEffortKeys_whenContextStarts() {
        assertThat(properties.llm().openai().reasoningEffort().features())
            .containsEntry("boop_brief/verdicts", "low")
            .containsEntry("meal_coach/verdict", "low")
            .containsEntry("day_review/narrate", "low")
            .containsEntry("character/propose", "low")
            .containsEntry("character/monthly", "low")
            .containsEntry("companion_chat/follow_ups", "low")
            .containsEntry("companion_chat/council_attribution", "low")
            .doesNotContainKey("companion_chat/answer_attribution")
            .doesNotContainKey("character")
            .doesNotContainKey("companion_chat");
    }

    /** mezo-ozri.2: the shipped default stays Gemini — flipping providers is a YAML edit, not a deploy. */
    @Test
    void testLlmConfig_shouldDefaultToTheGeminiProvider_whenContextStarts() {
        assertThat(properties.llm().provider()).isEqualTo(LlmProvider.GEMINI);
    }

    /** ADR 0059: images use the active provider; audio still needs Gemini's endpoint. */
    @Test
    void testLlmConfig_shouldPinAudioOnlyToGemini_whenContextStarts() {
        assertThat(properties.llm().perCallKind())
            .containsEntry(CallKind.TRANSCRIBE, LlmProvider.GEMINI)
            .doesNotContainKey(CallKind.VISION);
    }

    @Test
    void testChatConfig_shouldBindWindowAndTitleFromYaml_whenContextStarts() {
        assertThat(properties.chat().historyWindow()).isEqualTo(20);
        assertThat(properties.chat().titleMaxChars()).isEqualTo(80);
    }

    @Test
    void testSnapshotConfig_shouldBindWindowsFromYaml_whenContextStarts() {
        assertThat(properties.snapshot().digestDays()).isEqualTo(7);
        assertThat(properties.snapshot().peopleMaxPersons()).isEqualTo(12);
    }

    @Test
    void testFactsConfig_shouldBindPromptCapFromYaml_whenContextStarts() {
        assertThat(properties.facts().promptCap()).isEqualTo(200);
        assertThat(properties.facts().patternAckDays()).isEqualTo(3);
    }

    @Test
    void testExtractionConfig_shouldBindFromYaml_whenContextStarts() {
        assertThat(properties.extraction().enabled()).isTrue();
        assertThat(properties.extraction().maxCandidatesPerTurn()).isEqualTo(3);
    }

    @Test
    void testAdvisorsConfig_shouldBindFromYaml_whenContextStarts() {
        assertThat(properties.advisors().enabled()).isTrue();
        assertThat(properties.advisors().maxRetries()).isEqualTo(1);
        assertThat(properties.advisors().rxTerms()).contains("retatrutid", "reta");
        // mezo-rj214.7 / mezo-q0p5a: a typo'd YAML key would silently never bind, and the check
        // would never fire — assert it actually loads the configured claim terms.
        assertThat(properties.advisors().actionClaimTerms()).contains("felírtam", "naplóztam");
    }

    @Test
    void testEmbeddingConfig_shouldBindModelFromYaml_whenContextStarts() {
        assertThat(properties.embedding().model()).isEqualTo("gemini-embedding-001");
        assertThat(properties.embedding().embedChatTurns()).isTrue();
        assertThat(properties.embedding().embedMaxChars()).isEqualTo(2000);
        assertThat(properties.embedding().embedNotes()).isTrue();
        assertThat(properties.embedding().noteMinChars()).isEqualTo(1);
        assertThat(properties.embedding().noteBatchSize()).isEqualTo(200);
    }

    @Test
    void testSummaryConfig_shouldBindCronAndWindowFromYaml_whenContextStarts() {
        assertThat(properties.summary().cron()).isEqualTo("0 20 2 * * *");
        assertThat(properties.summary().catchUpDays()).isEqualTo(7);
    }

    @Test
    void testRecallConfig_shouldBindRankingKnobsFromYaml_whenContextStarts() {
        assertThat(properties.recall().decayDays()).isEqualTo(90);
        assertThat(properties.recall().maxK()).isEqualTo(5);
        assertThat(properties.recall().minSimilarity()).isEqualTo(0.25);
        assertThat(properties.recall().renderMaxChars()).isEqualTo(300);
    }

    @Test
    void testPatternsConfig_shouldBindCatalogFromYaml_whenContextStarts() {
        assertThat(properties.patterns().cron()).isEqualTo("0 40 2 * * *");
        assertThat(properties.patterns().lookbackDays()).isEqualTo(60);
        assertThat(properties.patterns().minN()).isEqualTo(8);
        assertThat(properties.patterns().minGroupN()).isEqualTo(3);
        assertThat(properties.patterns().reinforceCooldownDays()).isEqualTo(7);
        assertThat(properties.patterns().loadGymKgPerMin()).isEqualTo(100); // V3.4 derivált terhelés-skála
        assertThat(properties.patterns().pairs()).hasSize(53); // V3.4 katalógus (8 v1 + 21 új) + 16 check-in 2.0 (mezo-ck2 15 + follow-up B: +day-score, meal-score→nova4) + 8 óra/kapacitás (mezo-r36n9.321)
        assertThat(properties.patterns().pairs())
                .allSatisfy(p -> assertThat(p.mechanism()).isNotBlank()); // mezo-18bx: miért figyeljük
        assertThat(properties.patterns().pairs().getFirst().key())
                .isEqualTo("sleep-quality~next-day-training-rpe");
        assertThat(properties.patterns().pairs().getFirst().metricA())
                .isEqualTo(io.mrkuhne.mezo.feature.companion.service.MetricKey.SLEEP_QUALITY);
        // wake-date re-lag (mezo-ck2.9): the night's own sleep_log.date IS the training day
        assertThat(properties.patterns().pairs().getFirst().lagDays()).isEqualTo(0);
    }

    /**
     * Check-in 2.0 (mezo-ck2): every pair's two metrics resolve to a correlatable {@code MetricKey}
     * (a misspelt wire key would bind to null or fail the context), keys stay unique, and the new
     * check-in pairs are wired to the series they name.
     */
    @Test
    void testPatternsConfig_shouldResolveEveryPairMetric_whenCatalogLoads() {
        var pairs = properties.patterns().pairs();
        assertThat(pairs).allSatisfy(p -> {
            assertThat(p.metricA()).as(p.key()).isNotNull();
            assertThat(p.metricB()).as(p.key()).isNotNull();
            assertThat(p.metricA().correlatable()).as(p.key()).isTrue();
            assertThat(p.metricB().correlatable()).as(p.key()).isTrue();
        });
        assertThat(pairs).extracting(CompanionProperties.PatternPair::key).doesNotHaveDuplicates();

        java.util.Map<String, CompanionProperties.PatternPair> byKey = pairs.stream()
                .collect(java.util.stream.Collectors.toMap(CompanionProperties.PatternPair::key, p -> p));
        assertThat(byKey.get("sleep-duration~checkin-rested").metricB())
                .isEqualTo(MetricKey.CHECKIN_RESTED);
        // sleep_log.date is the wake-up morning: lag 0 = the day after the night (follow-up B).
        assertThat(byKey.get("sleep-duration~checkin-craving").lagDays()).isEqualTo(0);
        assertThat(byKey).doesNotContainKeys("sleep-duration~next-day-checkin-craving", "meal-score~checkin-digestion");
        assertThat(byKey.get("gym-workload~next-day-checkin-soreness").metricB())
                .isEqualTo(MetricKey.CHECKIN_SORENESS);
        assertThat(byKey.get("gym-workload~next-day-checkin-soreness").lagDays()).isEqualTo(1);
        assertThat(byKey.get("checkin-mood~checkin-day").metricA()).isEqualTo(MetricKey.CHECKIN_MOOD);
        assertThat(byKey.get("checkin-mood~checkin-day").metricB()).isEqualTo(MetricKey.CHECKIN_DAY);
        assertThat(byKey.get("social-mentions~checkin-connection").metricB())
                .isEqualTo(MetricKey.CHECKIN_CONNECTION);
        assertThat(byKey.get("nova4-kcal~checkin-digestion").metricA()).isEqualTo(MetricKey.NOVA4_KCAL_PCT);
        assertThat(byKey.get("nova4-kcal~checkin-digestion").metricB()).isEqualTo(MetricKey.CHECKIN_DIGESTION);
        assertThat(byKey.get("day-score~checkin-day").metricA()).isEqualTo(MetricKey.DAY_SCORE);
        assertThat(byKey.get("day-score~checkin-day").metricB()).isEqualTo(MetricKey.CHECKIN_DAY);
        assertThat(byKey.get("day-score~checkin-day").lagDays()).isEqualTo(0);
        // mezo-r36n9.321: the watch and the day capacity join the catalogue
        assertThat(byKey.get("steps~next-sleep-quality").metricA()).isEqualTo(MetricKey.STEPS);
        assertThat(byKey.get("steps~next-sleep-quality").lagDays()).isEqualTo(1);
        assertThat(byKey.get("combined-load~next-day-resting-hr").metricB()).isEqualTo(MetricKey.RESTING_HR);
        assertThat(byKey.get("hrv-ms~checkin-energy").metricA()).isEqualTo(MetricKey.HRV_MS);
        assertThat(byKey.get("day-capacity-load~training-rpe").metricA()).isEqualTo(MetricKey.DAY_CAPACITY_LOAD);
        // the capacity scales with the morning energy, so load ~ energy would be circular
        assertThat(byKey).containsKey("day-capacity-load~checkin-stress")
                .doesNotContainKey("day-capacity-load~checkin-energy");
        assertThat(byKey).containsKeys("sleep-quality~checkin-rested", "checkin-stress~checkin-craving",
                "daily-protein~checkin-hunger", "meal-score~checkin-craving",
                "training-monotony~checkin-motivation", "sleep-quality~checkin-motivation",
                "social-mentions~checkin-mood", "habits-done~checkin-mood", "daily-xp~checkin-mood");
    }

    @Test
    void testPatternsConfig_shouldRejectGroupMinimumBelowThree_whenValidated() {
        CompanionProperties.Patterns configured = properties.patterns();
        CompanionProperties.Patterns invalid = new CompanionProperties.Patterns(
                configured.cron(), configured.lookbackDays(), configured.minN(), 2,
                configured.reinforceCooldownDays(), configured.loadGymKgPerMin(), configured.pairs());

        assertThat(validator.validate(invalid))
                .anySatisfy(violation ->
                        assertThat(violation.getPropertyPath().toString()).isEqualTo("minGroupN"));
    }

    @Test
    void testHypothesesConfig_shouldBindLoopKnobsFromYaml_whenContextStarts() {
        // S2 (mezo-eq85.2): cron + max-per-run moved to mezo.companion.reflection — only the two
        // critique thresholds (what SURVIVES, not when it runs) stay on the hypotheses block
        assertThat(properties.hypotheses().keepThreshold()).isEqualTo(0.75);
        assertThat(properties.hypotheses().reviseThreshold()).isEqualTo(0.50);
    }

    @Test
    void testToolsConfig_shouldBindToolTunablesFromYaml_whenContextStarts() {
        assertThat(properties.tools().maxCallsPerTurn()).isEqualTo(15);
        assertThat(properties.tools().maxWindowDays()).isEqualTo(30);
        assertThat(properties.tools().maxTrendWeeks()).isEqualTo(26);
        assertThat(properties.tools().maxRefsPerTurn()).isEqualTo(10);
    }

    @Test
    void testGraphConfig_shouldBindTraversalAndMaintenanceKnobsFromYaml_whenContextStarts() {
        assertThat(properties.graph().maxHops()).isEqualTo(2);
        assertThat(properties.graph().topK()).isEqualTo(8);
        assertThat(properties.graph().decayFactor()).isEqualTo(0.99);
        assertThat(properties.graph().pruneFloor()).isEqualTo(0.05);
    }
}
