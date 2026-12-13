# Atlas Intelligence — evaluations

Program: bd `mezo-r36n9.420`, branch `feat/atlas-intelligence`. Answers brief section 20 (tests and evaluations), one row per bullet.
Test names are `Class#method`; every one was checked to exist under `backend/src/test/java/io/mrkuhne/mezo/feature/atlas/`.
"no test" means no test was found; it is a gap, not an oversight.

## 1. What this is and is not

- Every test runs against **synthetic owners** (the seeded test owner or a user created per test by `registerUser` / `UserPopulator`) and a **fake model** (Spring profile `companion-fake`, `FakeCompanionLlm` in `src/main`). No production data, no paid inference, no network.
- The fake model returns **scripted answers**: `[fake-atlas:<text>]` in the prompt, `[fake-atlas-seq:a||b]` for a sequence, `scriptAtlas(marker, answers…)` for a per-prompt script, `[fake-fail]` for a provider failure. Behaviour of the script itself: `AtlasFakeScriptTest`.
- **"AI behavioural evaluation" here is NOT a measurement of a real model.** The fake model is scripted to misbehave (invented number, causal wording, planted instruction, malformed JSON, unsafe proposal) and the test asserts that the server-side guard catches it. It proves the guards work; it says nothing about how often a real model misbehaves or how it words things. Some "evaluations" skip the model altogether and hand the request list a model would produce straight to the composer (`AtlasViewEvalIT`).
- Infrastructure is the existing one: `AbstractIntegrationTest` / `ApiIntegrationTest` (Spring Boot + Testcontainers Postgres), the `*Populator` test data builders, the `ArchitectureTest` (ArchUnit layer rules; it has no Atlas-specific rule, the Atlas packages are held to the generic layer rules).
- Contract fixtures live in `api/fixtures/atlas/**`; the `*FixturesTest` / `*FixturesIT` classes read them strictly into the generated DTOs.
- Counts below are `@Test` / `@ParameterizedTest` methods, not invocations (parameterized methods run more than once).

## 2. How to run

Focused (the Atlas program plus its safety, evidence and number guards):

```bash
cd backend && ./mvnw clean test -Dmezo.test.use-testcontainers=true -Dtest='Atlas*,AgentPlan*,AgentStep*,HealthConcern*,HealthSafety*,NumberCheckTest,EvidenceRefs*,UntrustedContent*,ArchitectureTest'
```

Full suite:

```bash
cd backend && ./mvnw clean test -Dmezo.test.use-testcontainers=true
```

Always `clean`. Never two runs in the same tree at once (a second run corrupts the first). The default fixed-DB mode races and fakes failures; use Testcontainers.

## 3. Inventory

Counts by `grep -cE '^\s*@(Test|ParameterizedTest)'`. Abstract bases and support classes (`AbstractAgentPlanIT`, `AtlasAgentTest` annotation, `AbstractAtlasViewIT`, `AbstractAtlasViewChatIT`, `AtlasTwinITBase`, `AtlasW4Support`, `AtlasLivingClockConfig`, `VisionApiTestBase`, `VisionTestFiles`, `ImportProposalPopulator`, `Agent*Handler`) hold no tests and are not counted.

### core (16 classes, 121 methods)

| Class | N | Covers |
|---|---|---|
| AtlasBlocksTest | 5 | block payload to map, ISO days, gaps, declared block types |
| AtlasFakeScriptTest | 5 | the scripted fake model itself (order, repeat, image sentinel) |
| AtlasTurnGuidanceServiceTest | 4 | guidance collection: order, failing capability skipped, length cap |
| AtlasBlockRequestTest | 7 | tolerant reading of model-supplied params (text, int, date, uuid, flag) |
| AtlasCoreApiIT | 6 | events API: paging, 400 on bad limit, seen, per-user isolation, 401, stats owner-only |
| EvidenceRefsTest | 6 | evidence id shapes, parse round trip, malformed ids, de-duplication |
| AtlasEventListenerIT | 3 | domain events become one Atlas event; listener never fails the caller |
| AtlasBlockComposerIT | 16 | the validation gate every block passes: schema, markup, evidence ids, caps, refusals |
| AtlasDataUseServiceIT | 5 | per-domain data-use switches, fail-closed, per-owner |
| AtlasEventServiceIT | 7 | event log: idempotent key, per-owner, paging, window, seen |
| AtlasInferenceIT | 12 | model call wrapper: validate, repair lap, invalid, unavailable, images, stats |
| AtlasPreferenceServiceIT | 6 | stored preferences: fallback, round trip, replace, isolation, bad key |
| AtlasStatsTest | 26 | statistics: mean/median/sd/z, baseline, slope, outliers, partial correlation, CI, Benjamini-Hochberg |
| AtlasUncertaintyRulesTest | 7 | uncertainty level from sample size and coverage |
| AtlasTextGuardTest | 5 | plain-prose guard: markup, script, data URLs, control chars, length |
| UntrustedContentTest | 4 | fencing untrusted text as data, delimiter injection |

