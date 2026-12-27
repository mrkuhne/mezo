package io.mrkuhne.mezo.feature.companion.eval.area;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doAnswer;

import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.eval.EvalCase;
import io.mrkuhne.mezo.feature.companion.eval.EvalClock;
import io.mrkuhne.mezo.feature.companion.eval.ModelComparePersonas;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Test;
import org.mockito.stubbing.Answer;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

/**
 * The pattern area reaches the proposal, the skeptic and the revision (mezo-r36n9.534). Against the fake model, which
 * writes no call record, so the key of each call is read from the call context at the moment the model is called.
 * The fake proposes nothing on its own: the test plants its scripted answer in a journal entry of the seeded user.
 */
@ActiveProfiles("companion-fake")
@Import({PatternCases.class, ModelComparePersonas.class})
class PatternCasesTest extends AbstractIntegrationTest {

    private static final String SCORE = "\"statistical\":0.65,\"confounders\":0.65,\"l3align\":0.65,"
        + "\"actionability\":0.65,\"reasoning\":\"határeset\"";

    @Autowired private PatternCases pattern;
    @Autowired private ModelComparePersonas personas;
    @Autowired private JournalPopulator journal;
    @Autowired private LlmCallContextHolder contextHolder;
    @MockitoSpyBean private CompanionLlm llm;

    @Test
    void patternCases_shouldReachTheirModelCall_whenTheFakeLlmAnswers() {
        Set<String> reached = new LinkedHashSet<>();
        Answer<Object> note = invocation -> {
            var context = contextHolder.get();
            reached.add(context.feature() + "/" + context.operation());
            return invocation.callRealMethod();
        };
        doAnswer(note).when(llm).completeSmart(any(), any());
        doAnswer(note).when(llm).completeSmart(any(), any(), any(), any());

        List<EvalCase> cases = EvalCase.load("pattern");
        EvalCase preview = cases.stream().filter(c -> !PatternCases.isNightly(c)).findFirst().orElseThrow();
        EvalCase nightly = cases.stream().filter(PatternCases::isNightly).findFirst().orElseThrow();

        // the grounded shape the prompt asks for: proposed, then judged by the skeptic
        Object out = runScripted(preview, ref -> "[{\"title\":\"Késői vacsora [fake-critique:{" + escaped(SCORE
            + ",\"grounded\":true,\"contradicted\":false,\"actionable\":true") + "}]\",\"mechanism\":\"m\","
            + "\"category\":\"trigger\",\"observation\":\"o\",\"question\":\"q?\",\"evidenceRefs\":[\"" + ref
            + "\"],\"topicKey\":\"late-meal\"}]");
        assertThat(reached).contains("companion_hypothesis/propose", "companion_hypothesis/critique");
        assertThat(((io.mrkuhne.mezo.feature.companion.eval.AreaCases.Result) out).output()).isNotNull();
        assertThat(pattern.right(preview, out)).isEqualTo(preview.expected() == null ? null
            : preview.expected().get("shouldFind").asBoolean());

        // only a title-and-mechanism answer can be revised, and only on the nightly pass
        reached.clear();
        runScripted(nightly, ref -> "[{\"title\":\"Határeset [fake-critique:{" + escaped(SCORE) + "}]\","
            + "\"mechanism\":\"m\",\"category\":\"trigger\"}]");
        assertThat(reached).contains("companion_hypothesis/propose", "companion_hypothesis/critique",
            "companion_hypothesis/revise");
    }

    @Test
    void caseFile_shouldLoadAndNameOnlyKnownKeys() {
        List<EvalCase> cases = EvalCase.load("pattern");

        assertThat(cases).isNotEmpty();
        assertThat(cases).allSatisfy(c -> assertThat(pattern.features()).contains(c.feature()));
        assertThat(cases).allSatisfy(c -> assertThat(ModelComparePersonas.persona(c.persona())).isNotNull());
        assertThat(cases).allSatisfy(c -> assertThat(c.input()).containsKey("planted"));
        Map<String, Set<String>> halves = cases.stream().collect(Collectors.groupingBy(EvalCase::feature,
            Collectors.mapping(EvalCase::half, Collectors.toSet())));
        assertThat(pattern.features()).allSatisfy(key ->
            assertThat(halves.get(key)).containsExactlyInAnyOrder(EvalCase.TUNING, EvalCase.HELD));
    }

    @Test
    void prepare_shouldApplyEveryMutationOfTheCaseFile() {
        List<String> seen = new ArrayList<>();
        for (EvalCase c : EvalCase.load("pattern")) {
            String mutation = String.valueOf(c.input().get("mutation"));
            if (seen.contains(mutation)) {
                continue;
            }
            seen.add(mutation);
            EvalClock.at(c.asOf());
            try {
                UUID user = personas.seed(c.persona(), c.asOf());
                LlmActorContext.runAsCaptured(user, () -> pattern.prepare(c, user));
            } finally {
                EvalClock.reset();
            }
        }
        assertThat(seen).hasSizeGreaterThan(10);
    }

    private Object runScripted(EvalCase c, java.util.function.Function<String, String> script) {
        EvalClock.install();
        EvalClock.at(c.asOf());
        try {
            UUID user = personas.seed(c.persona(), c.asOf());
            return LlmActorContext.runAsCaptured(user, () -> {
                pattern.prepare(c, user);
                String ref = "journal_entry:" + journal.createEntry(user, c.asOf().minusDays(1),
                    "Ma későn vacsoráztam.", "quickinput").getId();
                journal.createEntry(user, c.asOf().minusDays(1),
                    "[fake-hypotheses:" + script.apply(ref) + "]", "quickinput");
                return pattern.run(c, user);
            });
        } finally {
            EvalClock.reset();
        }
    }

    private static String escaped(String body) {
        return body.replace("\"", "\\\"");
    }
}
