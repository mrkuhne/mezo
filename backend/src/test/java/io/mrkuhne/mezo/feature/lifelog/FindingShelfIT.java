package io.mrkuhne.mezo.feature.lifelog;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.SoftAssertions.assertSoftly;

import io.mrkuhne.mezo.feature.character.detector.CharacterDetector;
import io.mrkuhne.mezo.feature.character.entity.ObservationSignalsEnvelope;
import io.mrkuhne.mezo.feature.character.repository.CharacterClaimRepository;
import io.mrkuhne.mezo.feature.character.repository.CharacterObservationRepository;
import io.mrkuhne.mezo.feature.character.service.CharacterFeedbackService;
import io.mrkuhne.mezo.feature.character.service.ObservationFindingReader;
import io.mrkuhne.mezo.feature.companion.reflection.entity.EffectLinkEntity;
import io.mrkuhne.mezo.feature.companion.reflection.entity.EffectMuteEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.TestPlanEnvelope;
import io.mrkuhne.mezo.feature.companion.flags.service.FlagKey;
import io.mrkuhne.mezo.feature.companion.reflection.repository.EffectMuteRepository;
import io.mrkuhne.mezo.feature.lifelog.context.ContextProfile;
import io.mrkuhne.mezo.feature.lifelog.context.Detail;
import io.mrkuhne.mezo.feature.lifelog.context.Window;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.lifelog.port.FindingReader;
import io.mrkuhne.mezo.feature.lifelog.service.FindingShelf;
import io.mrkuhne.mezo.feature.lifelog.service.LifeContext;
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentEntity;
import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.CharacterReplyPopulator;
import io.mrkuhne.mezo.support.populator.ExperimentPopulator;
import io.mrkuhne.mezo.support.populator.FlagLogPopulator;
import io.mrkuhne.mezo.support.populator.PatternPopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import io.mrkuhne.mezo.support.populator.PredictionPopulator;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

/** What the readers put on the shelf of findings, and what they never do (mezo-r36n9.585, spec §5.3). */
@Transactional
@ActiveProfiles("companion-fake")
@Import({FactSamples.class, FindingSamples.class})
class FindingShelfIT extends AbstractIntegrationTest {

    private static final ContextProfile EVERYTHING = ContextProfile.of("test").window(Window.TODAY, Detail.FULL);

    @Autowired private FindingShelf shelf;
    @Autowired private List<FindingReader> readers;
    @Autowired private LifeContext context;
    @Autowired private FactSamples facts;
    @Autowired private FindingSamples samples;
    @Autowired private PatternPopulator patterns;
    @Autowired private EffectMuteRepository mutes;
    @Autowired private PersonPopulator persons;
    @Autowired private CharacterReplyPopulator character;
    @Autowired private CharacterClaimRepository claims;
    @Autowired private CharacterObservationRepository observations;
    @Autowired private List<CharacterDetector> detectors;
    @Autowired private FlagLogPopulator flags;
    @Autowired private ExperimentPopulator experiments;
    @Autowired private PredictionPopulator predictions;

    private final LocalDate today = LocalDate.now(FactSamples.ZONE);

    /** The "ski test" of what Atlas concluded: a new kind has to have a reader and an example. */
    @Test
    void everyKindIsReadFromItsOwnRows() {
        var examples = samples.findings(today);
        assertThat(examples.keySet()).as("a kind without an example").containsExactlyInAnyOrder(FindingType.values());
        assertThat(readers.stream().map(FindingReader::type)).containsExactlyInAnyOrder(FindingType.values());
        UUID owner = facts.owner();
        assertThat(render(owner)).isEmpty();

        examples.values().forEach(example -> example.accept(owner));
        String text = render(owner);

        assertSoftly(soft -> FindingSamples.words().forEach((type, words) -> soft.assertThat(text.lines())
            .as(type.name()).anySatisfy(line -> assertThat(line).startsWith("- " + type.label()).contains(words))));
        assertThat(render(facts.owner())).as("somebody else's").isEmpty();
    }

    @Test
    void theBriefIsReadWithItsTipsAndTheWholeBlockFollowsItsHeader() {
        UUID owner = facts.owner();
        samples.findings(today).get(FindingType.DAY_BRIEF).accept(owner);

        assertThat(render(owner)).contains(FindingShelf.SAID_HEADER,
            "- eligazítás (mai lap · ma): Ma könnyebb nap jön.",
            "- eligazítás (tipp ma estére · ma): Tedd le a telefont tízkor.",
            "- eligazítás (tipp a következő étkezéshez · ma): Kerüljön mellé zöldség.");
    }

    @Test
    void mutedForgottenRejectedAndDormantNeverAppear() {
        UUID owner = facts.owner();
        List.of(PatternEntity.STATUS_REJECTED, PatternEntity.STATUS_FORGOTTEN, PatternEntity.STATUS_DORMANT,
            PatternEntity.STATUS_REFUTED, PatternEntity.STATUS_TRIVIAL).forEach(status -> samples.pattern(owner, status));
        var gone = samples.pattern(owner, PatternEntity.STATUS_CONFIRMED);
        gone.setDeleted(true);
        patterns.save(gone);
        mute(samples.effect(owner, EffectLinkEntity.SUBJECT_EVENT, "edzes"), EffectMuteEntity.MODE_MUTED);
        mute(samples.effect(owner, EffectLinkEntity.SUBJECT_EVENT, "munka"), EffectMuteEntity.MODE_FORGOTTEN);
        var retired = character.claim(owner);
        retired.setStatus("RETIRED");
        claims.saveAndFlush(retired);
        experiments.experiment(owner, ExperimentEntity.STATUS_DISMISSED, "sleep_avg", PredictionEntity.DIRECTION_UP);
        predictions.prediction(owner, today.minusDays(2), "sleep_avg", PredictionEntity.DIRECTION_UP,
            PredictionEntity.STATUS_EXPIRED);

        assertThat(render(owner)).isEmpty();
    }

