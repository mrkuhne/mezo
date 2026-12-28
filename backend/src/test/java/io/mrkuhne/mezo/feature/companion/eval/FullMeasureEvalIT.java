package io.mrkuhne.mezo.feature.companion.eval;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doAnswer;

import io.mrkuhne.mezo.feature.character.service.CharacterCouncilEvidenceTools;
import io.mrkuhne.mezo.feature.companion.tools.ToolCallAudit;
import io.mrkuhne.mezo.feature.llmlog.service.LlmCallRecorder;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.math.BigDecimal;
import java.nio.file.Path;
import java.time.Duration;
import java.time.Instant;
import java.util.Arrays;
import java.util.Comparator;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeSet;
import java.util.UUID;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.TimeUnit;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.concurrent.ThreadPoolTaskExecutor;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;
import tools.jackson.databind.ObjectMapper;

/**
 * The full measurement (mezo-r36n9.534): every AI function the way production runs it (arm {@code PC}: production's
 * model, effort and switches per function), on invented personas, on a pinned day. One JSON line per case in
 * {@code target/eval/full-measure/<round>/<feature__operation>.jsonl}; {@code scripts/eval/full-measure.sh} wraps the
 * run, copies the results out of {@code target/} and calls the judge and the report.
 *
 * <p>Opt-in, never in CI, never touches production data:
 * {@code ./mvnw test -Dtest=FullMeasureEvalIT -Dmezo.excludedTestGroups= -Dmezo.test.use-testcontainers=true
 * -Dmezo.eval.arm=PC -Dmezo.eval.phase=SMOKE -Dmezo.eval.round=s1 [-Dmezo.eval.area=chat,day]
 * [-Dmezo.eval.feature=<key>] [-Dmezo.eval.half=tuning|held] [-Dmezo.eval.limit=3]}.
 *
 * <p>Each case gets a fresh user, the clock set to its day, its persona, one run, and then a wait until that user has
 * made no model call for the area's quiet time, so the function's background calls are captured and billed with it.
 * Money is checked against the spend ledger BEFORE every case; a case that already succeeded in this round is skipped
 * (looked up in {@code target/} and in the collected results, {@code -Dmezo.eval.resume-dir}), so an interrupted round
 * continues and paid results are never paid twice. A round name stands for one configuration (the overrides file's
 * hash): a round that already holds another configuration's results refuses to run.
 *
 * <p>An error is recorded in the item, never thrown and never dropped. A case whose cost is not fully known (a failed
 * call, a log row short, a call nobody was the actor of) is booked at its estimate or its known cost, whichever is
 * higher. What stops the run, after the case is written: a successful call whose log row has no cost (a served model
 * nobody priced), a model call with no acting user (it is paid for, and no case would show it), and three cases in a
 * row without one successful call (the provider's spend limit is reached). A selection that matched no case fails too.
 */
@Tag("eval")
@EnabledIfSystemProperty(named = EvalArm.ARM_PROPERTY, matches = "PC.*")
@ExtendWith(EvalApiKeyCondition.class)
@Import({ModelComparePersonas.class, CapturingLlmCallRecorder.Wiring.class, SubscriptionChatModel.Wiring.class,
    FullMeasureAreas.class})
@Timeout(value = 480, unit = TimeUnit.MINUTES)
class FullMeasureEvalIT extends AbstractIntegrationTest {

    private static final EvalArm ARM = EvalArm.fromSystemProperties();
    /** What this run measures besides the code: {@code base}, or the hash of the overrides file. */
    private static final String CONFIG = configOf(System.getProperty("mezo.eval.overrides-file"));

    @DynamicPropertySource
    static void arm(DynamicPropertyRegistry registry) {
        ARM.register(registry);
    }

    @Autowired private ObjectMapper json;
    @Autowired private JdbcTemplate jdbc;
    @Autowired @Qualifier("llmLogExecutor") private ThreadPoolTaskExecutor llmLogExecutor;
    @Autowired(required = false) private ThreadPoolTaskExecutor applicationTaskExecutor;
    @Autowired private ModelComparePersonas personas;
    @Autowired private UserPopulator users;
    @Autowired private LlmCallRecorder recorder;
    @Autowired(required = false) private List<AreaCases> areas = List.of();
    /** The council reads the user's data itself; what its tools returned is part of what an answer may lean on. */
    @MockitoSpyBean private CharacterCouncilEvidenceTools councilTools;
    private final List<ToolCallAudit> councilReads = new CopyOnWriteArrayList<>();

    private final Set<String> unpriced = new TreeSet<>();
    private String stop;
    /** Cases in a row in which no model call succeeded: the provider refuses us (a spend limit, a revoked key). */
    private int refusedInARow;
    private static final int REFUSED_LIMIT = 3;
    private int written;
    private int skipped;

