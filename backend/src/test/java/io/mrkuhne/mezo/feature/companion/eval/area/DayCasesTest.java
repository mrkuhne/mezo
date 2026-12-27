package io.mrkuhne.mezo.feature.companion.eval.area;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.doAnswer;

import io.mrkuhne.mezo.api.dto.MealAiDraftItem;
import io.mrkuhne.mezo.api.dto.MealAiDraftResponse;
import io.mrkuhne.mezo.feature.companion.eval.EvalCase;
import io.mrkuhne.mezo.feature.companion.eval.EvalClock;
import io.mrkuhne.mezo.feature.companion.eval.ModelComparePersonas;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.CopyOnWriteArrayList;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

/**
 * The day area on the fake model: every key a case may name reaches the model call production makes, so a paid run
 * cannot silently measure nothing. The fake model writes no llm-log record, so the call is noted on a spy of the
 * fake, together with the context the production code bound around it.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.companion.memory-platform.serving-mode=OLD")
@Import({DayCases.class, ModelComparePersonas.class})
class DayCasesTest extends AbstractIntegrationTest {

    @Autowired
    private DayCases area;
    @Autowired
    private ModelComparePersonas personas;
    @Autowired
    private UserPopulator users;
    @Autowired
    private LlmCallContextHolder contextHolder;
    @MockitoSpyBean
    private FakeCompanionLlm llm;

    @AfterEach
    void resetClock() {
        EvalClock.reset();
    }

    @Test
    void dayCases_shouldReachTheirModelCall_whenTheFakeLlmAnswers() {
        List<String> calls = new CopyOnWriteArrayList<>();
        doAnswer(invocation -> {
            LlmCallContext context = contextHolder.get();
            calls.add(context.feature() + "/" + context.operation());
            return invocation.callRealMethod();
        }).when(llm).complete(anyString(), anyString());

        Set<String> keys = new LinkedHashSet<>(area.features());
        keys.addAll(area.stages());
        List<EvalCase> cases = EvalCase.load("day");
        List<String> unreached = new ArrayList<>();
        for (String key : keys) {
            EvalCase c = cases.stream().filter(x -> x.feature().equals(key)).findFirst().orElseThrow();
            EvalClock.at(c.asOf());
            UUID user = c.persona() == null ? users.createUser().getId() : personas.seed(c.persona(), c.asOf());
            LlmActorContext.runAsCaptured(user, () -> {
                area.prepare(c, user);
                return null;
            });
            calls.clear();
            String failure = LlmActorContext.runAsCaptured(user, () -> {
                try {
                    area.run(c, user);
                    return "";
                } catch (Exception e) {
                    // The fake's answer may not parse (meal draft); only the call itself is asserted here.
                    return e.toString();
                }
            });
            EvalClock.reset();
            if (!calls.contains(key)) {
                unreached.add(key + " calls=" + calls + " " + failure);
            }
        }

        assertThat(unreached).isEmpty();
    }

    @Test
    void right_shouldAcceptOnlyTotalsInsideTheCaseBands_whenTheFeatureIsTheMealDraft() {
        EvalCase c = EvalCase.load("day").stream().filter(x -> x.id().equals("day-mealdraft-m21")).findFirst()
            .orElseThrow();
        var reference = c.expected().get("reference");

        assertThat(area.right(c, draft(reference.get("kcal").asInt(), reference.get("proteinG").asInt(),
            reference.get("carbsG").asInt(), reference.get("fatG").asInt()))).isTrue();
        assertThat(area.right(c, draft(reference.get("kcal").asInt() * 2, reference.get("proteinG").asInt(),
            reference.get("carbsG").asInt(), reference.get("fatG").asInt()))).isFalse();
        assertThat(area.right(c, null)).isFalse();
    }

    private static MealAiDraftResponse draft(int kcal, int protein, int carbs, int fat) {
        return new MealAiDraftResponse().items(List.of(new MealAiDraftItem().amount(BigDecimal.valueOf(200))
            .per(BigDecimal.valueOf(100)).kcal(BigDecimal.valueOf(kcal / 2.0))
            .proteinG(BigDecimal.valueOf(protein / 2.0)).carbsG(BigDecimal.valueOf(carbs / 2.0))
            .fatG(BigDecimal.valueOf(fat / 2.0))));
    }

    @Test
    void caseFile_shouldLoadAndNameOnlyKnownKeys() {
        List<EvalCase> cases = EvalCase.load("day");

        assertThat(cases).isNotEmpty();
        assertThat(cases).allSatisfy(c -> assertThat(area.features()).contains(c.feature()));
        assertThat(cases).extracting(EvalCase::persona).filteredOn(p -> p != null)
            .allSatisfy(p -> assertThat(p).isIn("anna", "bence", "ilona", "mate", "dora", "gabor"));
        assertThat(cases).extracting(EvalCase::id).doesNotHaveDuplicates();
        for (String key : area.features()) {
            assertThat(cases).filteredOn(c -> c.feature().equals(key)).extracting(EvalCase::half)
                .contains(EvalCase.TUNING, EvalCase.HELD);
        }
    }
}