    /** An offer he has not answered is not something found; neither is what he wrote to the experts himself. */
    @Test
    void whatIsNotAConclusionStaysOff() {
        UUID owner = facts.owner();
        experiments.experiment(owner, ExperimentEntity.STATUS_PROPOSED, "sleep_avg", PredictionEntity.DIRECTION_UP);
        var his = character.observation(owner);
        his.setExpertKey(CharacterFeedbackService.USER_EXPERT_KEY);
        observations.saveAndFlush(his);
        var sensitive = character.claim(owner);
        sensitive.setSensitive(true);
        claims.saveAndFlush(sensitive);
        // what he did not log, and what he did not react to, is not held against him
        flags.raise(owner, FlagKey.LOGGING_GAP, FlagKey.SOURCE_SWEEP, null);
        flags.raise(owner, FlagKey.IGNORED_NUDGE, FlagKey.SOURCE_SWEEP, null);

        assertThat(render(owner)).isEmpty();
    }

    @Test
    void whatMayNameSomebodyIsOnlyForThosePlacesWherePeopleComeUp() {
        UUID owner = facts.owner();
        var anna = persons.createPerson(owner, "Anna");
        samples.effect(owner, EffectLinkEntity.SUBJECT_PERSON, anna.getId().toString());
        var pattern = patterns.reflection(owner, new TestPlanEnvelope("people:Anna", "sleep-duration-h", 0,
            TestPlanEnvelope.DIRECTION_POSITIVE, 8, 3, 30), PatternEntity.STATUS_CONFIRMED);
        pattern.setTitle("Anna után jobban alszol");
        patterns.save(pattern);

        assertThat(render(owner)).contains("Anna napjai: magasabb energiaszint (8 nap)", "Anna után jobban alszol");
        assertThat(shelf.render(owner, EVERYTHING.withoutIntimate("a plan"), today)).isEmpty();
    }

    /** Never held against him (mezo-r36n9.574): not by a flag, and not by an expert who noticed it either. */
    @ParameterizedTest
    @ValueSource(strings = {"journal-silence", "logging-gap", "under-logging", "retro-logging-ratio", "checkin-gap",
        "checkin-latency", "checkin-slot-drift"})
    void whatAnExpertSaysAboutMissingEntriesStaysOff(String detector) {
        UUID owner = facts.owner();
        noticed(owner, detector);

        assertThat(render(owner)).isEmpty();
    }

    /** An expert read it in his own words, so it may name somebody, like a pattern of his topics. */
    @ParameterizedTest
    @ValueSource(strings = {"journal-note", "gratitude-focus", "mention-context-shift", "people-mood-link"})
    void whatAnExpertReadInHisWordsIsOnlyForThosePlacesWherePeopleComeUp(String detector) {
        UUID owner = facts.owner();
        noticed(owner, detector);

        assertThat(render(owner)).contains("A reggeli edzés gyakori.");
        assertThat(shelf.render(owner, EVERYTHING.exclude(FactType.MENTION, "a message"), today)).isEmpty();
    }

    /** A renamed detector must not slip past the two lists. */
    @Test
    void theDetectorsNamedOnTheShelfExist() {
        assertThat(detectors.stream().map(CharacterDetector::key)).containsAll(ObservationFindingReader.named());
        assertThat(ObservationFindingReader.named()).isNotEmpty();
    }

    /** A rewritten text of a past day must not read what was found out later. */
    @Test
    void aPastDayDoesNotKnowWhatCameAfterIt() {
        UUID owner = facts.owner();
        samples.findings(today).values().forEach(example -> example.accept(owner));

        assertThat(shelf.render(owner, EVERYTHING, today.minusDays(30))).isEmpty();
    }

    /** Only facts make a text old: otherwise one conclusion would have another rewritten, and that one the next. */
    @Test
    void findingsAreNotInTheFingerprint() {
        UUID owner = facts.owner();
        facts.facts(today).values().forEach(sample -> sample.accept(owner));
        var before = context.assemble(owner, EVERYTHING, today);

        samples.findings(today).values().forEach(example -> example.accept(owner));

        assertThat(before.fingerprint()).isNotNull();
        assertThat(context.assemble(owner, EVERYTHING, today).fingerprint()).isEqualTo(before.fingerprint());
        assertThat(render(owner)).isNotEmpty();
    }

    private String render(UUID owner) {
        return shelf.render(owner, EVERYTHING, today);
    }

    private void noticed(UUID owner, String detector) {
        var observation = character.observation(owner);
        observation.setDay(today);
        observation.setSignals(new ObservationSignalsEnvelope(
            List.of(new ObservationSignalsEnvelope.Signal(detector, "amit látott", List.of()))));
        observations.saveAndFlush(observation);
    }

    private void mute(EffectLinkEntity effect, String mode) {
        var mute = new EffectMuteEntity();
        mute.setCreatedBy(effect.getCreatedBy());
        mute.setSubjectKind(effect.getSubjectKind());
        mute.setSubjectKey(effect.getSubjectKey());
        mute.setMode(mode);
        mutes.saveAndFlush(mute);
    }
}