    @Test
    void measure_shouldRunEverySelectedCaseOnceAndBillIt() {
        assertThat(ARM.production()).as("the full measurement runs on the production arm").isTrue();
        assertThat(recorder).as("the capturing recorder wraps the real one").isInstanceOf(CapturingLlmCallRecorder.class);
        CapturingLlmCallRecorder capture = (CapturingLlmCallRecorder) recorder;
        ModelCompareMeter meter = new ModelCompareMeter(jdbc, llmLogExecutor, applicationTaskExecutor);
        EvalLedger ledger = EvalLedger.open(ledgerFile(), EvalPhase.fromProperty());
        Path dir = Path.of(System.getProperty("mezo.eval.output-root", "target/eval/full-measure"),
            System.getProperty("mezo.eval.round", "dev"));
        Set<String> wantAreas = csv("mezo.eval.area");
        Set<String> wantFeatures = csv("mezo.eval.feature");
        String wantHalf = System.getProperty("mezo.eval.half");
        int limit = Integer.getInteger("mezo.eval.limit", Integer.MAX_VALUE);
        // target/ is erased by a clean and is per checkout; the collected results are where a round really lives
        List<Path> resumeFrom = System.getProperty("mezo.eval.resume-dir") == null ? List.of(dir)
            : List.of(dir, Path.of(System.getProperty("mezo.eval.resume-dir")));

        doAnswer(open -> {
            CharacterCouncilEvidenceTools.Session session = (CharacterCouncilEvidenceTools.Session) open.callRealMethod();
            councilReads.add(session.audit());
            return session;
        }).when(councilTools).open(any());

        EvalClock.install();
        try {
            for (AreaCases area : areas.stream().sorted(Comparator.comparing(AreaCases::area)).toList()) {
                if (stop != null || (!wantAreas.isEmpty() && !wantAreas.contains(area.area()))) {
                    continue;
                }
                Map<String, Integer> selected = new HashMap<>();
                for (EvalCase c : EvalCase.load(area.area())) {
                    if (!area.features().contains(c.feature())) {
                        throw new IllegalStateException("Case " + c.id() + " names " + c.feature() + ", which area "
                            + area.area() + " cannot run: " + area.features());
                    }
                    if ((!wantFeatures.isEmpty() && !wantFeatures.contains(c.feature()))
                        || (wantHalf != null && !wantHalf.equals(c.half()))
                        || selected.merge(c.feature(), 1, Integer::sum) > limit) {
                        continue;
                    }
                    String file = ModelCompareItem.fileOf(c.feature());
                    Set<String> held = resumeFrom.stream().flatMap(d -> ModelCompareItem.configsOf(d, file).stream())
                        .collect(Collectors.toCollection(TreeSet::new));
                    if (!held.isEmpty() && !held.equals(Set.of(CONFIG))) {
                        throw new IllegalStateException("Round " + dir.getFileName() + " already holds " + c.feature()
                            + " results of configuration " + held + ", this run is " + CONFIG + ": use a new round");
                    }
                    if (resumeFrom.stream().anyMatch(d -> ModelCompareItem.finishedIds(d, file).contains(c.id()))) {
                        skipped++;
                        continue;
                    }
                    ModelCompareItem item = measure(area, c, capture, meter, ledger);
                    item.appendTo(dir, file);
                    ModelCompareItem.stagesOf(area.stages(), c, item)
                        .forEach(stage -> stage.appendTo(dir, ModelCompareItem.fileOf(stage.feature())));
                    written++;
                    if (stop != null) {
                        break;
                    }
                }
            }
        } finally {
            EvalClock.reset();
        }

        assertThat(stop).as("the run stopped early, after writing the case").isNull();
        assertThat(written + skipped).as("cases matched by area=%s feature=%s half=%s", wantAreas, wantFeatures, wantHalf)
            .isPositive();
        assertThat(unpriced).as("served model ids with a successful call but no cost in llm_log (pricing row missing)")
            .isEmpty();
    }