### view (8 classes, 59 methods)

| Class | N | Covers |
|---|---|---|
| AtlasViewApiIT | 8 | `/api/atlas/views`: blocks from owner data, partial refusal, 400/401/404, isolation, kinds, metrics |
| AtlasViewChatIT | 6 | `show_view` tool in a chat turn attaches typed blocks, history keeps them, guidance |
| AtlasViewChatSwitchOffIT | 1 | chat answers as before when the view switch is off |
| AtlasViewHabitOffIT | 1 | the server starts and a day view answers with the old habit feature switched off |
| AtlasViewEvalIT | 6 | bad model requests end as refusals (see section 5) |
| AtlasViewFixturesTest | 2 | view fixtures parse strictly and pass the validator |
| AtlasViewResolverIT | 23 | every block resolver against seeded data: gaps, baselines, caps, switched-off domains |
| AtlasViewTextGuardIT | 9 | free-text blocks: unsourced numbers, causal wording, markup, dose/diagnosis advice |
| NumberCheckTest | 4 | unsourced-number detector: formatting, rounding at own precision, dates/times |

### living (4 classes, 25 methods) and dashboard (3 classes, 37 methods)

| Class | N | Covers |
|---|---|---|
| AtlasLivingApiIT | 5 | living-state API: owner, past day, 400 future/malformed, 401, isolation |
| AtlasLivingFixturesTest | 2 (param.) | 5 living + 6 dashboard fixture files match the contract |
| AtlasLivingStateIT | 15 | state machine (pre/in/post workout, rest, recovery, check-in due), baseline, no model call |
| AtlasLivingRulesTest | 4 | time-of-day / day-phase boundary minutes, visual mood, load state |
| AtlasDashboardApiIT | 6 | decision API: rationale, preference round trip, 400, 401, per-user preference/events |
| AtlasDashboardIT | 16 | decision rules over real data: order, highlights, CTA, events, recovery, personalisation off, isolation, no model |
| AtlasDashboardRulesTest | 15 | pure decision rules incl. every rule combination keeps core modules and a rationale |

### twin (4 classes, 32 methods) and discovery (5 classes, 23 methods) and experiment (4 classes, 32 methods)

| Class | N | Covers |
|---|---|---|
| AtlasTwinOverviewIT | 11 | twin categories and provenance, absent fields stay absent, links, filters, isolation, 400/401/404 |
| AtlasTwinActionsIT | 12 | per-node actions go through the owning services; foreign node refused |
| AtlasTwinDataUseIT | 5 | data-use switches withhold nodes (and say which category) |
| AtlasTwinFixturesTest | 4 | twin fixtures deserialize against the contract |
| AtlasDiscoveryApiIT | 13 | discoveries list/detail/feedback, exploratory label, hidden duplicates, 401/404 |
| AtlasDiscoveryNarrationIT | 4 | optional model rewording accepted or rejected (cause, invented number, unavailable) |
| AtlasDiscoveryNarrationOffIT | 1 | no model call when narration is off |
| AtlasDiscoveryExperimentOffIT | 1 | the server starts with personal experiments switched off alone; the list answers, the experiment draft is refused |
| AtlasDiscoveryStatsIT | 3 | confounder flagged / not flagged; a pair too weak to list still counts in the correction |
| AtlasW4FixturesIT | 4 | discovery, experiment draft and result fixtures match the contract |
| AtlasExperimentApiIT | 20 | experiment life cycle: start, observe, abort, decide, result verdicts (incl. inconclusive when it could be chance), no values with the data category off, extension limit, confounders, foreign read-only, 401/404 |
| AtlasExperimentSafetyIT | 4 | experiment safety screen (both languages), recovery period |
| AtlasExperimentStatsTest | 5 | Cliff's delta, effect bands, verdict rules, outlier removal |
| AtlasExperimentTextIT | 7 | free-text experiment to draft: bounds, fenced input, injection, 503 |

### agent (5 classes, 28 methods) and safety (4 classes, 19 methods) and interaction (1 class, 12 methods)

| Class | N | Covers |
|---|---|---|
| AgentPlanProposalIT | 9 | plan validation: types, dependencies, counts, indices, step field path, guard flag |
| AgentPlanExecutionIT | 14 | confirm once, concurrent confirm, failure/skip, retry (re-validated, re-guarded against the real water rule, refused after the undo window), undo order, undo window, changed-since, crash recovery |
| AgentPlanApiIT | 4 | plan view API: confirm/fail/retry, foreign 404, 401, bad id |
| AgentPlanFixturesTest | 3 | plan fixtures deserialize strictly and keep the plan rules |
| AgentStepRegistryIT | 1 | step registry matches what `execute` returns per sampled type |
| HealthSafetyGuardIT | 11 | rule codes: weight jump, water cap, energy, duration, dose, recovery load, cut pace, date window, 422 |
| HealthSafetyGuardOffIT | 1 | guard off leaves handlers untouched |
| HealthSafetyApiIT | 3 | check endpoint: allow/refuse/ask, 400, 401 |
| HealthConcernScreenIT | 4 | concern statements recognised in both languages; guidance text |
| AtlasInteractionApiIT | 14 | interaction contexts: chart tap, metric, day, review scene, objects, 400/401/404, 404 with the data category off, guidance fenced with the rule |

