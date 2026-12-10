package io.mrkuhne.mezo.feature.season;

import io.mrkuhne.mezo.feature.season.service.SeasonService;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import io.mrkuhne.mezo.api.dto.RutinApprove;
import io.mrkuhne.mezo.api.dto.RutinGoalOverride;
import io.mrkuhne.mezo.api.dto.SeasonPreview;
import io.mrkuhne.mezo.api.dto.SeasonResponse;
import io.mrkuhne.mezo.feature.fuel.service.FuelSettingsService;
import io.mrkuhne.mezo.feature.nutrition.port.NutritionModePort;
import io.mrkuhne.mezo.feature.nutrition.service.NutritionMode;
import io.mrkuhne.mezo.feature.season.entity.SeasonDraftJson;
import io.mrkuhne.mezo.feature.season.mapper.SeasonMapper;
import io.mrkuhne.mezo.feature.season.port.SeasonSleepPort;
import io.mrkuhne.mezo.feature.season.repository.SeasonRepository;
import io.mrkuhne.mezo.feature.season.service.SeasonApiService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import jakarta.persistence.EntityManager;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.transaction.annotation.Transactional;
import io.mrkuhne.mezo.api.dto.DietSettingsResponse;

/** Rutin (mezo-r36n9.317): the one-call approve, the nutrition mode and the weekday preview. */
@Transactional
@Import(SeasonFixture.class)
class RutinApproveIT extends AbstractIntegrationTest {

    @Autowired private SeasonApiService api;
    @Autowired private SeasonFixture fixture;
    @Autowired private SeasonMapper mapper;
    @Autowired private SeasonRepository seasonRepository;
    @Autowired private SeasonSleepPort sleepPort;
    @Autowired private NutritionModePort nutritionModes;
    @Autowired private FuelSettingsService fuelSettings;
    @Autowired private EntityManager em;
    @Autowired private SeasonService seasonService;
    @Autowired private io.mrkuhne.mezo.feature.nutrition.service.DietSettingsService dietSettings;

    private static SeasonDraftJson rutin(int weeks, String mode, Integer sleepMinutes) {
        return new SeasonDraftJson("Téli Rutin", "cut", new BigDecimal("82.0"), null, null, LocalDate.now(), weeks,
            SeasonFixture.GYM, "17:30", SeasonFixture.SPORT, new SeasonDraftJson.SleepAnchor("WAKE", "06:30"),
            List.of(), null,
            new SeasonDraftJson.Rutin("cut", mode, sleepMinutes, 75,
                List.of(new SeasonDraftJson.GymTime(0, "17:30")),
                List.of(new SeasonDraftJson.SportDetail(1, "hard", "match"))));
    }

    /** The same Rutin with a macro style picked (mezo-r36n9.339). */
    private static SeasonDraftJson styled(String style, Integer gkgX10, Integer fatX10) {
        SeasonDraftJson d = rutin(8, "by_day", null);
        SeasonDraftJson.Rutin r = d.rutin();
        return new SeasonDraftJson(d.title(), d.trajectory(), d.targetWeightKg(), d.ratePctPerWeek(), d.kgPerWeek(),
            d.startDate(), d.weeks(), d.gymDays(), d.gymTime(), d.sport(), d.sleepAnchor(), d.allowedRecipeIds(),
            d.block(), new SeasonDraftJson.Rutin(r.goalKind(), r.nutritionMode(), r.sleepMinutes(), r.sessionMinutes(),
                r.gymTimes(), r.sportDetails(), style, gkgX10, fatX10));
    }

    private RutinApprove body(SeasonDraftJson d) {
        return new RutinApprove().draft(mapper.toDto(d));
    }

    @Test
    void approveCreatesAndActivatesInOneCall() {
        UUID owner = fixture.owner("rutin-approve@test.local");

        SeasonResponse out = api.approveRutin(owner, body(rutin(8, "strong_cycle", 465)).mealsPerDay(4)
            .goalOverrides(List.of(new RutinGoalOverride().key("creatine").value(new BigDecimal("5")))));
        em.flush();

        assertThat(out.getStatus().getValue()).isEqualTo("active");
        assertThat(out.getDraft().getRutin().getGoalKind().getValue()).isEqualTo("cut");
        assertThat(out.getDraft().getRutin().getSportDetails()).hasSize(1);
        assertThat(seasonRepository.findActive(owner)).isPresent();
        assertThat(nutritionModes.modeOf(owner)).isEqualTo(NutritionMode.STRONG_CYCLE);
        assertThat(sleepPort.get(owner).targetMinutes()).isEqualTo(465); // his own length, not the derived 486
        assertThat(fuelSettings.getSettings(owner).getMealsPerDay()).isEqualTo(4);
    }

    /** Final review I2: picking recipes in the Étel menu must keep the Rutin's own choices. */
    @Test
    void pickingRecipesKeepsTheRutin() {
        UUID owner = fixture.owner("rutin-recipes@test.local");
        SeasonResponse out = api.approveRutin(owner, body(rutin(8, "strong_cycle", 465)).mealsPerDay(4));
        em.flush();

        seasonService.putRecipes(owner, out.getId(), List.of(), java.util.Set.of());
        em.flush();

        assertThat(seasonRepository.findById(out.getId()).orElseThrow().getDraft().rutin()).isNotNull();
        assertThat(nutritionModes.modeOf(owner)).isEqualTo(NutritionMode.STRONG_CYCLE);
    }

