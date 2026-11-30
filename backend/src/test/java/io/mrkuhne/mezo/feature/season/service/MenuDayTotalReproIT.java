package io.mrkuhne.mezo.feature.season.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.SeasonMenuWeek;
import io.mrkuhne.mezo.feature.nutrition.service.dayplan.RecipeCandidate;
import io.mrkuhne.mezo.feature.nutrition.service.dayplan.SlotKey;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.feature.recipe.entity.RecipeEntity;
import io.mrkuhne.mezo.feature.recipe.entity.RecipeIngredientEntity;
import io.mrkuhne.mezo.feature.recipe.repository.RecipeRepository;
import io.mrkuhne.mezo.feature.season.SeasonFixture;
import io.mrkuhne.mezo.feature.season.entity.SeasonEntity;
import io.mrkuhne.mezo.feature.season.port.SeasonMenuSourcePort;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.PantryItemPopulator;
import jakarta.persistence.EntityManager;
import java.math.BigDecimal;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.transaction.annotation.Transactional;

/**
 * DO NOT MERGE — diagnosis for mezo-r36n9.146. Same library as {@code MenuServiceIT}, but the recipe ORDER (the planner
 * sorts by id) is controlled: rows are saved first, then the contents are dealt out in id order.
 */
@Transactional
@Import(SeasonFixture.class)
class MenuDayTotalReproIT extends AbstractIntegrationTest {

    private static final LocalDate MON = LocalDate.now().with(TemporalAdjusters.next(DayOfWeek.MONDAY));

    @Autowired private SeasonFixture fixture;
    @Autowired private SeasonService seasonService;
    @Autowired private MenuService menuService;
    @Autowired private SeasonPreviewService previewService;
    @Autowired private SeasonMenuSourcePort source;
    @Autowired private RecipeRepository recipeRepository;
    @Autowired private PantryItemPopulator pantry;
    @Autowired private EntityManager em;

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

