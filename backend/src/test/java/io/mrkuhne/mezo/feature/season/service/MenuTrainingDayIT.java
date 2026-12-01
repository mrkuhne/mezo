package io.mrkuhne.mezo.feature.season.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.SeasonMenuDay;
import io.mrkuhne.mezo.api.dto.SeasonMenuMeal;
import io.mrkuhne.mezo.api.dto.SeasonMenuWeek;
import io.mrkuhne.mezo.feature.meal.service.FuelDayService;
import io.mrkuhne.mezo.feature.meal.service.dayplan.DayPlanService;
import io.mrkuhne.mezo.feature.nutrition.service.dayplan.DayPlanWindow;
import io.mrkuhne.mezo.feature.nutrition.service.dayplan.RecipeCandidate;
import io.mrkuhne.mezo.feature.nutrition.service.dayplan.Suggestion;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.feature.recipe.entity.RecipeEntity;
import io.mrkuhne.mezo.feature.recipe.entity.RecipeIngredientEntity;
import io.mrkuhne.mezo.feature.recipe.repository.RecipeRepository;
import io.mrkuhne.mezo.feature.season.SeasonFixture;
import io.mrkuhne.mezo.feature.season.entity.SeasonEntity;
import io.mrkuhne.mezo.feature.season.port.SeasonMenuSourcePort;
import io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import io.mrkuhne.mezo.support.populator.PlannedSkipPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import jakarta.persistence.EntityManager;
import java.math.BigDecimal;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.temporal.TemporalAdjusters;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.assertj.core.data.Offset;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.transaction.annotation.Transactional;

/**
 * Planned training counts in the weekly menu (mezo-r36n9.146, owner decision 2026-12-01): a training day's frame is the
 * season preview's training day, for every recipe order. The planner sorts recipes by their (random) id, so the rows
 * are saved first and their contents dealt out in id order. The served Étel target still rises only with the log.
 */
@Transactional
@Import(SeasonFixture.class)
class MenuTrainingDayIT extends AbstractIntegrationTest {

    private static final LocalDate MON = LocalDate.now().with(TemporalAdjusters.next(DayOfWeek.MONDAY));

    @Autowired private SeasonFixture fixture;
    @Autowired private SeasonService seasonService;
    @Autowired private MenuService menuService;
    @Autowired private SeasonPreviewService previewService;
    @Autowired private SeasonMenuSourcePort source;
    @Autowired private RecipeRepository recipeRepository;
    @Autowired private PantryItemPopulator pantry;
    @Autowired private EntityManager em;
    @Autowired private DayPlanService dayPlans;
    @Autowired private FuelDayService fuelDays;
    @Autowired private TrainPopulator train;
    @Autowired private PlannedSkipPopulator skips;

    private record Spec(String name, String category, int grams) { }

    private static final Map<String, List<Spec>> LIB = new LinkedHashMap<>();
    static {
        LIB.put("breakfast", List.of(new Spec("Zabkása", "breakfast", 545), new Spec("Rántotta", "breakfast", 520)));
        LIB.put("lunch", List.of(new Spec("Csirkés rizstál", "lunch", 700), new Spec("Pulykás wok", "lunch", 680)));
        LIB.put("snack", List.of(new Spec("Túró, alma", "snack", 230), new Spec("Joghurt dióval", "snack", 210)));
        LIB.put("dinner", List.of(new Spec("Lazac", "dinner", 640), new Spec("Gulyás", "dinner", 660),
            new Spec("Lencsefőzelék", "dinner", 620)));
    }

    private static <T> List<List<T>> perms(List<T> in) {
        if (in.size() <= 1) return List.of(in);
        List<List<T>> out = new ArrayList<>();
        for (int i = 0; i < in.size(); i++) {
            List<T> rest = new ArrayList<>(in);
            T head = rest.remove(i);
            for (List<T> p : perms(rest)) {
                List<T> one = new ArrayList<>(List.of(head));
                one.addAll(p);
                out.add(one);
            }
        }
        return out;
    }

