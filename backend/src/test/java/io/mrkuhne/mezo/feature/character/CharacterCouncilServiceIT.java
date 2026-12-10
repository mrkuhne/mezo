package io.mrkuhne.mezo.feature.character;

import static org.assertj.core.api.Assertions.assertThat;
import io.mrkuhne.mezo.feature.character.repository.*;
import io.mrkuhne.mezo.feature.character.service.*;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.CharacterReplyPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.LocalDate;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;

@ActiveProfiles("companion-fake")
class CharacterCouncilServiceIT extends AbstractIntegrationTest {
    @Autowired private CharacterCouncilService council;
    @Autowired private CharacterCouncilProcessing processing;
    @Autowired private CharacterRunLog runs;
    @Autowired private UserPopulator users;
    @Autowired private CharacterReplyPopulator data;
    @Autowired private CharacterObservationRepository observations;
    @Autowired private CharacterConferenceRepository conferences;
    @Autowired private CharacterService character;
    @Autowired private org.springframework.jdbc.core.JdbcTemplate jdbc;
    @Autowired private StaleClaimReview staleClaims;

    @Test
    void testRun_shouldPublishDailyDiscussionAndConsumeOnce_whenInputsReady() {
        var owner=users.createUser().getId();
        character.overview(owner);
        var day=LocalDate.now();
        var observation=data.observation(owner);
        observation.setDay(day.minusDays(1)); observations.saveAndFlush(observation);
        runs.record(owner,"NIGHTLY",day.minusDays(1),1,1,List.of(),List.of("drill"),null);
        council.run(owner,day);
        var status=processing.status(owner,day);
        assertThat(status.getStatus().getValue()).isEqualTo("COMPLETED");
        var conf=conferences.findByIdAndCreatedBy(status.getConferenceId(),owner).orElseThrow();
        assertThat(conf.getKind()).isEqualTo("DAILY");
        assertThat(conf.getDeliberation().threads()).isNotEmpty();
        assertThat(observations.findById(observation.getId()).orElseThrow().getConsumedByConferenceId()).isEqualTo(conf.getId());
        council.run(owner,day);
        assertThat(conferences.findByCreatedByOrderByGeneratedAtDesc(owner)).hasSize(1);
        assertThat(character.feed(owner,30)).anyMatch(item -> "CONFERENCE_ITEM".equals(item.getSourceType().getValue()));
    }
    @Test
    void testRun_shouldRecoverUnconsumedEvidence_whenOlderThanEditionCatchupWindow() {
        var owner = users.createUser().getId();
        character.overview(owner);
        var day = LocalDate.now();
        var observation = data.observation(owner);
        observation.setDay(day.minusDays(5));
        observations.saveAndFlush(observation);
        runs.record(owner, "NIGHTLY", day.minusDays(1), 0, 0, List.of(), List.of(), null);
        council.run(owner, day);
        assertThat(processing.status(owner, day).getStatus().getValue()).isEqualTo("COMPLETED");
        assertThat(observations.findById(observation.getId()).orElseThrow().getConsumedByConferenceId()).isNotNull();
    }

    @Test
    void testRun_shouldFinishQuietAndConsumeCheckedInput_whenExpertsReturnValidEmptyProposals() {
        var owner = users.createUser().getId();
        character.overview(owner);
        var day = LocalDate.now();
        var observation = data.observation(owner);
        observation.setDay(day.minusDays(1));
        observation.setText("[fake-char-proposals:[]]");
        observations.saveAndFlush(observation);
        runs.record(owner, "NIGHTLY", day.minusDays(1), 1, 1, List.of(), List.of("drill"), null);
        council.run(owner, day);
        assertThat(processing.status(owner, day).getStatus().getValue()).isEqualTo("QUIET");
        assertThat(observations.findById(observation.getId()).orElseThrow().getConsumedByConferenceId()).isNotNull();
        council.run(owner, day);
        assertThat(conferences.findByCreatedByOrderByGeneratedAtDesc(owner)).hasSize(1);
    }

    @Test
    void testRun_shouldLeaveObservationBehind_whenOlderThanFreshWindow() {
        var owner = users.createUser().getId();
        character.overview(owner);
        var day = LocalDate.now();
        var observation = data.observation(owner);
        observation.setDay(day.minusDays(20)); // mezo-r36n9.344: outside the 14-day fresh window
        observations.saveAndFlush(observation);
        runs.record(owner, "NIGHTLY", day.minusDays(1), 0, 0, List.of(), List.of(), null);
        council.run(owner, day);
        assertThat(processing.status(owner, day).getStatus().getValue()).isEqualTo("QUIET");
        assertThat(observations.findById(observation.getId()).orElseThrow().getConsumedByConferenceId()).isNull();
        assertThat(conferences.findByCreatedByOrderByGeneratedAtDesc(owner)).isEmpty();
    }

    @Test
    void testRun_shouldReviewLongUntouchedClaim_whenNoNewObservation() {
        var owner = users.createUser().getId();
        character.overview(owner);
        var day = LocalDate.now();
        var stale = data.claim(owner);
        var fresh = data.claim(owner);
        jdbc.update("update character_claim set updated_at = now() - interval '90 days' where id = ?", stale.getId());
        runs.record(owner, "NIGHTLY", day.minusDays(1), 0, 0, List.of(), List.of(), null);

        council.run(owner, day);

        // the night is not skipped as quiet-without-input: the stale claim went to the experts
        assertThat(processing.status(owner, day).getStatus().getValue()).isIn("COMPLETED", "QUIET");
        assertThat(jdbc.queryForObject("select reviewed_at is not null from character_claim where id = ?",
                Boolean.class, stale.getId())).isTrue();
        assertThat(jdbc.queryForObject("select reviewed_at is null from character_claim where id = ?",
                Boolean.class, fresh.getId())).isTrue();
    }

    @Test
    void testRun_shouldNotStampStaleClaim_whenItsExpertGaveNoAnswer() {
        var owner = users.createUser().getId();
        character.overview(owner);
        var day = LocalDate.now();
        var stale = data.claim(owner);
        // the claim text reaches the expert's prompt; an unparseable scripted answer = a failed expert call
        jdbc.update("update character_claim set text = '[fake-char-proposals:[nem json]]', "
                + "updated_at = now() - interval '90 days' where id = ?", stale.getId());
        runs.record(owner, "NIGHTLY", day.minusDays(1), 0, 0, List.of(), List.of(), null);

        council.run(owner, day);

        assertThat(jdbc.queryForObject("select reviewed_at is null from character_claim where id = ?",
                Boolean.class, stale.getId())).isTrue();
    }

    @Test
    void testMarkReviewed_shouldKeepUpdatedAt_andTakeClaimOutOfTheStaleQueue() {
        var owner = users.createUser().getId();
        character.overview(owner);
        var stale = data.claim(owner);
        jdbc.update("update character_claim set updated_at = now() - interval '90 days' where id = ?", stale.getId());
        assertThat(staleClaims.due(owner, java.time.Instant.now())).extracting(c -> c.getId()).containsExactly(stale.getId());

        staleClaims.markReviewed(owner, List.of(stale.getId()), java.time.Instant.now());

        // a review that keeps a claim must not make it look freshly changed
        assertThat(jdbc.queryForObject("select updated_at < now() - interval '60 days' from character_claim where id = ?",
                Boolean.class, stale.getId())).isTrue();
        assertThat(staleClaims.due(owner, java.time.Instant.now())).isEmpty();
    }
}