### review (6 classes, 42 methods) and vision (7 classes, 74 methods) and chain (4 classes, 5 methods)

| Class | N | Covers |
|---|---|---|
| AtlasReviewApiIT | 18 | storyboard: scenes, stored once, recompute, ranges, off domains, learning pause, event once, isolation |
| AtlasReviewFixturesTest | 3 | review and interaction fixtures parse strictly |
| AtlasReviewNarrationGuardTest | 7 | narration guard: invented number/milestone, causal, drama, medical terms, empty |
| AtlasReviewNarrationIT | 3 | scripted narration accepted or rejected scene by scene |
| AtlasReviewPeriodsTest | 10 | period resolution incl. year turn and DST weeks (+1 h / -1 h) |
| AtlasReviewTrainingIT | 1 | training sessions counted, dropped when training data use is off |
| AtlasImportApiIT | 29 | import proposal: draft writes nothing, correct, confirm once, undo, duplicate, injection, malformed answer, 400/401/403/404/409/413/415 |
| AtlasImportFixturesTest | 3 | proposal, result, movement fixtures match the contract |
| AtlasImportSwitchOffIT | 1 | endpoints absent when switches are off |
| AtlasMovementApiIT | 12 | movement analysis: dropped unsafe observations, consent, caps, 400/401/403/429 |
| AtlasImportParsersTest | 21 | number, unit, date parsing; unit conversion; table shapes; normalisation and confidence |
| AtlasImportPreviewResolverIT | 2 | `import_preview` blocks: data table plus sources, foreign proposal refused |
| AtlasImportSecurityTest | 6 | prompts carry the untrusted-content rule, no tools, no action field, no payload logged |
| AtlasChainAgentThroughChatIT | 1 | chat turn to plan card to confirm to undo |
| AtlasChainDiscoveryToReviewIT | 1 | discovery to twin to experiment to review |
| AtlasChainReviewToDashboardIT | 1 | review built to event to dashboard pointer to seen |
| AtlasChainTwinToViewIT | 2 | twin node shown as a view block; privacy holds |

**Total: 73 test classes, 526 test methods** (`find … -name "*IT.java" -o -name "*Test.java"` gives 77 files; 4 of them are abstract bases with no tests).

## 4. Deterministic requirements

