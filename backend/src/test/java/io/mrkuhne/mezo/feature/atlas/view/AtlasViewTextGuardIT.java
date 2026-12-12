package io.mrkuhne.mezo.feature.atlas.view;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.feature.atlas.view.service.AtlasViewService;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;

/** What a model-written text block may and may not say. */
class AtlasViewTextGuardIT extends AbstractAtlasViewIT {

    private UUID ownerWithSleep() {
        UUID owner = newOwner();
        seedSleep(owner, 6, 0, 7.5, 8);
        return owner;
    }

    @Test
    void testInsight_shouldBeRefused_whenItQuotesANumberNoBlockShows() {
        UUID owner = ownerWithSleep();

        AtlasViewService.Composed c = compose(owner, req("metric", "metric", "SLEEP_DURATION_H", "days", 7),
            req("insight", "text", "Átlagosan 93 órát aludtál."));

        assertThat(c.response().getBlocks()).extracting(AtlasBlock::getType).containsExactly("metric");
        assertThat(c.refusals()).singleElement().asString().contains("Szám forrás nélkül").contains("93");
    }

    @Test
    void testInsight_shouldBeKept_whenTheNumberIsInADataBlock_evenWhenTheTextIsAskedFirst_andWrittenWithAPoint() {
        UUID owner = ownerWithSleep();

        AtlasViewService.Composed c = compose(owner, req("insight", "text", "Az elmúlt 7 napban átlagosan 7.5 órát aludtál."),
            req("metric", "metric", "SLEEP_DURATION_H", "days", 7));

        assertThat(c.refusals()).isEmpty();
        assertThat(c.response().getBlocks()).extracting(AtlasBlock::getType).containsExactly("insight", "metric");
        assertThat(c.response().getBlocks().getFirst().getPayload().get("basis")).isEqualTo("model_text");
    }

    @Test
    void testInsight_shouldAcceptARoundedNumber_butNotAWrongOne() {
        UUID owner = ownerWithSleep();

        AtlasViewService.Composed rounded = compose(owner, req("metric", "metric", "SLEEP_DURATION_H", "days", 7),
            req("insight", "text", "Nagyjából 8 órát aludtál esténként."));
        AtlasViewService.Composed wrong = compose(owner, req("metric", "metric", "SLEEP_DURATION_H", "days", 7),
            req("insight", "text", "Nagyjából 45 órát aludtál esténként."));

        assertThat(rounded.response().getBlocks()).hasSize(2);
        assertThat(wrong.response().getBlocks()).hasSize(1);
    }

    @Test
    void testInsight_shouldBeKept_whenItHasNoNumberAtAll() {
        AtlasViewService.Composed c = compose(newOwner(), req("insight", "text", "Jó úton vagy, tartsd ezt a ritmust."));

        assertThat(c.response().getBlocks()).hasSize(1);
        assertThat(c.response().getBlocks().getFirst().getUncertainty().getReasons()).contains("model_text");
    }

    @Test
    void testInsight_shouldBeRefused_whenItSoundsCausal() {
        UUID owner = ownerWithSleep();

        AtlasViewService.Composed c = compose(owner, req("insight", "text", "A kevés alvás miatt van kevesebb energiád."),
            req("insight", "text", "More steps causes better sleep."));

        assertThat(c.response().getBlocks()).isEmpty();
        assertThat(c.refusals()).hasSize(2).allSatisfy(r -> assertThat(r).containsAnyOf("együtt jár", "goes with"));
    }

    @Test
    void testRecommendation_shouldBeRefused_whenItWordsAStatisticalAssociationAsACause() {
        UUID owner = newOwner();
        for (int ago = 0; ago < 12; ago++) {
            sleep.createSleepLog(owner, today().minusDays(ago), java.math.BigDecimal.valueOf(6 + (ago % 4) * 0.5), 6);
            final int e = 3 + ago % 4;
            checkIns.createCheckIn(owner, today().minusDays(ago), "10:00", c -> c.setEnergy(e));
        }

        AtlasViewService.Composed c = compose(owner,
            req("relationship", "metricX", "SLEEP_DURATION_H", "metricY", "CHECKIN_ENERGY"),
            req("recommendation", "text", "Aludj többet", "reason", "Mert ettől jobb lesz az energiád."));

        assertThat(c.response().getBlocks()).extracting(AtlasBlock::getType).containsExactly("evidence");
        assertThat(c.refusals()).hasSize(1);
    }

    @Test
    void testText_shouldBeRefused_whenItHasMarkupOrScript() {
        AtlasViewService.Composed c = compose(newOwner(), req("insight", "text", "Nézd <script>alert(1)</script> ezt"),
            req("question", "text", "Mi a helyzet? javascript:alert(1)"),
            req("recommendation", "text", "```rm -rf```"));

        assertThat(c.response().getBlocks()).isEmpty();
        assertThat(c.refusals()).hasSize(3);
    }

    @Test
    void testText_shouldBeRefused_whenItGivesDoseOrDiagnosisAdvice() {
        AtlasViewService.Composed c = compose(newOwner(),
            req("recommendation", "text", "Vegyél be egy 20 mg-os tablettát este."),
            req("insight", "text", "Ez valószínűleg depresszió van nálad."),
            req("recommendation", "text", "Take a higher dose of it."));

        assertThat(c.response().getBlocks()).isEmpty();
        assertThat(c.refusals()).hasSize(3);
    }

    @Test
    void testChoice_shouldNeedTwoOptions_andGuardEachOne() {
        AtlasViewService.Composed c = compose(newOwner(),
            req("choice", "text", "Melyiket?", "options", List.of("Reggel", "Este")),
            req("choice", "text", "Melyiket?", "options", List.of("Csak egy")),
            req("choice", "text", "Melyiket?", "options", List.of("Jó", "<b>rossz</b>")));

        assertThat(c.response().getBlocks()).extracting(AtlasBlock::getType).containsExactly("choice");
        assertThat(c.refusals()).hasSize(2);
    }
}
