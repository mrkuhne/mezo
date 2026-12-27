package io.mrkuhne.mezo.feature.companion.eval.area;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.anyMap;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.doAnswer;

import io.mrkuhne.mezo.feature.companion.eval.AreaCases;
import io.mrkuhne.mezo.feature.companion.eval.EvalCase;
import io.mrkuhne.mezo.feature.companion.eval.EvalClock;
import io.mrkuhne.mezo.feature.companion.eval.ModelComparePersonas;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

/**
 * The long area against the fake model: every key it names really reaches a model call under that key, so a paid run
 * cannot file a result it never measured. The fake records nothing through the call recorder, so the key is read from
 * the call context at the moment the fake is asked.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.companion.memory-platform.serving-mode=OLD")
@Import({LongCases.class, ModelComparePersonas.class})
class LongCasesTest extends AbstractIntegrationTest {

    @Autowired private LongCases cases;
    @Autowired private ModelComparePersonas personas;
    @Autowired private DatabasePopulator databasePopulator;
    @Autowired private LlmCallContextHolder contextHolder;
    @MockitoSpyBean private FakeCompanionLlm llm;

    @BeforeAll
    static void installClock() {
        EvalClock.install();
    }

    @AfterAll
    static void resetClock() {
        EvalClock.reset();
    }

    @Test
    void longCases_shouldReachTheirModelCall_whenTheFakeLlmAnswers() {
        List<String> keys = new CopyOnWriteArrayList<>();
        doAnswer(call -> {
            LlmCallContext context = contextHolder.get();
            keys.add(context == null ? "?" : context.feature() + "/" + context.operation());
            return call.callRealMethod();
        }).when(llm).complete(anyString(), anyList(), anyString(), anyList(), anyMap());

        // one case per key, and the short review too: it is a second path under the same key
        Map<String, EvalCase> picked = new LinkedHashMap<>();
        for (EvalCase c : EvalCase.load("long")) {
            picked.putIfAbsent(c.feature() + "#" + c.input().getOrDefault("variant", ""), c);
        }
        Set<String> wanted = Stream.concat(cases.features().stream(), cases.stages().stream())
            .collect(Collectors.toSet());

        List<String> unreached = new ArrayList<>();
        for (EvalCase c : picked.values()) {
            keys.clear();
            EvalClock.at(c.asOf());
            try {
                UUID user = personas.seed(c.persona(), c.asOf());
                LlmActorContext.runAsCaptured(user, () -> cases.prepare(c, user));
                LlmActorContext.runAsCaptured(user, () -> cases.run(c, user));
            } finally {
                EvalClock.reset();
            }
            if (!keys.contains(c.feature())) {
                unreached.add(c.id() + " -> " + keys);
            }
        }
        assertThat(picked.values()).extracting(EvalCase::feature).containsAll(wanted);
        assertThat(unreached).isEmpty();
    }

    @Test
    void caseFile_shouldLoadAndNameOnlyKnownKeys() {
        List<EvalCase> all = EvalCase.load("long");

        assertThat(all).isNotEmpty();
        assertThat(all).allSatisfy(c -> {
            assertThat(cases.features()).contains(c.feature());
            assertThat(personas.all()).extracting(p -> p.id()).contains(c.persona());
        });
        for (String key : cases.features()) {
            assertThat(all).filteredOn(c -> c.feature().equals(key)).extracting(EvalCase::half)
                .contains(EvalCase.TUNING, EvalCase.HELD);
        }
    }
}