    private static List<Map<String, List<Spec>>> orders() {
        List<Map<String, List<Spec>>> out = new ArrayList<>();
        for (var b : perms(LIB.get("breakfast"))) for (var l : perms(LIB.get("lunch")))
            for (var s : perms(LIB.get("snack"))) for (var d : perms(LIB.get("dinner"))) {
                Map<String, List<Spec>> o = new LinkedHashMap<>();
                o.put("breakfast", b); o.put("lunch", l); o.put("snack", s); o.put("dinner", d);
                out.add(o);
            }
        return out;
    }

    private static String label(Map<String, List<Spec>> o) {
        return o.values().stream().map(v -> v.stream().map(Spec::name).collect(Collectors.joining(">")))
            .collect(Collectors.joining(" | "));
    }

    /** Saves the nine rows, then gives the contents out in ascending id order, so the planner sees exactly {@code o}. */
    private UUID world(String email, Map<String, List<Spec>> o) {
        UUID owner = fixture.owner(email);
        PantryItemEntity item = pantry.createPricedFood(owner, "Zabpehely", "grains", null, null, (short) 1);
        List<RecipeEntity> all = new ArrayList<>();
        o.forEach((cat, specs) -> {
            List<RecipeEntity> rows = new ArrayList<>();
            for (Spec ignored : specs) rows.add(row(owner, cat, item));
            rows.sort(Comparator.comparing(r -> r.getId().toString()));
            for (int i = 0; i < rows.size(); i++) {
                rows.get(i).setName(specs.get(i).name());
                rows.get(i).getLines().get(0).setAmount(BigDecimal.valueOf(specs.get(i).grams()));
                recipeRepository.saveAndFlush(rows.get(i));
            }
            all.addAll(rows);
        });
        SeasonEntity s = seasonService.activate(owner, seasonService.create(owner, SeasonFixture.draft()).getId());
        seasonService.putRecipes(owner, s.getId(), all.stream().map(RecipeEntity::getId).toList(),
            all.stream().map(RecipeEntity::getId).collect(Collectors.toSet()));
        em.flush();
        return owner;
    }

    private RecipeEntity row(UUID owner, String category, PantryItemEntity item) {
        RecipeEntity r = new RecipeEntity();
        r.setCreatedBy(owner);
        r.setName("x");
        r.setCategory(category);
        r.setServings(1);
        r.setPrepMins(10);
        r.setTags(List.of());
        r.setNovaDominant((short) 1);
        RecipeIngredientEntity l = new RecipeIngredientEntity();
        l.setRecipe(r);
        l.setCreatedBy(owner);
        l.setPantryItemId(item.getId());
        l.setAmount(BigDecimal.ONE);
        l.setUnit("g");
        l.setLineOrder(0);
        l.setSnapshotName("Zabpehely");
        l.setSnapshotPer(new BigDecimal("100"));
        l.setSnapshotBasisUnit("g");
        l.setSnapshotKcal(new BigDecimal("110"));
        l.setSnapshotProteinG(new BigDecimal("10"));
        l.setSnapshotCarbsG(new BigDecimal("10"));
        l.setSnapshotFatG(new BigDecimal("3"));
        r.getLines().add(l);
        return recipeRepository.saveAndFlush(r);
    }

    private static int total(MenuPlanner.MenuWeek w, LocalDate d) {
        return w.meals().stream().filter(p -> p.date().equals(d)).mapToInt(MenuPlanner.Pick::kcal).sum();
    }

    private static final String FROM_MENU = "ez szerepel a jóváhagyott heti menüdben";
    private static final LocalDate TUE = MON.plusDays(1); // gym 17:30 + volleyball 19:00
    private static final LocalDate WED = MON.plusDays(2); // rest

    private static int budget(MenuPlanner.DayBudget d) {
        return d.windows().stream().mapToInt(w -> w.budget().kcal()).sum();
    }

    private List<MenuPlanner.DayBudget> days(UUID owner) {
        return source.frames(owner, MON, MON.plusDays(6)).stream().map(MenuService::day).toList();
    }

    private int served(UUID owner, LocalDate date) {
        return fuelDays.getDay(owner, date).getTargets().getKcal().intValue();
    }

