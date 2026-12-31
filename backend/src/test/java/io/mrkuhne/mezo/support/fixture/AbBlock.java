package io.mrkuhne.mezo.support.fixture;

import io.mrkuhne.mezo.api.dto.GymExerciseInput;
import io.mrkuhne.mezo.api.dto.MesoDayInput;
import io.mrkuhne.mezo.api.dto.MesoTemplateUpsertRequest;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.TemporalAdjusters;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/**
 * A block that alternates two weeks (mezo-r36n9.593): four workouts on five days, week A = A · Kar 1 · B · Kar 2 · A,
 * week B = B · Kar 1 · A · Kar 2 · B, the weekend is rest. Numbers invented. Workout A is the only one with back work, so
 * the back gets two sessions in week A and one in week B.
 */
public final class AbBlock {

    public static final UUID KEY_A = UUID.fromString("00000000-0000-4000-8000-00000000000a");
    public static final UUID KEY_B = UUID.fromString("00000000-0000-4000-8000-00000000000b");
    public static final UUID KEY_ARM1 = UUID.fromString("00000000-0000-4000-8000-0000000000c1");
    public static final UUID KEY_ARM2 = UUID.fromString("00000000-0000-4000-8000-0000000000c2");
    private static final List<String> DAYS = List.of("Hét", "Kedd", "Sze", "Csü", "Pén", "Szo", "Vas");

    private AbBlock() {}

    public static LocalDate thisMonday() {
        return LocalDate.now(ZoneId.of("Europe/Budapest")).with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
    }

    public static MesoTemplateUpsertRequest template(int weeks) {
        return template(weeks, days());
    }

    /** The curve is a one-week block's on purpose: the server writes the one that goes by rounds. */
    public static MesoTemplateUpsertRequest template(int weeks, List<MesoDayInput> days) {
        List<MesoTemplateUpsertRequest.PhaseCurveEnum> curve = new ArrayList<>();
        for (int w = 1; w < weeks; w++) {
            curve.add(w == 1 ? MesoTemplateUpsertRequest.PhaseCurveEnum.MEV : MesoTemplateUpsertRequest.PhaseCurveEnum.MAV);
        }
        curve.add(MesoTemplateUpsertRequest.PhaseCurveEnum.DELOAD);
        return MesoTemplateUpsertRequest.builder().title("Váltott").shortTitle("Váltott").weeks(weeks)
            .split("Teljes test + kar").style("RP").phaseCurve(curve).days(days).build();
    }

    public static List<MesoDayInput> days() {
        List<MesoDayInput> out = new ArrayList<>();
        List<Workout> a = List.of(Workout.A, Workout.ARM1, Workout.B, Workout.ARM2, Workout.A);
        List<Workout> b = List.of(Workout.B, Workout.ARM1, Workout.A, Workout.ARM2, Workout.B);
        week("A", a, out);
        week("B", b, out);
        return out;
    }

    /** The same plan, but week B rests on Friday: five days in week A, four in week B. */
    public static List<MesoDayInput> fridayOffInB() {
        List<MesoDayInput> out = days();
        out.set(11, MesoDayInput.builder().day("Pén").type("Pihenőnap").weekVariant("B").build());
        return out;
    }

    private static void week(String letter, List<Workout> plan, List<MesoDayInput> out) {
        for (int d = 0; d < 7; d++) {
            out.add(d < plan.size() ? day(letter, DAYS.get(d), plan.get(d))
                : MesoDayInput.builder().day(DAYS.get(d)).type("Pihenőnap").weekVariant(letter).build());
        }
    }

    public static MesoDayInput day(String letter, String label, Workout w) {
        return MesoDayInput.builder().day(label).type(w.title).muscle(w.exercises().get(0).getMuscle()).weekVariant(letter)
            .workoutKey(w.key).exercises(w.exercises()).build();
    }

    public enum Workout {
        A("A edzés", KEY_A), B("B edzés", KEY_B), ARM1("Kar 1", KEY_ARM1), ARM2("Kar 2", KEY_ARM2);

        public final String title;
        public final UUID key;

        Workout(String title, UUID key) {
            this.title = title;
            this.key = key;
        }

        public List<GymExerciseInput> exercises() {
            return switch (this) {
                case A -> List.of(exercise("Húzódzkodás", "back", 3), exercise("Román felhúzás", "ham", 3));
                case B -> List.of(exercise("Vállnyomás", "shoulder", 3), exercise("Bolgár guggolás", "quad", 3));
                case ARM1 -> List.of(exercise("Ferde nyomás", "chest", 3), exercise("Kalapács", "biceps", 3));
                case ARM2 -> List.of(exercise("Fekvenyomás", "chest", 3), exercise("Koponyazúzó", "triceps", 3));
            };
        }
    }

    public static GymExerciseInput exercise(String name, String muscle, int sets) {
        return GymExerciseInput.builder().name(name).muscle(muscle).warmupSets(0).workingSets(sets).repMin(8).repMax(12)
            .targetRIR(2).type(GymExerciseInput.TypeEnum.COMPOUND).build();
    }
}
