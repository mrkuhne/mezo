package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.train.entity.json.MesoContextJson;
import io.mrkuhne.mezo.feature.train.entity.json.MesoReportJson;
import java.time.LocalDate;
import java.util.List;
import org.junit.jupiter.api.Test;

/** The review read "0 sportedzés" as contradicting twelve gym sessions, and five steps of one record as five records. */
class MesoReviewFactsTest {

    private static final LocalDate DAY = LocalDate.of(2026, 12, 2);

    @Test
    void testOf_shouldKeepTheBestOfEachRecord_whenOneExerciseClimbedInSteps() {
        var records = new MesoReportJson.Records(29, List.of(
                new MesoReportJson.RecordHighlight("Fekvenyomás", "weight", DAY, 82.5),
                new MesoReportJson.RecordHighlight("Fekvenyomás", "weight", DAY, 87.5),
                new MesoReportJson.RecordHighlight("Fekvenyomás", "weight", DAY, 85.0),
                new MesoReportJson.RecordHighlight("Fekvenyomás", "e1rm", DAY, 107.7)));

        String text = MesoReviewFacts.of(new MesoReportJson(null, null, null, records), null);

        assertThat(text).contains("Új rekordok száma: 29 (alább csak a kiemeltek, gyakorlatonként és fajtánként a legjobb)",
                        "Fekvenyomás, súlyrekord (kg), 2026-12-02: 87,5",
                        "Fekvenyomás, becsült maximum rekordja (kg), 2026-12-02: 107,7")
                .doesNotContain("82,5", ": 85\n");
    }

    @Test
    void testOf_shouldSaySportIsNotGym_whenNoSportWasLogged() {
        var totals = new MesoContextJson.Totals(21, 8.0, null, null, null, null, null, 0.0, 0.0, 0.0);

        assertThat(MesoReviewFacts.of(null, new MesoContextJson(List.of(), totals)))
                .contains("a sport és a futás külön napló, a konditermi edzések nincsenek bennük",
                        "a teljes futam átlaga minden mért nap átlaga, nem a heti átlagoké",
                        "konditermen kívüli sport 0 alkalom");
    }
}