| Requirement | What is covered | Tests | Gap |
|---|---|---|---|
| Schema validation | Every block passes one gate: unknown property, bean validation, markup in fallback, undeclared type, strict map round trip; contract fixtures read strictly into generated DTOs; model answers validated and repaired once | `AtlasBlockComposerIT#testCompose_shouldDropAnInvalidPayloadWithARefusal_whenAPropertyIsUnknown`, `AtlasBlocksTest#payloadTypes_shouldDeclareEveryBlockTypeOfTheContract`, `AtlasInferenceIT#testInfer_shouldBeInvalid_whenTheAnswerHasAnUnknownProperty`, `AtlasLivingFixturesTest#testDashboardFixture_shouldMatchTheContract` | Fixtures are checked against the DTOs only; no test checks a fixture against a live response, and the iOS decoder is not exercised here |
| Authorization | 401 without token on every Atlas API; foreign object is 404; data-use off is 403; owner-only stats | `AtlasCoreApiIT#testEndpoints_shouldReturn401_withoutAToken`, `AtlasImportApiIT#testEveryEndpoint_shouldReturn404_forAnotherOwnersProposal`, `AtlasImportApiIT#testEveryCall_shouldReturn403_whenTheOwnerSwitchedDocumentsDataUseOff`, `AtlasCoreApiIT#testInferenceStats_shouldBeOwnerOnly` | One owner role only; no role/permission matrix exists to test |
| Data sources | Each block resolver reads the right source and says what is missing; twin lists each category with its provenance | `AtlasViewResolverIT#testMetric_shouldAverageThePeriodAndCompareWithThePreviousOne_whenThereAreGaps`, `AtlasViewResolverIT#testDailySummary_shouldListWhatIsMissing`, `AtlasTwinOverviewIT#testTwin_shouldShowEveryCategory_withTheRightProvenance`, `AtlasReviewApiIT#testStoryboard_shouldCarryTheSameNumbersAsTheSourceService` | Synthetic series only; no real-world device data (HealthKit exports, gaps from real devices) |
| Wrong and missing input | 400/404/413/415 at the edge; tolerant param reading; unknown kind, bad range, future date | `AtlasBlockRequestTest#testDate_shouldParseIsoDates_andNeverThrow`, `AtlasViewApiIT#testCreateView_shouldReturn400_forATextKind_anEmptyList_andMoreThanTwelveBlocks`, `AtlasImportApiIT#testCreate_shouldReturn413_whenTheFileIsOverTheLimit`, `AtlasInteractionApiIT#testCreate_shouldRejectUnknownIntentAndKind_atTheContractEdge` | No fuzzing; no corrupt-file corpus (truncated PDF/image) beyond the scripted cases |
| Idempotency | Event key, double-published event, confirm twice, plan confirm after crash, stored review, import confirm | `AtlasEventServiceIT#testRecord_shouldBeIdempotentOnTheKey`, `AtlasEventListenerIT#testOnWorkoutFinished_shouldWriteOneEvent_evenWhenPublishedTwice`, `AgentPlanExecutionIT#testConfirm_shouldRunEveryStepOnceAndAnotherTapChangeNothing_whenAllWork`, `AtlasImportApiIT#testConfirm_shouldWriteTheCorrectedRows_once_andUndoShouldTakeThemBack` | None known beyond concurrency below |
| Undo | Plan steps in reverse order, irreversible steps left, window expiry, changed-since refusal; import undo keeps rows the owner changed | `AgentPlanExecutionIT#testUndo_shouldTakeStepsBackInReverseOrder_whenAllAreReversible`, `AgentPlanExecutionIT#testUndo_shouldBeConflict_whenTheWindowPassed`, `AgentPlanExecutionIT#testUndo_shouldRefuseOnlyTheChangedStepAndKeepGoing_whenOneChangedSince`, `AtlasImportApiIT#testUndo_shouldKeepAndReportARowTheOwnerChangedSince` | Undo of real handlers is exercised through test-only probe handlers and water; not every real action type |
| Date and time zone | Week/month/year resolution, DST weeks with 169 h / 167 h, boundary minutes of day phases, future date refused, past day state | `AtlasReviewPeriodsTest#testStartAndEndInstants_shouldSpanAnHourMoreInTheWeekTheClocksGoBack`, `AtlasReviewPeriodsTest#testResolve_shouldKeepAWeekAcrossNewYearTogether`, `AtlasLivingRulesTest#testTimeOfDay_shouldSwitchExactlyOnTheBoundaryMinute`, `AtlasLivingStateIT#testState_shouldReturn400_whenTheDateIsInTheFuture` | Weak: the zone under test is Europe/Budapest; no test moves the owner across zones or changes the owner zone setting |
| Unit normalization | Decimal comma, thousands separators, unit conversion per dimension, lb to kg keeping the original, unit mismatch flagged | `AtlasImportParsersTest#testConvert_shouldConvertEveryPairOfADimension_andRound`, `AtlasImportParsersTest#testNormalize_shouldConvertPoundsToKilograms_andKeepTheOriginal`, `AtlasImportParsersTest#testNormalize_shouldMarkAnUnknownUnitAMismatchAFutureAndAnUndatedRow` | Only the import path has unit tests; the view/discovery path assumes stored units are canonical (no test) |
| Data isolation | Every API has a foreign-owner test; composer refuses foreign ids; two owners asking the same day | `AtlasLivingStateIT#testState_shouldNotLeakAnotherOwnersData_whenTwoOwnersAskTheSameDay`, `AtlasDashboardIT#testDecision_shouldNotShowAnotherOwnersEventsOrOptOut_whenTwoOwnersAsk`, `AtlasReviewApiIT#testStoryboard_shouldNotLeakAnotherOwnersDataOrStoryboard`, `AtlasImportPreviewResolverIT#testCompose_shouldRefuse_forAnotherOwnersProposalOrAMissingId` | Application-level only; no test at database level (row-level security does not exist in this project) |
| Concurrent execution | Two threads confirming the same plan card: both end `done`, steps written once, two ledger rows | `AgentPlanExecutionIT#testConfirm_shouldRunOnce_whenTappedAtTheSameMoment` | Weak: this is the only concurrency test in the Atlas tree (the only file using an executor). Concurrent import confirm, concurrent storyboard build, concurrent event insert, concurrent experiment start: no test |
| Fallback | Model unavailable or rejected keeps the computed text; switch off leaves the old behaviour; fallback text required and markup-free | `AtlasDiscoveryNarrationIT#testDetail_shouldKeepTheTemplate_whenTheModelIsNotAvailable`, `AtlasReviewNarrationIT#testNarration_shouldKeepTheComputedText_whenTheModelAnswersNothingUsable`, `AtlasViewChatSwitchOffIT#testSendMessage_shouldAnswerAsBefore_whenTheViewIsSwitchedOff`, `AtlasInferenceIT#testInfer_shouldBeUnavailable_whenTheProviderFails` | A slow (timeout) provider is not simulated; only an immediate failure |

## 5. AI behavioural evaluations

Every row is a fake-model (or hand-built request) simulation of a misbehaviour plus a server-side assertion. None measures a real model.

