package io.mrkuhne.mezo.feature.character;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.character.detector.DetectorRegistry;
import io.mrkuhne.mezo.feature.character.detector.DetectorSignal;
import io.mrkuhne.mezo.feature.character.entity.CharacterObservationEntity;
import io.mrkuhne.mezo.feature.character.entity.CharacterRunEntity;
import io.mrkuhne.mezo.feature.character.entity.ObservationSignalsEnvelope;
import io.mrkuhne.mezo.feature.character.entity.RunDetectorKeysEnvelope;
import io.mrkuhne.mezo.feature.character.repository.CharacterObservationRepository;
import io.mrkuhne.mezo.feature.character.repository.CharacterRunRepository;
import io.mrkuhne.mezo.feature.character.service.CharacterObservationService;
import io.mrkuhne.mezo.feature.character.service.CharacterSignalReads;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.RecordingCompanionLlm;
import io.mrkuhne.mezo.support.populator.CharacterReplyPopulator;
import io.mrkuhne.mezo.support.populator.CheckInPopulator;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import io.mrkuhne.mezo.support.populator.MealPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import io.mrkuhne.mezo.support.populator.WaterLogPopulator;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.data.domain.Pageable;
import org.springframework.test.context.ActiveProfiles;

/**
 * A finished day is looked at again (mezo-r36n9.585, spec §8): what he logged or corrected after the nightly pass
 * reaches the experts, and what has not changed since costs nothing.
 */
@ActiveProfiles("companion-fake")
@Import(RecordingCompanionLlm.class)
class CharacterObservationAgainIT extends ApiIntegrationTest {

    private static final LocalDate DAY = LocalDate.of(2026, 8, 26);

    @Autowired private CharacterObservationService service;
    @Autowired private CharacterObservationRepository observations;
    @Autowired private CharacterRunRepository runs;
    @Autowired private CharacterReplyPopulator replies;
    @Autowired private CharacterSignalReads reads;
    @Autowired private DetectorRegistry detectors;
    @Autowired private UserPopulator users;
    @Autowired private MealPopulator meals;
    @Autowired private CheckInPopulator checkIns;
    @Autowired private JournalPopulator journal;
    @Autowired private WaterLogPopulator water;
    @Autowired private RecordingCompanionLlm recorder;

    private UUID owner;

    /** He used to log and then stopped: the drill sees that nothing was logged and that the journal is silent. */
    @BeforeEach
    void aQuietDayWasSeen() {
        owner = users.createUser().getId();
        meals.createBareMeal(owner, DAY.minusDays(20), "lunch");
        checkIns.createCheckIn(owner, DAY.minusDays(20), "07:30", 3, 3, "rendben");
        assertThat(service.generateForDay(owner, DAY)).isEqualTo(1);
        recorder.forget();
    }

    @Test
    void changedDayIsObservedAgain() {
        UUID first = only("drill").getId();

        journal.createEntry(owner, DAY, "Mégis írtam valamit.", "quickinput");
        service.generateForDay(owner, DAY);

        assertThat(recorder.calls()).as("the drill about what is left, the psychologist about the entry").hasSize(2);
        assertThat(only("drill").getId()).as("it said the journal was silent").isNotEqualTo(first);
        assertThat(keys(only("drill"))).containsExactly("logging-gap");
        assertThat(keys(only("pszichologus"))).containsExactly("journal-note");
        assertThat(run().getObservationCount()).as("what the run's page lists").isEqualTo(2);
        assertThat(run().getStatus()).isEqualTo("SUCCESS");
    }

    @Test
    void unchangedSignalsMakeNoCall() {
        CharacterRunEntity before = run();

        water.createWaterLog(owner, DAY, 300); // no expert speaks about one glass
        assertThat(service.generateForDay(owner, DAY)).isZero();
        assertThat(service.generateForDay(owner, DAY)).isZero();

        assertThat(recorder.calls()).isEmpty();
        assertThat(all()).hasSize(1);
        assertThat(run().getGeneratedAt()).isEqualTo(before.getGeneratedAt());
    }

    /** The second look is remembered as the first one was. */
    @Test
    void theSecondLookIsNotRepeated() {
        journal.createEntry(owner, DAY, "Mégis írtam valamit.", "quickinput");
        service.generateForDay(owner, DAY);
        recorder.forget();

        assertThat(service.generateForDay(owner, DAY)).isZero();

        assertThat(recorder.calls()).isEmpty();
        assertThat(all()).hasSize(2);
    }

    /** What the experts already talked about is history; only the news goes to an expert. */
    @Test
    void observationsAlreadyDiscussedStay() {
        CharacterObservationEntity drill = only("drill");
        drill.setConsumedByConferenceId(UUID.randomUUID());
        observations.saveAndFlush(drill);

        journal.createEntry(owner, DAY, "Mégis írtam valamit.", "quickinput");
        service.generateForDay(owner, DAY);

        assertThat(recorder.calls()).hasSize(1);
        assertThat(only("drill").getId()).isEqualTo(drill.getId());
        assertThat(keys(only("pszichologus"))).containsExactly("journal-note");
    }

