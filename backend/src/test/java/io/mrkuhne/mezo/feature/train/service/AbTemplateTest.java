package io.mrkuhne.mezo.feature.train.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.train.entity.json.GymExerciseJson;
import io.mrkuhne.mezo.feature.train.entity.json.MesoDayJson;
import java.util.ArrayList;
import java.util.List;
import org.junit.jupiter.api.Test;

/** The split label's own count of workouts a week follows two weeks that differ (mezo-r36n9.623). */
class AbTemplateTest {

    private static final String LABEL = "Teljes test + kar · 5×/hét";

    @Test
    void weeksOfDifferentLengthSayBothCounts() {
        assertThat(AbTemplate.split(LABEL, days(5, 4))).isEqualTo("Teljes test + kar · A héten 5×, B héten 4×");
    }

    @Test
    void weeksOfTheSameLengthKeepTheOneCount() {
        assertThat(AbTemplate.split(LABEL, days(5, 5))).isEqualTo(LABEL);
    }

    @Test
    void aLabelWithBothCountsFollowsTheNextChange() {
        String both = "Teljes test + kar · A héten 5×, B héten 4×";
        assertThat(AbTemplate.split(both, days(4, 3))).isEqualTo("Teljes test + kar · A héten 4×, B héten 3×");
        assertThat(AbTemplate.split(both, days(4, 4))).isEqualTo("Teljes test + kar · 4×/hét");
        assertThat(AbTemplate.split(both, oneWeek(3))).as("switched off").isEqualTo("Teljes test + kar · 3×/hét");
    }

    @Test
    void anythingElseStaysAsItIs() {
        assertThat(AbTemplate.split("Teljes test + kar", days(5, 4))).isEqualTo("Teljes test + kar");
        assertThat(AbTemplate.split("3-4×/hét", days(5, 4))).isEqualTo("3-4×/hét");
        assertThat(AbTemplate.split(LABEL, oneWeek(3))).as("a one-week plan is not touched").isEqualTo(LABEL);
        assertThat(AbTemplate.split(null, days(5, 4))).isNull();
    }

    private static List<MesoDayJson> days(int a, int b) {
        List<MesoDayJson> out = new ArrayList<>(week("A", a));
        out.addAll(week("B", b));
        return out;
    }

    private static List<MesoDayJson> oneWeek(int training) {
        return week(null, training);
    }

    /** A week of seven days, {@code training} of them with an exercise. */
    private static List<MesoDayJson> week(String letter, int training) {
        List<MesoDayJson> out = new ArrayList<>();
        for (int d = 0; d < 7; d++) {
            List<GymExerciseJson> exercises = d < training ? List.of(new GymExerciseJson(null, "Fekvenyomás", "chest", 0, 3, 8,
                12, 2, null, "compound", null, null, true, null, null, null, null, null, null)) : List.of();
            out.add(new MesoDayJson("d" + d, "Edzés", "", null, null, exercises, letter, null));
        }
        return out;
    }
}
