package io.mrkuhne.mezo.feature.train;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.GymExerciseInput;
import io.mrkuhne.mezo.api.dto.MesoDayInput;
import io.mrkuhne.mezo.api.dto.MesoTemplateResponse;
import io.mrkuhne.mezo.api.dto.MesoTemplateStartRequest;
import io.mrkuhne.mezo.api.dto.MesoTemplateUpsertRequest;
import io.mrkuhne.mezo.api.dto.Technique;
import io.mrkuhne.mezo.api.dto.TechniqueSource;
import io.mrkuhne.mezo.api.dto.TrainingStyle;
import io.mrkuhne.mezo.feature.train.entity.WorkoutSessionEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseCatalogRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.time.temporal.TemporalAdjusters;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.regex.Pattern;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.TestPropertySource;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.node.ArrayNode;
import tools.jackson.databind.node.ObjectNode;

/**
 * A block whose weeks are all the same answers exactly what it answered before the A–B weeks (mezo-r36n9.593): its
 * list, every day's workout, the weekly proposal, the volume arc and the evaluation. The file was recorded on main at
 * {@code ec7a5c3a74}; ids become running numbers, dates offsets from this Monday, empty fields are left out. To record
 * it again on purpose: run with {@code GOLDEN_OUT=<folder>}.
 */
@TestPropertySource(properties = "mezo.volume.weekly-review.mode=manual")
class OneWeekBlockGoldenIT extends ApiIntegrationTest {