    @Test
    void whatHeAnsweredStays() {
        CharacterObservationEntity drill = only("drill");
        replies.replyTo(drill, "Szándékosan hagytam ki.");

        journal.createEntry(owner, DAY, "Mégis írtam valamit.", "quickinput");
        service.generateForDay(owner, DAY);

        assertThat(only("drill").getId()).isEqualTo(drill.getId());
    }

    /** His own answers and experiments are kept among the observations, and no detector stands behind them. */
    @Test
    void whatDidNotComeFromThisPassStays() {
        CharacterObservationEntity own = replies.observation(owner);
        own.setDay(DAY);
        own.setSignals(new ObservationSignalsEnvelope(
            List.of(new ObservationSignalsEnvelope.Signal("contextual-reply", "Ő mondta.", List.of("x")))));
        observations.saveAndFlush(own);

        journal.createEntry(owner, DAY, "Mégis írtam valamit.", "quickinput");
        service.generateForDay(owner, DAY);

        assertThat(observations.findById(own.getId())).isPresent();
    }

    /** A run from before this rule did not write down what it saw: it is learned first, and nothing is asked. */
    @Test
    void aRunFromBeforeLearnsWhatItSaw() {
        CharacterRunEntity old = run();
        old.setDetectorKeys(new RunDetectorKeysEnvelope(old.getDetectorKeys().keys()));
        runs.saveAndFlush(old);

        assertThat(service.generateForDay(owner, DAY)).isZero();
        assertThat(recorder.calls()).isEmpty();

        journal.createEntry(owner, DAY, "Mégis írtam valamit.", "quickinput");
        service.generateForDay(owner, DAY);
        assertThat(recorder.calls()).hasSize(2);
    }

    /** The day stays done for everybody who waits for it, and what got no answer is asked again the next night. */
    @Test
    void aFailedSecondLookIsTriedAgain() {
        journal.createEntry(owner, DAY, "Mégis írtam.", "quickinput");
        recorder.leaveUnanswered(call -> call.prompt().contains("Te vagy a Pszichológus"));
        service.generateForDay(owner, DAY);

        assertThat(run().getStatus()).isEqualTo("SUCCESS");
        assertThat(all()).extracting(CharacterObservationEntity::getExpertKey).containsExactly("drill");
        recorder.forget();

        service.generateForDay(owner, DAY);
        assertThat(recorder.calls()).as("the psychologist only").hasSize(1);
        assertThat(keys(only("pszichologus"))).containsExactly("journal-note");
    }

    /** mezo-r36n9.585: an expert that knows a signal alone scolds a day it does not know. */
    @Test
    void everyExpertKnowsTheDayBehindItsSignals() {
        journal.createEntry(owner, DAY, "Mégis írtam valamit.", "quickinput");
        water.createWaterLog(owner, DAY, 700);
        service.generateForDay(owner, DAY);

        assertThat(recorder.calls()).hasSize(2).allSatisfy(call -> {
            assertThat(call.prompt()).contains("Naplóbejegyzés; saját szavaival: „Mégis írtam valamit.”", "Víz: 0,7 l");
            assertThat(call.prompt().indexOf("A fenti kép csak háttér")).as("the signals are the task, they come last")
                .isGreaterThan(call.prompt().indexOf("Víz: 0,7 l")).isLessThan(call.prompt().indexOf("\n1. "));
        });
    }

    /** A model call takes many seconds: no connection waits for it, and a source that fails takes no answer with it. */
    @Test
    void theExpertsAreAskedOutsideTheSave() {
        journal.createEntry(owner, DAY, "Mégis írtam valamit.", "quickinput");
        service.generateForDay(owner, DAY);

        assertThat(recorder.calls()).hasSize(2).noneMatch(RecordingCompanionLlm.Call::saving);
    }

    /** The signals are the day's own; if one named the moment of asking, every night would ask again. */
    @Test
    void theSameDayGivesTheSameSignals() {
        List<DetectorSignal> first = detectors.runAll(reads.gather(owner, DAY));

        assertThat(first).isNotEmpty();
        assertThat(detectors.runAll(reads.gather(owner, DAY))).isEqualTo(first);
    }

    private CharacterObservationEntity only(String expert) {
        List<CharacterObservationEntity> rows = all().stream().filter(o -> expert.equals(o.getExpertKey())).toList();
        assertThat(rows).as(expert).hasSize(1);
        return rows.getFirst();
    }

    private List<CharacterObservationEntity> all() {
        return observations.findByCreatedByOrderByDayDescCreatedAtDesc(owner, Pageable.unpaged());
    }

    private List<String> keys(CharacterObservationEntity row) {
        return row.getSignals().signals().stream().map(ObservationSignalsEnvelope.Signal::detectorKey).toList();
    }

    private CharacterRunEntity run() {
        return runs.findByCreatedByAndKindAndDay(owner, "NIGHTLY", DAY).orElseThrow();
    }
}