    /** The recipes the day plan offers from the approved menu, one per window. */
    private List<UUID> fromMenu(UUID owner, LocalDate date) {
        return dayPlans.plan(owner, date, LocalTime.of(0, 1)).windows().stream().map(DayPlanWindow::suggestion)
            .filter(s -> s != null && FROM_MENU.equals(s.reason())).map(Suggestion::recipeId).toList();
    }

    private static List<UUID> menuOf(SeasonMenuWeek w, LocalDate date) {
        return w.getDays().stream().filter(d -> d.getDate().equals(date)).flatMap(d -> d.getMeals().stream())
            .map(SeasonMenuMeal::getRecipeId).toList();
    }

    private void logTuesday(UUID owner) {
        UUID meso = train.createActiveMeso(owner).getId();
        train.createCompletedInstanceStartedAt(owner, train.createTemplateDay(owner, meso, "Kedd"), TUE,
            LocalTime.of(17, 30));
        train.withKcal(train.createSportSessionAt(owner, TUE, "19:00", 90), 360);
        em.flush();
    }

    @Test
    void framesCarryTheDaysPlannedTrainingLikeThePreview() {
        UUID owner = world("menu-train-frames@test.local", orders().get(0));
        SeasonEntity planned = fixture.plannedSeason(fixture.owner("menu-train-preview@test.local"), SeasonFixture.draft());
        var preview = previewService.preview(planned.getCreatedBy(), planned.getId(), SeasonFixture.draft()).after();

        List<MenuPlanner.DayBudget> days = days(owner);

        assertThat(preview.trainSportDayKcal()).isGreaterThan(preview.trainDayKcal());
        assertThat(preview.trainDayKcal()).isGreaterThan(preview.restDayKcal());
        assertThat(days).hasSize(7).allSatisfy(d -> assertThat(budget(d)).as(d.date() + " " + d.kind())
            .isCloseTo((int) switch (d.kind()) {
                case MenuPlanner.KIND_REST -> preview.restDayKcal();
                case MenuPlanner.KIND_TRAINING_SPORT -> preview.trainSportDayKcal();
                default -> preview.trainDayKcal();
            }, Offset.offset(3))); // the window split rounds each window
        // the Étel target does not follow the plan, only the log (mezo-tb3s2)
        assertThat(served(owner, MON)).isEqualTo(served(owner, WED));
        assertThat(served(owner, TUE)).isEqualTo(served(owner, WED));
    }

    @Test
    void everyRecipeOrderGivesActiveDaysMoreThanRestDays() {
        List<Map<String, List<Spec>>> orders = orders();
        UUID owner = world("menu-train-orders@test.local", orders.get(0));
        List<MenuPlanner.DayBudget> days = days(owner);
        Map<String, RecipeCandidate> byName = source.recipes(owner).stream()
            .collect(Collectors.toMap(RecipeCandidate::name, r -> r));
        assertThat(orders).hasSize(48);
        for (int variant = 0; variant < 6; variant++) {
            for (Map<String, List<Spec>> o : orders) {
                List<RecipeCandidate> cands = new ArrayList<>();
                o.values().forEach(specs -> {
                    for (int i = 0; i < specs.size(); i++) {
                        RecipeCandidate c = byName.get(specs.get(i).name());
                        cands.add(new RecipeCandidate(new UUID(c.category().ordinal(), i), c.name(), c.category(),
                            c.perServing(), c.starred(), c.nova(), c.allergens(), c.lactoseFree()));
                    }
                });
                MenuPlanner.MenuWeek w = MenuPlanner.plan(days, cands, source.profile(owner), 4, variant);
                int maxRest = days.stream().filter(d -> d.kind().equals(MenuPlanner.KIND_REST))
                    .mapToInt(d -> total(w, d.date())).max().orElseThrow();
                int minActive = days.stream().filter(d -> !d.kind().equals(MenuPlanner.KIND_REST))
                    .mapToInt(d -> total(w, d.date())).min().orElseThrow();
                assertThat(minActive).as("variant " + variant + ", " + label(o)).isGreaterThan(maxRest);
            }
        }
    }