    private static final String GOLDEN = "/train/one-week-block.golden.json";
    private static final String STYLED = "/train/one-week-block-styled.golden.json";
    private static final Pattern UUID = Pattern.compile("[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}");
    private static final Pattern INSTANT = Pattern.compile("\\d{4}-\\d{2}-\\d{2}T[0-9:.]+(Z|[+-]\\d{2}:\\d{2})?");
    private static final Pattern DATE = Pattern.compile("\\d{4}-\\d{2}-\\d{2}");
    private static final LocalDate MONDAY = LocalDate.now(ZoneId.of("Europe/Budapest"))
        .with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));

    @Autowired private TrainPopulator train;
    @Autowired private WorkoutSessionRepository sessions;
    @Autowired private io.mrkuhne.mezo.feature.train.repository.ExerciseRepository exercises;
    @Autowired private ExerciseCatalogRepository catalog;

    private final Map<String, String> ids = new HashMap<>();

    @Test
    void itsAnswersAreTheOnesFromBeforeTheTwoWeeks() throws Exception {
        answersOf(template(), GOLDEN);
    }

    /** The same for a block with a training style, its weekly techniques and one of his own (mezo-r36n9.623). */
    @Test
    void soAreTheOnesOfABlockWithAStyleAndTechniques() throws Exception {
        MesoTemplateUpsertRequest styled = template().trainingStyle(TrainingStyle.ALLOUT).techniquesEnabled(true);
        // a technique needs an exercise of the catalogue: its own rules say which ones it may carry
        List<MesoDayInput> days = new ArrayList<>(styled.getDays());
        days.set(1, day("Kedd", "Kar 1", machine("Pec Deck", "pec-deck", "chest-mid").technique(Technique.DROP)
            .techniqueSource(TechniqueSource.OWNER), machine("Leg Extension", "leg-extension", "quad")));
        styled.setDays(days);
        answersOf(styled, STYLED);
    }

    private void answersOf(MesoTemplateUpsertRequest plan, String golden) throws Exception {
        RegisteredUser u = registerUser("Golden");
        HttpHeaders auth = u.headers();
        MesoTemplateResponse template = postForBody("/api/train/meso-templates", plan, auth, HttpStatus.OK,
            MesoTemplateResponse.class);
        JsonNode run = postForBody("/api/train/meso-templates/" + template.getId() + "/start",
            MesoTemplateStartRequest.builder().startDate(MONDAY.minusWeeks(1))
                .status(MesoTemplateStartRequest.StatusEnum.ACTIVE).build(), auth, HttpStatus.OK, JsonNode.class);
        java.util.UUID meso = java.util.UUID.fromString(run.get("id").asString());
        List<WorkoutSessionEntity> days = sessions.findByCreatedByAndMesocycleIdInOrderByOrderIndexAsc(u.id(), List.of(meso));
        for (WorkoutSessionEntity day : days) {
            lastWeek(u, day);
        }

        ObjectNode all = objectMapper.createObjectNode();
        String base = "/api/train/mesocycles/" + meso;
        all.set("proposals", getForBody(base + "/week-proposals", auth, HttpStatus.OK, JsonNode.class));
        all.set("list", getForBody("/api/train/mesocycles", auth, HttpStatus.OK, JsonNode.class));
        all.set("arc", getForBody(base + "/volume-arc", auth, HttpStatus.OK, JsonNode.class));
        all.set("evaluation", getForBody(base + "/evaluation", auth, HttpStatus.OK, JsonNode.class));
        for (WorkoutSessionEntity day : days) {
            all.set("workout " + day.getDayLabel(), getForBody("/api/train/workouts/today?templateSessionId=" + day.getId(),
                auth, HttpStatus.OK, JsonNode.class));
        }
        all.set("template again", postForBody(base + "/save-to-template", null, auth, HttpStatus.OK, JsonNode.class));
        String actual = objectMapper.writerWithDefaultPrettyPrinter().writeValueAsString(plain(all)) + "\n";

        String out = System.getenv("GOLDEN_OUT");
        if (out != null) {
            Files.writeString(Path.of(out, Path.of(golden).getFileName().toString()), actual);
        }
        assertThat(getClass().getResource(golden)).as("the recorded answers").isNotNull();
        assertThat(actual).isEqualTo(new String(getClass().getResourceAsStream(golden).readAllBytes(), StandardCharsets.UTF_8));
    }

    /** Every planned set of the day done a week ago, at the plan's own top and reserve. */
    private void lastWeek(RegisteredUser u, WorkoutSessionEntity day) {
        int weekday = List.of("Hét", "Kedd", "Sze", "Csü", "Pén", "Szo", "Vas").indexOf(day.getDayLabel());
        var planned = exercises.findByCreatedByAndWorkoutSessionIdInOrderByOrderIndexAsc(u.id(), List.of(day.getId()));
        if (planned.isEmpty()) {
            return;
        }
        WorkoutSessionEntity done = train.createWorkoutInstance(u.id(), day, MONDAY.minusWeeks(1).plusDays(weekday), "completed");
        planned.forEach(e -> {
            for (int s = 0; s < e.getWorkingSets(); s++) {
                train.createLoggedSet(u.id(), e.getId(), done.getId(), s, "40", 12, 3);
            }
        });
    }

    private JsonNode plain(JsonNode node) {
        if (node.isObject()) {
            ObjectNode out = objectMapper.createObjectNode();
            node.properties().forEach(f -> {
                if (!f.getValue().isNull()) {
                    out.set(f.getKey(), plain(f.getValue()));
                }
            });
            return out;
        }
        if (node.isArray()) {
            ArrayNode out = objectMapper.createArrayNode();
            node.forEach(n -> out.add(plain(n)));
            return out;
        }
        return node.isString() ? objectMapper.getNodeFactory().stringNode(plain(node.asString())) : node;
    }

    private String plain(String text) {
        String s = UUID.matcher(text).replaceAll(m -> ids.computeIfAbsent(m.group(), k -> "id" + (ids.size() + 1)));
        s = INSTANT.matcher(s).replaceAll("an instant");
        return DATE.matcher(s).replaceAll(m -> "monday%+d".formatted(ChronoUnit.DAYS.between(MONDAY, LocalDate.parse(m.group()))));
    }

    // ── the plan ─────────────────────────────────────────────────────────────────

    private static MesoTemplateUpsertRequest template() {
        List<MesoTemplateUpsertRequest.PhaseCurveEnum> curve = new ArrayList<>(List.of(
            MesoTemplateUpsertRequest.PhaseCurveEnum.MEV, MesoTemplateUpsertRequest.PhaseCurveEnum.MAV,
            MesoTemplateUpsertRequest.PhaseCurveEnum.MAV, MesoTemplateUpsertRequest.PhaseCurveEnum.MRV,
            MesoTemplateUpsertRequest.PhaseCurveEnum.MRV, MesoTemplateUpsertRequest.PhaseCurveEnum.DELOAD));
        return MesoTemplateUpsertRequest.builder().title("Egyhetes").shortTitle("Egyhetes").weeks(6).split("Teljes test")
            .style("RP").phaseCurve(curve).days(List.of(
                day("Hét", "A edzés", exercise("Húzódzkodás", "back", 3), exercise("Román felhúzás", "ham", 3)),
                day("Kedd", "Kar 1", exercise("Ferde nyomás", "chest", 3), exercise("Kalapács", "biceps", 3)),
                day("Sze", "B edzés", exercise("Vállnyomás", "shoulder", 3), exercise("Bolgár guggolás", "quad", 3)),
                day("Csü", "Kar 2", exercise("Fekvenyomás", "chest", 3), exercise("Koponyazúzó", "triceps", 3)),
                day("Pén", "A edzés", exercise("Húzódzkodás", "back", 3), exercise("Román felhúzás", "ham", 3)),
                MesoDayInput.builder().day("Szo").type("Pihenőnap").build(),
                MesoDayInput.builder().day("Vas").type("Pihenőnap").build())).build();
    }

    private static MesoDayInput day(String label, String title, GymExerciseInput... exercises) {
        return MesoDayInput.builder().day(label).type(title).muscle(exercises[0].getMuscle()).exercises(List.of(exercises)).build();
    }

    private GymExerciseInput machine(String name, String slug, String muscle) {
        return exercise(name, muscle, 3).type(GymExerciseInput.TypeEnum.ISOLATION)
            .catalogId(catalog.findBySlug(slug).orElseThrow().getId());
    }

    private static GymExerciseInput exercise(String name, String muscle, int sets) {
        return GymExerciseInput.builder().name(name).muscle(muscle).warmupSets(0).workingSets(sets).repMin(8).repMax(12)
            .targetRIR(2).type(GymExerciseInput.TypeEnum.COMPOUND).build();
    }
}