    private ModelCompareItem measure(AreaCases area, EvalCase c, CapturingLlmCallRecorder capture,
                                     ModelCompareMeter meter, EvalLedger ledger) {
        ledger.requireRoom(c.feature(), 1);
        BigDecimal estimate = ledger.estimate(c.feature());
        UUID entry = ledger.begin(c.feature(), c.id(), estimate);
        int unattributedBefore = capture.callsOf(CapturingLlmCallRecorder.NOBODY).size();
        EvalClock.at(c.asOf());
        UUID user = c.persona() == null ? users.createUser().getId() : personas.seed(c.persona(), c.asOf());

        AreaCases.Result result = null;
        String error = null;
        long t0 = System.nanoTime();
        try {
            LlmActorContext.runAsCaptured(user, () -> area.prepare(c, user));
            capture.awaitQuiet(user, Duration.ofMillis(500), Duration.ofSeconds(30), this::busy);
            capture.forget(user);
            councilReads.clear();
            t0 = System.nanoTime();
            Object raw = LlmActorContext.runAsCaptured(user, () -> area.run(c, user));
            result = raw instanceof AreaCases.Result r ? r : AreaCases.Result.of(raw);
        } catch (RuntimeException e) {
            error = e.getClass().getSimpleName() + ": " + e.getMessage();
        }
        long latencyMs = (System.nanoTime() - t0) / 1_000_000;

        List<ModelCall> calls = capture.awaitQuiet(user, area.quiet(c), Duration.ofMinutes(4), this::busy);
        // the user is fresh, so "since the epoch" is exactly this case; the pinned clock makes a time window useless
        var usage = meter.await(user, Instant.EPOCH, Duration.ofSeconds(calls.isEmpty() ? 2 : 20));
        unpriced.addAll(usage.unpricedModels());
        List<ModelCall> generation = calls.stream().filter(call -> !ModelCall.isEmbedding(call)).toList();
        int unattributed = capture.callsOf(CapturingLlmCallRecorder.NOBODY).size() - unattributedBefore;
        // the sum is only the truth when every captured call has its log row and every call succeeded and was priced
        boolean costKnown = usage.calls() == generation.size() && usage.unpricedModels().isEmpty() && unattributed == 0
            && generation.stream().allMatch(call -> "SUCCESS".equalsIgnoreCase(call.status()));
        String failure = ModelCall.failure(generation);
        if (error == null) {
            error = failure;
        }
        boolean refused = !generation.isEmpty()
            && generation.stream().noneMatch(call -> "SUCCESS".equalsIgnoreCase(call.status()));
        refusedInARow = refused ? refusedInARow + 1 : 0;
        BigDecimal known = usage.costUsd() == null ? BigDecimal.ZERO : usage.costUsd();
        // no generation call and no cost: the case was free; an unsure cost is booked at the higher of the two
        ledger.settle(entry, costKnown ? known : known.max(estimate),
            usage.embeddingCostUsd() == null ? BigDecimal.ZERO : usage.embeddingCostUsd());
        if (!usage.unpricedModels().isEmpty()) {
            stop = "served model with no price: " + usage.unpricedModels();
        } else if (unattributed > 0) {
            stop = unattributed + " model call(s) with no acting user during " + c.id();
        } else if (refusedInARow >= REFUSED_LIMIT) {
            stop = "the provider refuses every call (" + REFUSED_LIMIT + " cases in a row, last: " + error + ")";
        }

        Object output = result == null ? null : result.output();
        Map<String, Object> check = new LinkedHashMap<>(result == null || result.check() == null ? Map.of()
            : result.check());
        check.put("servedModels", usage.servedModels());
        check.put("config", CONFIG);
        if (!costKnown) {
            check.put("costUnsure", true);
        }
        if (error == null) {
            Boolean right = area.right(c, output);
            if (right != null) {
                check.put("right", right);
            }
        }
        List<ModelCompareItem.Lookup> lookups = result != null && result.lookups() != null ? result.lookups()
            : councilReads.isEmpty() ? null : ModelCompareItem.lookupsOf(councilReads);
        String text = output == null ? null : output instanceof String s ? s : json.writeValueAsString(output);
        return ModelCompareItem.measured(ARM.id(), String.join("+", usage.servedModels()), c,
            json.writeValueAsString(c.input()), text, error, latencyMs, usage.costUsd(), usage.calls(),
            usage.cachedTokens(), check, result == null ? null : result.context(),
            lookups, generation);
    }

    /** True while work that may still call a model, or still writes a call's log row, is running or queued. */
    private boolean busy() {
        for (ThreadPoolTaskExecutor pool : new ThreadPoolTaskExecutor[] {llmLogExecutor, applicationTaskExecutor}) {
            if (pool != null && (pool.getActiveCount() > 0 || !pool.getThreadPoolExecutor().getQueue().isEmpty())) {
                return true;
            }
        }
        return false;
    }

    /**
     * Outside {@code target/}, so a {@code clean} cannot erase what was spent. {@code full-measure.sh} passes the one
     * working ledger of this machine; the default here is the repo's record, for a run started by hand.
     */
    private static Path ledgerFile() {
        return Path.of(System.getProperty("mezo.eval.ledger",
            "../docs/superpowers/research/claude-compare/full-measure/ledger.jsonl"));
    }

    static String configOf(String overridesFile) {
        if (overridesFile == null || overridesFile.isBlank()) {
            return "base";
        }
        try {
            byte[] hash = java.security.MessageDigest.getInstance("SHA-256")
                .digest(java.nio.file.Files.readAllBytes(Path.of(overridesFile)));
            return java.util.HexFormat.of().formatHex(hash, 0, 6);
        } catch (java.io.IOException | java.security.NoSuchAlgorithmException e) {
            throw new IllegalStateException("Cannot read " + overridesFile, e);
        }
    }

    private static Set<String> csv(String property) {
        String value = System.getProperty(property, "");
        return Arrays.stream(value.split(",")).map(String::trim).filter(s -> !s.isEmpty()).collect(Collectors.toSet());
    }
}
