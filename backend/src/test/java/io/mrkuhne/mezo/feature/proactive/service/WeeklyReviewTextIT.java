package io.mrkuhne.mezo.feature.proactive.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.lifelog.FactSamples;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.proactive.repository.WeeklyReviewRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.RecordingCompanionLlm;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

/** A review is written again as it was: the full one with the good model, the short one short (mezo-r36n9.585). */
@Transactional
@ActiveProfiles("companion-fake")
@Import({FactSamples.class, RecordingCompanionLlm.class})
class WeeklyReviewTextIT extends AbstractIntegrationTest {

    @Autowired private WeeklyReviewText text;
    @Autowired private WeeklyReviewGenerator generator;
    @Autowired private WeeklyReviewRepository reviews;
    @Autowired private RecordingCompanionLlm recorder;
    @Autowired private FactSamples samples;

    private final LocalDate week = LocalDate.now(FactSamples.ZONE)
        .with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY)).minusWeeks(1);
    private UUID owner;

    @BeforeEach
    void aWeekWithAMeal() {
        owner = samples.owner();
        samples.facts(week.plusDays(1)).get(FactType.MEAL).accept(owner);
    }

    /** A month without the full review leaves the full text alone; it never comes back shorter. */
    @Test
    void shortReviewNeverReplacesAFullOne() {
        generator.generate(owner, week, false);

        assertThat(text.credit(owner, week)).isEqualTo(CreditFeature.WEEKLY_REVIEW);
        assertThat(again().method()).isEqualTo("completeSmart");
        assertThat(again().prompt()).doesNotContain("RÖVID VÁLTOZAT");
    }

    @Test
    void aShortReviewStaysShort() {
        generator.generate(owner, week, true);

        assertThat(text.credit(owner, week)).isEqualTo(CreditFeature.BASE_AI);
        assertThat(again().method()).isEqualTo("complete");
        assertThat(again().prompt()).contains("RÖVID VÁLTOZAT");
        assertThat(text.credit(owner, week)).isEqualTo(CreditFeature.BASE_AI);
    }

    private RecordingCompanionLlm.Call again() {
        recorder.forget();
        text.write(owner, week, text.context(owner, week)).orElseThrow().run();
        assertThat(reviews.findByCreatedByAndWeekStart(owner, week)).isPresent();
        return recorder.calls().stream()
            .filter(call -> call.label().feature().equals(AiFeature.WEEKLY_REVIEW.feature())).findFirst().orElseThrow();
    }
}
