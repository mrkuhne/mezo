package io.mrkuhne.mezo.feature.companion.eval.area;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.anyMap;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.doAnswer;

import io.mrkuhne.mezo.feature.companion.eval.EvalCase;
import io.mrkuhne.mezo.feature.companion.eval.EvalClock;
import io.mrkuhne.mezo.feature.companion.eval.ModelComparePersonas;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.CopyOnWriteArrayList;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.mockito.invocation.InvocationOnMock;
import org.mockito.stubbing.Answer;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

/**
 * The "other" area on the fake model: every key a case may name reaches the model call production makes, so a paid
 * run cannot silently measure nothing. The fake model writes no llm-log record, so the call is noted on a spy of the
 * fake, together with the context the production code bound around it. The clock is installed because several of
 * these functions only speak at their own hour of the day.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.memory-platform.serving-mode=OLD",
    "mezo.feature.contextual-feed.enabled=true",
    "mezo.feature.team-edition.enabled=true",
    "mezo.feature.team-chat.enabled=true"})
@Import({OtherCases.class, ModelComparePersonas.class})
class OtherCasesTest extends AbstractIntegrationTest {

    @Autowired
    private OtherCases area;
    @Autowired
    private ModelComparePersonas personas;
    @Autowired
    private UserPopulator users;
    @Autowired
    private LlmCallContextHolder contextHolder;
    @MockitoSpyBean
    private FakeCompanionLlm llm;

    @BeforeAll
    static void installClock() {
        EvalClock.install();
    }

    @AfterEach
    void resetClock() {
        EvalClock.reset();
    }

    @Test
    void otherCases_shouldReachTheirModelCall_whenTheFakeLlmAnswers() {
        List<String> calls = new CopyOnWriteArrayList<>();
        spy(calls);

        Set<String> keys = new LinkedHashSet<>(area.features());
        keys.addAll(area.stages());
        List<EvalCase> cases = EvalCase.load("other");
        List<String> unreached = new ArrayList<>();
        for (String key : keys) {
            // a stage has no case of its own: it is reached from the case of the run it is a step of
            String driver = "recipe_cooked/match".equals(key) ? "recipe_cooked/extract" : key;
            EvalCase c = cases.stream().filter(x -> x.feature().equals(driver)).findFirst().orElseThrow();
            if (!driver.equals(key)) {
                c = scripted(c);
            }
            calls.clear();
            String failure = drive(c, calls);
            if (!calls.contains(key)) {
                unreached.add(key + " calls=" + calls + " " + failure);
            }
        }

        assertThat(unreached).isEmpty();
    }

    @Test
    void caseFile_shouldLoadAndNameOnlyKnownKeys() {
        List<EvalCase> cases = EvalCase.load("other");

        assertThat(cases).isNotEmpty();
        assertThat(cases).allSatisfy(c -> assertThat(area.features()).contains(c.feature()));
        assertThat(cases).extracting(EvalCase::persona).filteredOn(p -> p != null)
            .allSatisfy(p -> assertThat(p).isIn("anna", "bence", "ilona", "mate", "dora", "gabor"));
        assertThat(cases).extracting(EvalCase::id).doesNotHaveDuplicates()
            .allSatisfy(id -> assertThat(id).startsWith("other-"));
        for (String key : area.features()) {
            assertThat(cases).filteredOn(c -> c.feature().equals(key)).extracting(EvalCase::half)
                .as(key).contains(EvalCase.TUNING, EvalCase.HELD);
        }
    }

    /**
     * The fake model reads ingredients only from a planted script, and the match step runs only when a line has a
     * pantry candidate and no exact name: the case's own first pantry food, said with an extra word.
     */
    private static EvalCase scripted(EvalCase c) {
        String food = (String) ((List<?>) c.input().get("pantry")).getFirst();
        Map<String, Object> input = new LinkedHashMap<>(c.input());
        input.put("text", c.input().get("text") + " [fake-cooked:{\"name\":null,\"servings\":null,\"steps\":[],"
            + "\"lines\":[{\"sourceText\":\"" + food + "\",\"ingredient\":\"100 g házi " + food.split(" ")[0] + "\"}]}]");
        return new EvalCase(c.id(), c.feature(), c.persona(), c.asOf(), c.half(), input, c.expected());
    }

    /** Seeds, prepares and runs one case; the calls list holds only what the run itself asked for. */
    private String drive(EvalCase c, List<String> calls) {
        EvalClock.at(c.asOf());
        try {
            UUID user = c.persona() == null ? users.createUser().getId() : personas.seed(c.persona(), c.asOf());
            LlmActorContext.runAsCaptured(user, () -> {
                area.prepare(c, user);
                return null;
            });
            calls.clear();
            return LlmActorContext.runAsCaptured(user, () -> {
                try {
                    area.run(c, user);
                    return "";
                } catch (Exception e) {
                    // The fake's answer may not parse; only the call itself is asserted here.
                    return e.toString();
                }
            });
        } finally {
            EvalClock.reset();
        }
    }

    private void spy(List<String> calls) {
        Answer<Object> note = (InvocationOnMock invocation) -> {
            LlmCallContext context = contextHolder.get();
            if (context != null) {
                calls.add(context.feature() + "/" + context.operation());
            }
            return invocation.callRealMethod();
        };
        doAnswer(note).when(llm).complete(anyString(), anyList(), anyString(), anyList(), anyMap());
        doAnswer(note).when(llm).completeSmart(anyString(), any(), anyList(), anyString());
        doAnswer(note).when(llm).completeSmart(anyString(), anyString());
        doAnswer(note).when(llm).complete(anyString(), anyString(), anyList());
    }
}