    @Test
    void everyOrder() {
        List<Map<String, List<Spec>>> orders = orders();
        UUID owner = world("repro-all@test.local", orders.get(0));
        List<MenuPlanner.DayBudget> days = source.frames(owner, MON, MON.plusDays(6)).stream().map(MenuService::day).toList();
        for (MenuPlanner.DayBudget d : days) {
            System.out.println("REPRO day " + d.date() + " " + d.kind() + " budget="
                + d.windows().stream().mapToInt(w -> w.budget().kcal()).sum() + " windows="
                + MenuPlanner.withPreSession(d).stream().map(w -> w.slot() + ":" + w.budget().kcal()).toList());
        }
        Map<String, RecipeCandidate> byName = source.recipes(owner).stream()
            .collect(Collectors.toMap(RecipeCandidate::name, r -> r));
        for (int variant = 0; variant < 6; variant++) {
            int bad = 0;
            List<String> badOrders = new ArrayList<>();
            int worstOff = 0;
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
                int mon = total(w, MON);
                int wed = total(w, MON.plusDays(2));
                for (MenuPlanner.DayBudget d : days) {
                    int off = total(w, d.date()) - MenuPlanner.withPreSession(d).stream().mapToInt(x -> x.budget().kcal()).sum();
                    if (Math.abs(off) > Math.abs(worstOff)) worstOff = off;
                }
                if (mon <= wed) {
                    bad++;
                    badOrders.add(mon + "<=" + wed + " :: " + label(o));
                }
            }
            System.out.println("REPRO variant=" + variant + " failing=" + bad + "/" + orders.size()
                + " worstDayOffBudget=" + worstOff);
            if (variant < 2) badOrders.forEach(s -> System.out.println("REPRO   " + s));
        }
    }

    /** The preview's own training / rest numbers for the same season, and the 48 orders with budgets scaled to them. */
    @Test
    void whatThePreviewPromisesAndWhatHappensWithThoseBudgets() {
        List<Map<String, List<Spec>>> orders = orders();
        UUID owner = world("repro-preview@test.local", orders.get(0));
        SeasonEntity planned = fixture.plannedSeason(fixture.owner("repro-preview2@test.local"), SeasonFixture.draft());
        var n = previewService.preview(planned.getCreatedBy(), planned.getId(), SeasonFixture.draft()).after();
        System.out.println("REPRO preview train=" + n.trainDayKcal() + " rest=" + n.restDayKcal()
            + " train+sport=" + n.trainSportDayKcal());
        List<MenuPlanner.DayBudget> served = source.frames(owner, MON, MON.plusDays(6)).stream().map(MenuService::day).toList();
        List<MenuPlanner.DayBudget> scaled = served.stream().map(d -> {
            int have = d.windows().stream().mapToInt(w -> w.budget().kcal()).sum();
            int want = switch (d.kind()) {
                case MenuPlanner.KIND_REST -> n.restDayKcal();
                case MenuPlanner.KIND_TRAINING_SPORT -> n.trainSportDayKcal();
                default -> n.trainDayKcal();
            };
            double k = (double) want / have;
            return new MenuPlanner.DayBudget(d.date(), d.kind(), d.sports(), d.windows().stream()
                .map(w -> new MenuPlanner.Window(w.slot(), w.ordinal(), w.label(),
                    new io.mrkuhne.mezo.feature.nutrition.service.dayplan.Macros4((int) Math.round(w.budget().kcal() * k),
                        w.budget().p(), w.budget().c(), w.budget().f()), w.atMin(), w.preSession())).toList());
        }).toList();
        Map<String, RecipeCandidate> byName = source.recipes(owner).stream()
            .collect(Collectors.toMap(RecipeCandidate::name, r -> r));
        for (var e : Map.of("served", served, "scaledToPreview", scaled).entrySet()) {
            int monBad = 0;
            int anyBad = 0;
            int minGap = Integer.MAX_VALUE;
            int total = 0;
            for (int variant = 0; variant < 6; variant++) for (Map<String, List<Spec>> o : orders) {
                List<RecipeCandidate> cands = new ArrayList<>();
                o.values().forEach(specs -> {
                    for (int i = 0; i < specs.size(); i++) {
                        RecipeCandidate c = byName.get(specs.get(i).name());
                        cands.add(new RecipeCandidate(new UUID(c.category().ordinal(), i), c.name(), c.category(),
                            c.perServing(), c.starred(), c.nova(), c.allergens(), c.lactoseFree()));
                    }
                });
                MenuPlanner.MenuWeek w = MenuPlanner.plan(e.getValue(), cands, source.profile(owner), 4, variant);
                total++;
                int gap = total(w, MON) - total(w, MON.plusDays(2));
                minGap = Math.min(minGap, gap);
                if (gap <= 0) monBad++;
                int maxRest = e.getValue().stream().filter(d -> d.kind().equals(MenuPlanner.KIND_REST)).mapToInt(d -> total(w, d.date())).max().orElseThrow();
                int minActive = e.getValue().stream().filter(d -> !d.kind().equals(MenuPlanner.KIND_REST)).mapToInt(d -> total(w, d.date())).min().orElseThrow();
                if (minActive <= maxRest) anyBad++;
            }
            System.out.println("REPRO budgets=" + e.getKey() + " plans=" + total + " Mon<=Wed=" + monBad
                + " minMonMinusWed=" + minGap + " someActiveDay<=someRestDay=" + anyBad);
        }
    }

    /** End to end through {@link MenuService#generate}: each order planned for real; prints Monday vs Wednesday. */
    @Test
    void endToEnd() {
        int n = 0;
        for (Map<String, List<Spec>> o : orders()) {
            UUID owner = world("repro-e2e-" + (n++) + "@test.local", o);
            SeasonMenuWeek w = menuService.generate(owner, MON);
            Map<LocalDate, Integer> kcal = w.getDays().stream().collect(Collectors.toMap(d -> d.getDate(), d -> d.getKcal()));
            int mon = kcal.get(MON);
            int wed = kcal.get(MON.plusDays(2));
            System.out.println("REPRO e2e " + (mon > wed ? "pass " : "FAIL ") + mon + " vs " + wed + " :: " + label(o));
            assertThat(w.getDays()).hasSize(7);
        }
    }
}
