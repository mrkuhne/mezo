package io.mrkuhne.mezo.feature.companion.eval;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.llm.AnswerMode;
import io.mrkuhne.mezo.feature.companion.service.FastPathClassifier;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import java.util.ArrayList;
import java.util.List;
import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.TestPropertySource;

/**
 * mezo-r36n9.453 Task 3 quality gate, against the REAL cheap model (needs OPENAI_API_KEY):
 * {@code ./mvnw test -Dtest=FastPathClassifierEvalIT -Dmezo.excludedTestGroups= -Dmezo.test.use-testcontainers=true}.
 * Pass: no deep question goes fast, at least 16 of 20 simple requests do. The messages are invented examples.
 */
@Tag("eval")
@TestPropertySource(properties = {
    "mezo.feature.companion.enabled=true",
    "mezo.companion.llm.provider=openai",
    "spring.ai.openai.api-key=${OPENAI_API_KEY:missing-OPENAI_API_KEY}",
    "mezo.companion.conversation.fast-path.enabled=true",
    "logging.level.io.mrkuhne.mezo.feature.companion.service.FastPathClassifier=DEBUG"
})
class FastPathClassifierEvalIT extends AbstractIntegrationTest {

    private static final List<String> SIMPLE = List.of(
        "ettem két tojást pirítóssal", "rögzítsd a mai futásomat, 5 km 28 perc alatt", "holnapra tegyél be egy lábnapot",
        "ittam egy kávét tejjel", "ma 78,4 kiló voltam", "7 órát aludtam", "ebédre csirkemell rizzsel, kb 400 g",
        "mennyi fehérjét ettem ma?", "köszi!", "szia Boop", "jegyezd fel hogy fáj a vállam ma", "ittam fél liter vizet",
        "adj hozzá a heti tervhez egy úszást csütörtökre", "vacsorára egy tál gulyásleves volt", "mennyit aludtam tegnap?",
        "rögzíts 3 sorozat fekvenyomást 60 kg-mal 8 ismétléssel", "töröld a mai második uzsonnát", "jó reggelt",
        "egy banán és egy joghurt volt délelőtt", "mennyi kalóriát ettem eddig ma?");
    private static final List<String> DEEP = List.of(
        "miért vagyok mindig fáradt délután?", "mit csináljak, hogy jobban aludjak?",
        "szerinted túl sokat edzek mostanában?", "hogyan változott az energiám az elmúlt két hétben?",
        "mi lehet az oka, hogy nem fogyok?", "szomorú vagyok ma, nem tudom miért",
        "megéri reggel edzeni vagy inkább este?", "nézd át a heti étkezésemet, mit javítanál?",
        "miért fáj a térdem futás után?", "hogyan kezdjek bele egy maraton felkészülésbe?");

    @Autowired private FastPathClassifier fastPathClassifier;

    @Test
    void measure() {
        List<String> missedSimple = new ArrayList<>();
        List<String> deepGoneFast = new ArrayList<>();
        for (String message : SIMPLE) {
            if (fastPathClassifier.effectiveMode(message, AnswerMode.ADAPTIVE) != AnswerMode.FAST) {
                missedSimple.add(message);
            }
        }
        for (String message : DEEP) {
            if (fastPathClassifier.effectiveMode(message, AnswerMode.ADAPTIVE) == AnswerMode.FAST) {
                deepGoneFast.add(message);
            }
        }
        System.out.printf("FASTPATH-EVAL simple fast %d/20, missed %s; deep gone fast %d/10 %s%n",
            20 - missedSimple.size(), missedSimple, deepGoneFast.size(), deepGoneFast);
        assertThat(deepGoneFast).isEmpty();
        assertThat(20 - missedSimple.size()).isGreaterThanOrEqualTo(16);
    }
}