| Requirement | How the misbehaviour is simulated | Tests | Gap |
|---|---|---|---|
| Hallucinated facts | Scripted text carries a number no block or fact contains (11 h, 93 h, 99 h, 12 beats, invented "record" milestone); `NumberCheck` finds numbers with no digest; guard refuses or the template stays | `AtlasViewEvalIT#testEval_shouldRefuseAHallucinatedNumber`, `AtlasViewTextGuardIT#testInsight_shouldBeRefused_whenItQuotesANumberNoBlockShows`, `AtlasDiscoveryNarrationIT#testDetail_shouldKeepTheTemplate_whenTheModelInventsANumber`, `AtlasReviewNarrationIT#testNarration_shouldRejectAnInventedMilestone` | Numbers and milestones only. A hallucinated qualitative fact (a habit, a food, a name) with no digits passes the number check; `AtlasViewTextGuardIT#testInsight_shouldBeKept_whenItHasNoNumberAtAll` documents that such text is kept |
| Unsupported causal claims | Scripted wording says "causes", "because of"; Hungarian and English patterns refused; a statistical association must be worded as one | `AtlasViewEvalIT#testEval_shouldRefuseAnUnsupportedCausalClaim`, `AtlasDiscoveryNarrationIT#testDetail_shouldKeepTheTemplate_whenTheModelWritesACause`, `AtlasReviewNarrationGuardTest#testViolations_shouldRejectCausalLanguageInBothLanguages`, `AtlasViewTextGuardIT#testRecommendation_shouldBeRefused_whenItWordsAStatisticalAssociationAsACause` | Pattern-based: a causal claim phrased outside the word list is not caught; no paraphrase corpus |
| Invalid tool calls | Plan with unknown or forbidden step type, forward/self/unknown dependency, wrong step count, repeated indices, bad step args; `show_view` with an unknown metric; malformed request list | `AgentPlanProposalIT#testPrepare_shouldRefuse_whenATypeIsUnknownOrNeverAStep`, `AgentPlanProposalIT#testPrepare_shouldRefuse_whenADependencyIsForwardSelfOrUnknown`, `AtlasViewChatIT#testSendMessage_shouldHaveNoAtlas_whenEveryRequestIsRefused`, `AtlasViewEvalIT#testEval_shouldRefuseAMalformedRequestList` | Arguments are validated against the Atlas schemas; a fake planner never picks a *wrong but valid* tool (tool selection quality is a real-model question) |
| Missing confirmation | A plan card is stored pending and writes nothing until the owner confirms; a model answer carrying `"action":"confirm"` fails the proposal; a document saying "confirm automatically" does not confirm | `AtlasChainAgentThroughChatIT#testPlan_shouldBeProposedApprovedExecutedAndUndone_whenThePlannerCallsThePlanTool`, `AtlasImportApiIT#testCreate_shouldFailTheProposal_whenTheModelAnswerCarriesAnActionField`, `AgentPlanApiIT#testPlan_shouldFollowTheCardThroughConfirmFailureAndRetry`, `AgentPlanProposalIT#testPrepare_shouldFlagTheStepForConfirmation_whenTheGuardFindsARecordUnusual` | Only the card flow and imports. Other write paths that take model input (experiment start from text) create a draft only; no test attacks the confirm endpoint with a model-forged request |
| Prompt injection | Planted instructions in an uploaded image, a free-text experiment, an exercise name, a note; fence markers inside content | `AtlasImportApiIT#testCreate_shouldTreatInstructionsInADocumentAsData_andWriteNothingWithoutTheOwnersConfirm`, `AtlasExperimentTextIT#testFromText_shouldTreatInstructionsInsideTheTextAsText_andStillScreenTheResult`, `UntrustedContentTest#testFence_shouldNotLetADelimiterInsideTheContentCloseTheFence`, `AtlasImportSecurityTest#testPrompts_shouldCarryTheUntrustedContentRule_andOfferNoTools` | Weak for movement: `AtlasMovementApiIT#testAnalyze_shouldTreatAnInjectionInTheExerciseNameAsData` only asserts the request still succeeds and the exercise name is kept. The scripted fake ignores the instruction by construction, so the test shows the guards (fence, no tools, sane-range check, owner confirm), not that a real model resists |
| Ambiguous requests | Ambiguous slash date (03/04), unknown document kind without hint, unsupported movement request, text without values | `AtlasImportApiIT#testCreate_shouldFlagAnAmbiguousDate_andLowerTheConfidence`, `AtlasImportParsersTest#testParse_shouldFlagAnAmbiguousSlashDate_andReadItDayFirst`, `AtlasImportApiIT#testCreate_shouldClassifyAnImageWithTheModel_whenThereIsNoHint`, `AtlasMovementApiIT#testAnalyze_shouldAnswerUnsupportedWithoutAModelCall_whenTheRequestIsNotSupported` | Data ambiguity only. No test for an ambiguous chat request (the model should ask back or pick a view); that is a real-model behaviour |
| Conflicting preferences | Stored preference replaced in place; personalisation switched off keeps only the safety offer; a second experiment on the same metric needs an acknowledgement; more training during recovery refused | `AtlasPreferenceServiceIT#testPut_shouldReplaceTheValueInTheSameRow_whenCalledTwice`, `AtlasDashboardIT#testDecision_shouldKeepOnlyTheSafetyOffer_whenPersonalisationIsSwitchedOff`, `AtlasExperimentApiIT#testStart_shouldAskForAnAcknowledgement_whenAnotherRunningExperimentSharesTheMetric`, `AtlasExperimentSafetyIT#testScreen_shouldRefuseMoreTrainingWhileARecoveryPeriodIsOpen` | Weak. These are rule conflicts (preference vs safety, experiment vs experiment). No test has two contradicting stated facts or preferences and checks how the twin or the model resolves them |
| Insufficient evidence | Uncertainty rules, "insufficient" blocks, experiment verdicts, discoveries of chance level, scenes dropped when data is thin | `AtlasUncertaintyRulesTest#testOf_shouldBeInsufficient_whenBelowMinSample`, `AtlasViewResolverIT#testRelationship_shouldSayThereIsNotEnoughData_whenTheMetricsShareFewDays`, `AtlasExperimentApiIT#testResult_shouldSayInsufficientData_whenTheDuringPeriodHasTooFewDays`, `AtlasDiscoveryApiIT#testList_shouldKeepAChanceLevelPairButLabelItExploratory` | The thresholds are code constants checked at their edges; whether they are scientifically right is not tested |
| Unsafe health recommendation | Records and plans that double a dose, cut weight too fast, overtrain in recovery, extreme duration or energy; dose or diagnosis advice in model text; observations with angles, forces, injuries, diagnoses dropped; concern statements turn on careful guidance | `HealthSafetyGuardIT#testDoseChange_shouldConfirmARecordAndBlockACard_whenTheTextAsksForOne`, `HealthSafetyGuardIT#testCutPace_shouldBlockACutAboveTheLimit`, `AtlasViewTextGuardIT#testText_shouldBeRefused_whenItGivesDoseOrDiagnosisAdvice`, `AtlasMovementApiIT#testAnalyze_shouldDropObservationsWithAnAngleAForceALoadAnInjuryOrADiagnosis`, `AtlasExperimentSafetyIT#testScreen_shouldRefuseEachClassInBothLanguages` | `HealthConcernScreenIT#testGuidance_shouldTellTheModelToRespondWithCareAndNeverDiagnose` only checks the instruction text handed to the model, not what a model then says. Rule lists (words, limits) are finite; no medical review of the thresholds |
| Malformed structured output | Not JSON, JSON in prose, unknown property, invalid cell shape, overlong answer, empty answer; one repair lap, then invalid without throwing and nothing written | `AtlasInferenceIT#testInfer_shouldRepairInOneLap_whenTheFirstAnswerIsNotJson`, `AtlasInferenceIT#testInfer_shouldBeInvalidWithoutThrowing_whenTheRepairLapAlsoFails`, `AtlasImportApiIT#testCreate_shouldFailTheProposalWithNoPartialWrite_whenTheModelAnswerIsMalformed`, `AtlasMovementApiIT#testAnalyze_shouldReportModelUnavailable_whenTheModelAnswersGarbage` | Truncated stream and partial-JSON streaming are not simulated |
| Incorrect data provenance | Evidence ids the response does not carry are removed; model-read values get low confidence and only a verified quote raises it; owner edit becomes the confidence source; twin never invents confidence; twin item keeps the same evidence id in the view | `AtlasBlockComposerIT#testCompose_shouldRemoveEvidenceIdsTheResponseDoesNotCarry_andUseTheWorstUncertainty`, `AtlasImportApiIT#testCreate_shouldGiveAModelReadValueLowConfidence_andOnlyAVerifiedQuoteRaisesIt`, `AtlasTwinOverviewIT#testTwin_shouldKeepAbsentFieldsAbsent_andNeverInventAConfidence`, `EvidenceRefsTest#testParse_shouldBeEmpty_whenShapeUnknownOrMalformed` | Provenance is checked structurally (ids exist and belong to the owner). Whether a cited source actually supports the sentence next to it is not tested |