    /** The order that used to turn MenuServiceIT red (2252 vs 2265), through the real generation. */
    @Test
    void theOrderThatFailedGivesMondayMoreThanWednesday() {
        Map<String, List<Spec>> failing = orders().stream()
            .filter(o -> label(o).startsWith("Zabkása>Rántotta | Csirkés rizstál>Pulykás wok")
                && label(o).endsWith("Lencsefőzelék>Gulyás>Lazac"))
            .findFirst().orElseThrow();
        UUID owner = world("menu-train-failing@test.local", failing);

        Map<LocalDate, Integer> kcal = menuService.generate(owner, MON).getDays().stream()
            .collect(Collectors.toMap(SeasonMenuDay::getDate, SeasonMenuDay::getKcal));

        assertThat(kcal.get(MON)).isGreaterThan(kcal.get(WED));
        assertThat(kcal.get(TUE)).isGreaterThan(kcal.get(MON));
    }

    @Test
    void approvedMealsStayInTheDayPlanBeforeAndAfterTheTrainingIsLogged() {
        UUID owner = world("menu-train-log@test.local", orders().get(0));
        SeasonMenuWeek week = menuService.approve(owner, menuService.generate(owner, MON).getId());
        em.flush();
        int rest = served(owner, WED);

        for (LocalDate d = MON; !d.isAfter(MON.plusDays(6)); d = d.plusDays(1)) {
            assertThat(fromMenu(owner, d)).as("before logging " + d).containsExactlyInAnyOrderElementsOf(menuOf(week, d));
        }
        assertThat(served(owner, TUE)).isEqualTo(rest);
        // the windows he sees stay on the served target: the menu basis never leaks into them
        assertThat(dayPlans.plan(owner, TUE, LocalTime.of(0, 1)).windows().stream()
            .mapToInt(w -> w.budget().kcal()).sum()).isCloseTo(rest, Offset.offset(3));
        int before = days(owner).stream().filter(d -> d.date().equals(TUE)).mapToInt(MenuTrainingDayIT::budget)
            .findFirst().orElseThrow();

        logTuesday(owner);

        assertThat(served(owner, TUE)).isGreaterThan(rest);
        assertThat(fromMenu(owner, TUE)).as("after logging").containsExactlyInAnyOrderElementsOf(menuOf(week, TUE));
        // the log replaces the planned share: a fully logged day's frame is exactly what the room serves
        int after = days(owner).stream().filter(d -> d.date().equals(TUE)).mapToInt(MenuTrainingDayIT::budget)
            .findFirst().orElseThrow();
        assertThat(after).isCloseTo(served(owner, TUE), Offset.offset(3));
        assertThat(after).isCloseTo(before, Offset.offset(100));
    }

    @Test
    void refitOfAnUnchangedApprovedWeekChangesNothing() {
        UUID owner = world("menu-train-refit@test.local", orders().get(0));
        SeasonMenuWeek week = menuService.approve(owner, menuService.generate(owner, MON).getId());
        em.flush();

        menuService.refit(owner, MON);
        em.flush();
        em.clear();

        SeasonMenuWeek after = menuService.get(owner, MON);
        assertThat(after.getDays()).flatExtracting(SeasonMenuDay::getMeals).noneMatch(SeasonMenuMeal::getChanged);
        assertThat(after.getDays()).extracting(SeasonMenuDay::getKcal)
            .isEqualTo(week.getDays().stream().map(SeasonMenuDay::getKcal).toList());
    }

    @Test
    void aSkippedGymDayIsPlannedLikeARestDay() {
        UUID owner = world("menu-train-skip@test.local", orders().get(0));
        skips.create(owner, MON, PlannedSkipEntity.Kind.GYM, null, null, null, PlannedSkipEntity.Reason.TIRED);
        em.flush();

        Map<LocalDate, Integer> budgets = days(owner).stream()
            .collect(Collectors.toMap(MenuPlanner.DayBudget::date, MenuTrainingDayIT::budget));

        assertThat(budgets.get(MON)).isCloseTo((int) budgets.get(WED), Offset.offset(3));
        assertThat(budgets.get(MON.plusDays(4))).isGreaterThan(budgets.get(WED)); // Friday's gym still counts
    }
}