    /** Final review I4: the phone retries after a timeout the server already committed — one Rutin, not two. */
    @Test
    void retriedApproveReturnsTheSameRutin() {
        UUID owner = fixture.owner("rutin-retry@test.local");
        SeasonResponse first = api.approveRutin(owner, body(rutin(8, "even", 465)).mealsPerDay(4));
        em.flush();

        SeasonResponse again = api.approveRutin(owner, body(rutin(8, "even", 465)).mealsPerDay(4));
        em.flush();

        assertThat(again.getId()).isEqualTo(first.getId());
        assertThat(seasonRepository.findById(first.getId()).orElseThrow().getStatus()).isEqualTo("active");
    }

    @Test
    void approveWritesTheChosenStyle() {
        UUID owner = fixture.owner("rutin-style@test.local");
        api.approveRutin(owner, body(styled("keto", 22, null)).mealsPerDay(4));
        em.flush();

        DietSettingsResponse s = dietSettings.getSettings(owner);
        assertThat(s.getSplitPreset().getValue()).isEqualTo("keto");
        assertThat(s.getProteinGkgX10()).isEqualTo(22);
    }

    @Test
    void approveWithoutStyleLeavesDietSettings() {
        UUID owner = fixture.owner("rutin-nostyle@test.local");
        api.approveRutin(owner, body(rutin(8, "by_day", null)).mealsPerDay(4));
        em.flush();

        assertThat(dietSettings.getSettings(owner).getSplitPreset().getValue()).isEqualTo("balanced");
        assertThat(dietSettings.getSettings(owner).getProteinGkgX10()).isNull();
    }

    @Test
    void previewFollowsTheDraftStyle() {
        UUID owner = fixture.owner("rutin-style-preview@test.local");

        SeasonPreview bal = api.previewDraft(owner, mapper.toDto(styled("balanced", 18, null)));
        SeasonPreview keto = api.previewDraft(owner, mapper.toDto(styled("keto", 18, null)));

        assertThat(keto.getAfter().getDays()).allSatisfy(d -> assertThat(d.getCarbsG()).isLessThanOrEqualTo(50));
        assertThat(bal.getAfter().getDays().get(0).getCarbsG()).isGreaterThan(50);
        assertThat(keto.getAfter().getMacro().getStyles()).hasSize(6);
    }

    @Test
    void previewRecommendsHighProteinForACutWithGym() {
        UUID owner = fixture.owner("rutin-style-rec@test.local");

        SeasonPreview p = api.previewDraft(owner, mapper.toDto(rutin(8, "by_day", null)));

        assertThat(p.getAfter().getMacro().getRecommended().getValue()).isEqualTo("high_protein");
        assertThat(p.getAfter().getMacro().getReasons()).contains("CUT_WITH_GYM");
        assertThat(p.getAfter().getMacro().getStyles())
            .anySatisfy(x -> assertThat(x.getStyle().getValue()).isEqualTo("keto"));
    }

    @Test
    void approveRejectsARutinLongerThanEightWeeks() {
        UUID owner = fixture.owner("rutin-weeks@test.local");

        assertThatThrownBy(() -> api.approveRutin(owner, body(rutin(12, "by_day", null)).mealsPerDay(5)))
            .isInstanceOf(SystemRuntimeErrorException.class);
        assertThat(seasonRepository.findActive(owner)).isEmpty();
    }

    @Test
    void modeIsByDayWithoutARutin() {
        UUID owner = fixture.owner("rutin-nomode@test.local");

        assertThat(nutritionModes.modeOf(owner)).isEqualTo(NutritionMode.BY_DAY);
    }

    @Test
    void previewCarriesSevenDaysInTheDraftsMode() {
        UUID owner = fixture.owner("rutin-preview@test.local");

        SeasonPreview even = api.previewDraft(owner, mapper.toDto(rutin(8, "even", null)));
        SeasonPreview byDay = api.previewDraft(owner, mapper.toDto(rutin(8, "by_day", null)));
        SeasonPreview strong = api.previewDraft(owner, mapper.toDto(rutin(8, "strong_cycle", null)));

        assertThat(even.getAfter().getDays()).hasSize(7);
        assertThat(even.getAfter().getDays().stream().map(d -> d.getKcal()).distinct()).hasSize(1);
        // Wednesday, Saturday, Sunday carry no session in the fixture: by_day serves them less than a gym day
        assertThat(byDay.getAfter().getDays().get(2).getMovementKcal()).isZero();
        assertThat(byDay.getAfter().getDays().get(2).getKcal()).isLessThan(byDay.getAfter().getDays().get(0).getKcal());
        // strong cycle: same kcal as by_day, fewer carbs and more fat on the rest day, a gym day untouched
        assertThat(strong.getAfter().getDays().get(2).getKcal()).isEqualTo(byDay.getAfter().getDays().get(2).getKcal());
        assertThat(strong.getAfter().getDays().get(2).getCarbsG()).isLessThan(byDay.getAfter().getDays().get(2).getCarbsG());
        assertThat(strong.getAfter().getDays().get(2).getFatG()).isGreaterThan(byDay.getAfter().getDays().get(2).getFatG());
        assertThat(strong.getAfter().getDays().get(0)).isEqualTo(byDay.getAfter().getDays().get(0));
        assertThat(even.getAfter().getSleepNeedMin()).isEqualTo(486); // 450 + 6×4 gym + 6×2 sport
        assertThat(api.previewDraft(owner, mapper.toDto(rutin(8, "even", 465))).getAfter().getSleepNeedMin()).isEqualTo(465);
    }
}