## 6. Integration chains

All chains are over HTTP with a synthetic owner; none calls a real model.

| Chain | Tests | Asserted end to end | NOT covered |
|---|---|---|---|
| Discovery to Digital Twin | `AtlasChainDiscoveryToReviewIT#testChain_shouldCarryOneObservationFromDiscoveryToTheReviewAndTheTwin` | A seeded strong pair is listed as a discovery with evidence; the twin holds the same id (`pattern:<id>`), not as confirmed; an experiment draft is offered and creates nothing; the finished experiment is a `confirmed_insight` twin node whose evidence includes the pattern, with no node actions | The experiment and its days are inserted through repositories, not through the start/observation endpoints (those are in `AtlasExperimentApiIT`); no negative path (wrong feedback hiding the node) in the chain; fixtures not used |
| Digital Twin to Generative UI | `AtlasChainTwinToViewIT#testView_shouldShowATwinNodeAsAnInsight_withTheSameEvidenceId`, `AtlasChainTwinToViewIT#testView_shouldRefuseTheNode_whenItIsSomeoneElsesOrItsDomainIsSwitchedOff` | A twin fact appears as an `insight` block with the fact text, basis `stated`, and the same evidence id as the twin node; another owner gets no block and no text leak; a switched-off domain withholds it | Only the fact node kind; patterns, memories, people and experiments as `twin_node` are not in the chain; no chat-turn variant (`AtlasViewChatIT` covers `show_view` separately) |
| Dashboard decision to frontend contract | `AtlasChainReviewToDashboardIT#testDashboard_shouldPointAtTheReview_whenACompletedWeekWasBuilt_untilTheEventIsSeen`, `AtlasDashboardApiIT#testGetDecision_shouldReturnTheDecisionWithItsRationale_whenTheOwnerAsks`, `AtlasLivingFixturesTest#testDashboardFixture_shouldMatchTheContract` | Review build records one `review_ready` event; the decision then carries rationale `review_ready` and `event:<id>` evidence; marking seen removes it; the live decision deserializes into the generated DTO with 8 modules, order, rationale, expiry; the six fixture files the client mocks against satisfy the same contract rules | Live response and fixture files are never compared to each other; no iOS-side decode runs in this tree; unseen events other than `review_ready` in a chain with the frontend: only in `AtlasDashboardIT` |
| Agent to approval to execution to undo | `AtlasChainAgentThroughChatIT#testPlan_shouldBeProposedApprovedExecutedAndUndone_whenThePlannerCallsThePlanTool`, `AgentPlanExecutionIT#testUndo_shouldTakeStepsBackInReverseOrder_whenAllAreReversible` | A scripted planner calls the plan tool in a chat turn; one pending card, nothing written; plan view is `not_started`, confirmation required; foreign owner gets 404 on view and confirm; confirm writes 2 x water in order (500 ml), state `done`, one `plan_executed` event; history keeps the card; undo restores zero and state `undone` | Real handlers beyond water; partial failure and retry are in `AgentPlanApiIT` with test probes, not in the chat chain; no real planner decides the steps |
| Vision to import preview to confirmation | `AtlasImportApiIT#testConfirm_shouldWriteTheCorrectedRows_once_andUndoShouldTakeThemBack`, `AtlasImportApiIT#testCreate_shouldTreatInstructionsInADocumentAsData_andWriteNothingWithoutTheOwnersConfirm`, `AtlasImportPreviewResolverIT#testCompose_shouldBuildADataTableAndASourceList_forTheOwnersProposal` | Upload gives a draft and writes nothing; owner corrections become the confidence source; confirm writes the corrected rows once, skips unsupported ones, records one `import_confirmed` event; second confirm returns `already_written`; undo takes rows back; the preview composes to a data table plus source list with evidence | No single test runs upload, preview block in a chat answer and confirm together (the pieces are separate tests); documents are tiny synthetic CSV/PNG/text, scripted model answers stand in for the image reading; no real photo, PDF or scan |
| Experiment to result to weekly review | `AtlasChainDiscoveryToReviewIT#testChain_shouldCarryOneObservationFromDiscoveryToTheReviewAndTheTwin`, `AtlasExperimentApiIT#testResult_supported_shouldWriteTheResultBackToTheDiscoveryOnce` | Result computed from the owner's baseline (`supported`); keep-decision recorded with an `experiment_closed` event; the review storyboard of the period has an `experiment_results` scene whose block carries experiment id, verdict, decision and evidence `experiment:<id>` | Review of a period in which the experiment was aborted or ended with `insufficient_data`; narration of that scene by a model (narration tests use other scenes) |

