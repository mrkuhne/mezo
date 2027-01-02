package io.mrkuhne.mezo.feature.boop.service;

import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestComponent;

/** Makes the night's words be written in the caller's own thread and transaction: the page does it in the background. */
@TestComponent
public class NightScenario {

    @Autowired private NightReviewWriter writer;

    public void writes(UUID owner, LocalDate day) {
        writer.write(owner, day, NightFacts.of(NightFactsTest.night(day, "Oura", 350, 65, 85, 200, 25, 52), List.of(), 480,
            LocalTime.of(22, 45), BoopBriefFixtures.day(null, null, List.of()), null, null));
    }
}