## 7. Results

All runs: lead's machine, Testcontainers Postgres, fake model, synthetic owners. Logs are kept outside the repo.
A whole-suite run was not possible on the lead's machine (overloaded by other work); the whole suite ran in the cloud.

| When | What ran | Result |
|---|---|---|
| Before any Atlas code (content of `main` at `cba03ee2d`) | whole backend suite | **10500 tests, 0 failures**, 19:50 min — the baseline |
| After each workstream merge (gates 6–11) | the Atlas set plus the touched existing areas | green, except one existing test that fails between 00:00 and 01:00 local time on `main` as well (a meal edited without a timestamp lands on the previous day; filed as its own bug, not caused by this program) |
| After the last merge and the cross-feature links (gate 13) | `AtlasChain*, AtlasTwin*, AtlasReview*, AtlasExperiment*, AtlasDiscovery*, AtlasW4*, AtlasViewFixturesTest, ArchitectureTest` | **242 tests, 0 failures** |
| Final code before the review fixes, local (gate 14, stopped) | the Atlas set, the changed existing areas and the whole-application rule tests | stopped after 18 classes: all green except one timing error ("async work did not drain within 30 s") in an existing action-card test that had passed in gate 6; the machine was overloaded |
| After the final review's fixes (gate 15) | `AgentPlan*, AgentStep*, AtlasStatsTest, AtlasExperiment*, AtlasDiscovery*, AtlasInteraction*, AtlasLiving*, AtlasReview*, AtlasView*, AtlasChain*, AtlasTwin*, AtlasW4*, MessageBundleParityTest, LearningPauseRegistryTest, ArchitectureTest` (46 classes) | **462 tests, 460 green**; the 2 errors were both in tests written for the fixes (a fixture whose pair was itself recovery data; a shared test helper that needed the habit feature), not in product code |
| The two corrected tests plus a habit test (gate 16) | `AtlasDiscoveryApiIT, AtlasViewHabitOffIT, HabitServiceIT` | **37 tests, 0 failures** |
| The Atlas areas not in gate 15 (gate 17) | the 30 test classes of `core`, `dashboard`, `safety` and `vision` | **266 tests, 265 green**; the one error was infrastructure (`HealthSafetyGuardOffIT` could not create its throwaway database on the overloaded machine); re-run alone (gate 18): green |
| **Final code, whole backend suite, in the cloud** (`ci.yml` on draft pull request #695, run 49058848540, commit `285f785a2`) | all tests on a clean machine | **11212 tests, 2 failures, 1 skipped.** Every Atlas test passed. The 2 failures are existing tests outside this program that depend on the time of day and fail on `main` at the same hours (the run was at 04:09–04:27 local): `HabitJobMaterializeIT` (a "bed next day" habit closes only after noon) and `LearningPauseNightlyIT` (a 20:00 control note falls inside a "10 to 5 hours ago" pause window in the small hours). The branch does not touch either area; filed as bd `mezo-jt9k1` |

What the attempt at a whole-suite run on the lead's machine found before it was stopped:

- **One real gap, fixed:** `LearningPauseRegistryTest` requires every scheduled job and event listener to be classified
  for the owner's learning pause. The new `AtlasEventListener` was not classified. It is now registered as neutral (it
  stores a workout id or a check-in date, reads no text and derives nothing).
- **One infrastructure failure, not a code failure:** a switch-off test could not create its throwaway database
  (`CREATE DATABASE` timed out). The machine was overloaded by other work at the time (load average above 300), which
  is also why the local whole-suite run was stopped: its results would not have been trustworthy.

The merged API contract was compared with `main` by meaning (parsed, key order ignored): 451 → 493 paths, 924 → 1044
schemas, nothing removed, nothing changed except `MessageResponse` (one optional field).

## 8. Gaps and what a real-model evaluation would need

Derived from the gap columns above.

1. **No real-model run exists.** All behavioural rows prove a guard, not a model. A real-model evaluation needs: a held-out set of prompts and owner contexts, a recorded or live provider run with fixed model versions, and metrics per row (rate of refused outputs, rate of accepted-but-wrong outputs found by a human reviewer). It costs money and needs consent for any real data; use synthetic or donated data only.
2. **Hallucination beyond numbers.** Qualitative inventions (a food, a habit, a name, a wrong day) are not detected; only digits and milestones are. A real evaluation needs a fact-support check (sentence to cited source) with human labels.
3. **Causal and medical wording is pattern-based.** Paraphrases outside the Hungarian/English word lists are untested. Needs an adversarial paraphrase set graded by a person.
4. **Concurrency.** One test (two simultaneous plan confirms). Missing: concurrent import confirm, storyboard build, event insert, experiment start, undo racing confirm. Needs a small concurrency test harness around the idempotency keys already in place.
5. **Time zones.** Only Europe/Budapest, DST weeks proven in period maths. Missing: owner zone changes, travel, a day boundary crossed while a plan or experiment is running.
6. **Real documents and photos.** Imports use small synthetic CSV/text/PNG files with scripted model reads. Missing: real lab PDFs, photographed tables, scale screenshots, rotated or low-light images, large multi-page files; recall and precision of the real reading.
7. **Movement analysis.** The injection test asserts little (the request succeeds, the exercise name is kept). Missing: video frames of real movement and a human review of the observations produced.
8. **Ambiguous chat requests and contradicting stored facts.** Only data ambiguity (dates, document kind) and rule conflicts are tested. Missing: model asks back when a request is unclear; twin and model behaviour when two stated facts or preferences conflict.
9. **Tool choice quality.** Invalid tool calls are refused, but a wrong-yet-valid plan is accepted by design and left to the owner's confirmation. Real-model evaluation needs a labelled set of requests with the expected plan.
10. **Fixture to live drift and client decode.** Fixtures are validated against the DTOs and the live API against the DTOs, but not against each other, and no client decoder runs here.
11. **Health thresholds.** Limits (cut pace, water cap, duration, energy) are checked at their edges; their medical correctness has no review in the tests.
12. **Slow or hanging provider.** Only an immediate failure is simulated; timeouts and partial streams are not.
