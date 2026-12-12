package io.mrkuhne.mezo.feature.atlas.twin;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasTwinNode;
import io.mrkuhne.mezo.api.dto.CompanionPreferencesRequest;
import io.mrkuhne.mezo.feature.capacity.entity.CapacityPatternEntity;
import io.mrkuhne.mezo.feature.capacity.repository.CapacityPatternRepository;
import io.mrkuhne.mezo.feature.character.entity.CharacterClaimEntity;
import io.mrkuhne.mezo.feature.character.entity.CharacterDimensionEntity;
import io.mrkuhne.mezo.feature.character.entity.ClaimConfidenceHistoryEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ClaimEvidenceEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ClaimFeedbackEnvelope;
import io.mrkuhne.mezo.feature.character.repository.CharacterClaimRepository;
import io.mrkuhne.mezo.feature.character.repository.CharacterDimensionRepository;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryItemEntity;
import io.mrkuhne.mezo.feature.companion.memory.repository.MemoryItemRepository;
import io.mrkuhne.mezo.feature.companion.repository.MemoryForgetVetoRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.companion.service.CompanionPreferencesService;
import io.mrkuhne.mezo.feature.people.entity.PersonEntity;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import io.mrkuhne.mezo.feature.people.repository.PersonFactRepository;
import io.mrkuhne.mezo.feature.people.repository.PersonRepository;
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentEntity;
import io.mrkuhne.mezo.feature.proactive.repository.ExperimentRepository;
import java.math.BigDecimal;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.MethodSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;

/** The owner's controls: each action reaches the store that owns the item, and a node advertises exactly what works. */
class AtlasTwinActionsIT extends AtlasTwinITBase {

    @Autowired private PatternRepository patternRepository;
    @Autowired private MemoryItemRepository memoryItems;
    @Autowired private PersonRepository personRepository;
    @Autowired private PersonFactRepository personFacts;
    @Autowired private ExperimentRepository experimentRepository;
    @Autowired private CharacterDimensionRepository dimensions;
    @Autowired private CharacterClaimRepository claims;
    @Autowired private CapacityPatternRepository capacityPatterns;
    @Autowired private CompanionPreferencesService preferences;
    @Autowired private MemoryForgetVetoRepository vetoes;

    enum Scenario {
        FACT_ACTIVE, FACT_MUTED, PATTERN_STATISTICAL, PATTERN_REFLECTION, PATTERN_CONFIRMED, PATTERN_REJECTED, PATTERN_TRIVIAL,
        MEMORY_ACTIVE, MEMORY_SUPPRESSED, PERSON_CANDIDATE, PERSON_ACTIVE, PERSON_FACT, PERSON_FACT_WITHDRAWN, EXPERIMENT_PROPOSED,
        EXPERIMENT_ACTIVE, CLAIM_ACTIVE, PREFERENCE_ABOUT_ME, METRIC, CAPACITY
    }

    private PersonFactEntity personFact(UUID owner, boolean active) {
        PersonEntity person = people.createPerson(owner, "Dóra");
        PersonFactEntity pf = new PersonFactEntity();
        pf.setCreatedBy(owner);
        pf.setPersonId(person.getId());
        pf.setKind(PersonFactEntity.KIND_SHARED_ACTIVITY);
        pf.setFactText("Dórával vasárnaponként futnak.");
        pf.setConfidence("high");
        pf.setSourceRefKind(PersonFactEntity.SOURCE_CHAT_TURN);
        pf.setSourceRefId(UUID.randomUUID().toString());
        pf.setActive(active);
        return personFacts.saveAndFlush(pf);
    }

    private CharacterClaimEntity claim(UUID owner) {
        CharacterDimensionEntity dimension = new CharacterDimensionEntity();
        dimension.setCreatedBy(owner);
        dimension.setKey("discipline");
        dimension.setTitle("Fegyelem");
        dimension.setKind("CORE");
        dimension.setExpertKey("drill");
        dimension = dimensions.save(dimension);
        CharacterClaimEntity claim = new CharacterClaimEntity();
        claim.setCreatedBy(owner);
        claim.setDimensionId(dimension.getId());
        claim.setText("Rendszeresen kihagyja a reggeli naplózást.");
        claim.setConfidence(new BigDecimal("0.50"));
        claim.setStatus("ACTIVE");
        claim.setProposedBy("drill");
        claim.setEvidence(new ClaimEvidenceEnvelope(List.of()));
        claim.setSensitive(false);
        claim.setUserFeedback(new ClaimFeedbackEnvelope(List.of()));
        claim.setConfidenceHistory(new ClaimConfidenceHistoryEnvelope(List.of()));
        return claims.save(claim);
    }

    private void aboutMe(String text) {
        preferences.update(ownerId(), CompanionPreferencesRequest.builder().aboutMe(text).customInstructions("")
            .useLearnedProfile(true).build());
    }

    /** Seeds one item of the scenario for the owner and returns its node id. */
    private String seed(Scenario scenario) {
        UUID owner = ownerId();
        return switch (scenario) {
            case FACT_ACTIVE -> "fact:" + fact("Hetente háromszor edzek.", "train", "manual", null).getId();
            case FACT_MUTED -> "fact:" + fact("Régi tény.", "life", "chat", "user").getId();
            case PATTERN_STATISTICAL -> "pattern:" + patterns.statistical(owner, "pair-a", "proposed").getId();
            case PATTERN_REFLECTION -> "pattern:" + patterns.reflectionNoPlan(owner, "monitoring").getId();
            case PATTERN_CONFIRMED -> "pattern:" + patterns.reflectionNoPlan(owner, "confirmed").getId();
            case PATTERN_REJECTED -> "pattern:" + patterns.statistical(owner, "pair-b", "rejected").getId();
            case PATTERN_TRIVIAL -> "pattern:" + patterns.statistical(owner, "pair-c", "trivial").getId();
            case MEMORY_ACTIVE -> "memory:" + memories.item(owner, "daily_summary", UUID.randomUUID(), "Jó nap volt.", ownerToday.today().minusDays(1)).getId();
            case MEMORY_SUPPRESSED -> {
                MemoryItemEntity item = memories.item(owner, "daily_summary", UUID.randomUUID(), "Elnyomott.", ownerToday.today().minusDays(2));
                item.setState(MemoryItemEntity.STATE_SUPPRESSED);
                yield "memory:" + memoryItems.saveAndFlush(item).getId();
            }
            case PERSON_CANDIDATE -> "person:" + people.createCandidate(owner, "Gergő", "Egy edzőtárs.").getId();
            case PERSON_ACTIVE -> "person:" + people.createPerson(owner, "Anna").getId();
            case PERSON_FACT -> "fact:" + personFact(owner, true).getId();
            case PERSON_FACT_WITHDRAWN -> "fact:" + personFact(owner, false).getId();
            case EXPERIMENT_PROPOSED -> "experiment:" + experiments.experiment(owner, "proposed", "sleep_avg", "up").getId();
            case EXPERIMENT_ACTIVE -> "experiment:" + experiments.active(owner, "sleep_avg", "up", ownerToday.today().minusDays(2), 7).getId();
            case CLAIM_ACTIVE -> "claim:" + claim(owner).getId();
            case PREFERENCE_ABOUT_ME -> {
                aboutMe("Reggel szeretek edzeni.");
                yield "preference:about_me";
            }
            case METRIC -> {
                seedSleep(owner);
                yield "metric:SLEEP_DURATION_H";
            }
            case CAPACITY -> {
                CapacityPatternEntity e = new CapacityPatternEntity();
                e.setCreatedBy(owner);
                e.setKey("late-call-sleep-loss");
                e.setEvidence(5);
                e.setConsistent(4);
                Map<String, Object> payload = new LinkedHashMap<>();
                payload.put("title", "például: késő hívás után kevesebb az alvás.");
                payload.put("body", "például: 5 napból 4.");
                payload.put("contrast", true);
                e.setPayload(payload);
                yield capacityPatterns.saveAndFlush(e) == null ? null : "capacity:" + e.getId();
            }
        };
    }

    static Stream<Arguments> everyActionOnEveryScenario() {
        return Stream.of(Scenario.values()).flatMap(s -> Stream.of(TwinAction.values()).map(a -> Arguments.of(s, a)));
    }

    @ParameterizedTest(name = "{0} {1}")
    @MethodSource("everyActionOnEveryScenario")
    void testAction_shouldSucceedExactlyWhenTheNodeAdvertisesIt(Scenario scenario, TwinAction action) {
        HttpHeaders auth = ownerAuthHeaders();
        String id = seed(scenario);
        AtlasTwinNode node = detail(auth, id).getNode();
        boolean advertised = node.getAllowedActions().contains(action.wire());
        assertThat(node.getRevocable()).isEqualTo(node.getAllowedActions().contains("delete") || node.getAllowedActions().contains("reject"));
        HttpStatus expected = advertised ? (action == TwinAction.DELETE ? HttpStatus.NO_CONTENT : HttpStatus.OK) : HttpStatus.CONFLICT;

        if (action == TwinAction.DELETE) {
            String body = exchangeForBody(HttpMethod.DELETE, path(id), null, auth, expected, String.class);
            if (!advertised) {
                assertHasRequestError(body, "ATLAS_TWIN_ACTION_UNSUPPORTED");
            }
        } else {
            Object request = action == TwinAction.CORRECT ? Map.of("text", "Javított szöveg.") : action == TwinAction.REJECT ? Map.of("reason", "nem igaz") : null;
            if (advertised) {
                AtlasTwinNode result = exchangeForBody(HttpMethod.POST, path(id) + "/" + action.wire(), request, auth, expected, AtlasTwinNode.class);
                assertThat(result.getId()).isEqualTo(id);
                assertThat(result.getProvenance()).isNotNull();
            } else {
                assertHasRequestError(exchangeForBody(HttpMethod.POST, path(id) + "/" + action.wire(), request, auth, expected, String.class),
                    "ATLAS_TWIN_ACTION_UNSUPPORTED");
            }
        }
    }

    @Test
    void testFact_shouldGoThroughTheFactServices() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID owner = ownerId();
        KnowledgeFactEntity fact = fact("Hetente háromszor edzek.", "train", "manual", null);
        String id = "fact:" + fact.getId();

        post(auth, id, "confirm", null, HttpStatus.OK);
        KnowledgeFactEntity confirmed = factRepository.findById(fact.getId()).orElseThrow();
        assertThat(confirmed.getReinforcementCount()).isEqualTo(3);
        assertThat(confirmed.getOwnerConfirmedAt()).isNotNull();

        AtlasTwinNode corrected = post(auth, id, "correct", Map.of("text", "Hetente négyszer edzek."), HttpStatus.OK);
        assertThat(corrected.getLabel()).isEqualTo("Hetente négyszer edzek.");
        assertThat(factRepository.findById(fact.getId()).orElseThrow().getFactText()).isEqualTo("Hetente négyszer edzek.");

        AtlasTwinNode rejected = post(auth, id, "reject", Map.of("reason", "már nem igaz"), HttpStatus.OK);
        assertThat(rejected.getCategory()).isEqualTo("retired");
        assertThat(rejected.getRetiredReason()).isEqualTo("user");
        assertThat(rejected.getAllowedActions()).containsExactlyInAnyOrder("confirm", "delete");
        KnowledgeFactEntity muted = factRepository.findById(fact.getId()).orElseThrow();
        assertThat(muted.isIncludeInPrompt()).isFalse();
        assertThat(muted.getMutedReason()).isEqualTo("user");

        AtlasTwinNode revived = post(auth, id, "confirm", null, HttpStatus.OK);
        assertThat(revived.getCategory()).isNotEqualTo("retired");
        assertThat(factRepository.findById(fact.getId()).orElseThrow().isIncludeInPrompt()).isTrue();

        exchangeForBody(HttpMethod.DELETE, path(id), null, auth, HttpStatus.NO_CONTENT, String.class);
        assertThat(factRepository.findByIdAndCreatedByAndDeletedFalse(fact.getId(), owner)).isEmpty();
        assertThat(vetoes.findAll()).isNotEmpty(); // the forget service vetoed the text so it is not learned again
    }

    @Test
    void testFact_shouldRejectABadCorrection_with400() {
        HttpHeaders auth = ownerAuthHeaders();
        String id = "fact:" + fact("Hetente háromszor edzek.", "train", "manual", null).getId();

        post(auth, id, "correct", Map.of("text", ""), HttpStatus.BAD_REQUEST);
        post(auth, id, "correct", Map.of("text", "x".repeat(501)), HttpStatus.BAD_REQUEST);
        post(auth, id, "correct", Map.of(), HttpStatus.BAD_REQUEST);
        post(auth, id, "reject", Map.of("reason", "y".repeat(301)), HttpStatus.BAD_REQUEST);
        assertThat(factRepository.findById(UUID.fromString(id.substring(5))).orElseThrow().getFactText()).isEqualTo("Hetente háromszor edzek.");
    }

    @Test
    void testPattern_shouldDecideAndForgetThroughThePatternServices() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID owner = ownerId();
        PatternEntity row = patterns.reflectionNoPlan(owner, "monitoring");
        String id = "pattern:" + row.getId();

        AtlasTwinNode confirmed = post(auth, id, "confirm", null, HttpStatus.OK);
        assertThat(confirmed.getCategory()).isEqualTo("confirmed_insight");
        assertThat(patternRepository.findById(row.getId()).orElseThrow().getStatus()).isEqualTo("confirmed");

        AtlasTwinNode rejected = post(auth, id, "reject", null, HttpStatus.OK);
        assertThat(rejected.getCategory()).isEqualTo("retired");
        assertThat(rejected.getRetiredReason()).isEqualTo("rejected");
        assertThat(patternRepository.findById(row.getId()).orElseThrow().getStatus()).isEqualTo("rejected");

        exchangeForBody(HttpMethod.DELETE, path(id), null, auth, HttpStatus.NO_CONTENT, String.class);
        assertThat(patternRepository.findById(row.getId()).orElseThrow().getStatus()).isEqualTo("forgotten");
        getForBody(path(id), auth, HttpStatus.NOT_FOUND, String.class);
    }

    @Test
    void testPattern_shouldNotLetTheOwnerForgetAStatisticalRow_orCorrectAny() {
        HttpHeaders auth = ownerAuthHeaders();
        String id = "pattern:" + patterns.statistical(ownerId(), "pair-stat", "proposed").getId();

        assertThat(detail(auth, id).getNode().getAllowedActions()).containsExactlyInAnyOrder("confirm", "reject");
        String body = exchangeForBody(HttpMethod.DELETE, path(id), null, auth, HttpStatus.CONFLICT, String.class);
        assertHasRequestError(body, "ATLAS_TWIN_ACTION_UNSUPPORTED");
        post(auth, id, "correct", Map.of("text", "Másképp."), HttpStatus.CONFLICT);
    }

    @Test
    void testMemory_shouldLeaveRetrievalThroughTheStoresOwnSuppression() {
        HttpHeaders auth = ownerAuthHeaders();
        MemoryItemEntity item = memories.item(ownerId(), "daily_summary", UUID.randomUUID(), "Jó nap volt.", ownerToday.today().minusDays(1));
        String id = "memory:" + item.getId();

        exchangeForBody(HttpMethod.DELETE, path(id), null, auth, HttpStatus.NO_CONTENT, String.class);

        MemoryItemEntity after = memoryItems.findById(item.getId()).orElseThrow();
        assertThat(after.getState()).isEqualTo("suppressed");
        assertThat(after.getProvenance().userSuppressed()).isTrue();
        AtlasTwinNode retired = detail(auth, id).getNode();
        assertThat(retired.getCategory()).isEqualTo("retired");
        assertThat(retired.getRetiredReason()).isEqualTo("user");
        assertThat(retired.getAllowedActions()).isEmpty();
    }

    @Test
    void testPerson_shouldAcceptRejectAndDeleteThroughThePeopleService() {
        HttpHeaders auth = ownerAuthHeaders();
        UUID owner = ownerId();
        PersonEntity accepted = people.createCandidate(owner, "Gergő", "Egy edzőtárs.");
        PersonEntity declined = people.createCandidate(owner, "Pál", "Egy kolléga.");
        PersonEntity active = people.createPerson(owner, "Anna");

        assertThat(detail(auth, "person:" + accepted.getId()).getNode().getCategory()).isEqualTo("hypothesis");
        AtlasTwinNode now = post(auth, "person:" + accepted.getId(), "confirm", null, HttpStatus.OK);
        assertThat(now.getCategory()).isEqualTo("stated_fact");
        assertThat(personRepository.findById(accepted.getId()).orElseThrow().getStatus()).isEqualTo("active");

        AtlasTwinNode gone = post(auth, "person:" + declined.getId(), "reject", null, HttpStatus.OK);
        assertThat(gone.getCategory()).isEqualTo("retired");
        assertThat(personRepository.findByIdAndCreatedByAndDeletedFalse(declined.getId(), owner)).isEmpty();
        getForBody(path("person:" + declined.getId()), auth, HttpStatus.NOT_FOUND, String.class);

        exchangeForBody(HttpMethod.DELETE, path("person:" + active.getId()), null, auth, HttpStatus.NO_CONTENT, String.class);
        assertThat(personRepository.findByIdAndCreatedByAndDeletedFalse(active.getId(), owner)).isEmpty();
    }

    @Test
    void testPersonFact_shouldBeWithdrawnOrCorrectedThroughThePersonFactService() {
        HttpHeaders auth = ownerAuthHeaders();
        PersonFactEntity pf = personFact(ownerId(), true);
        String id = "fact:" + pf.getId();

        AtlasTwinNode corrected = post(auth, id, "correct", Map.of("text", "Dórával szombatonként futnak."), HttpStatus.OK);
        assertThat(corrected.getLabel()).isEqualTo("Dórával szombatonként futnak.");
        assertThat(personFacts.findById(pf.getId()).orElseThrow().getFactText()).isEqualTo("Dórával szombatonként futnak.");

        AtlasTwinNode withdrawn = post(auth, id, "reject", null, HttpStatus.OK);
        assertThat(withdrawn.getCategory()).isEqualTo("retired");
        assertThat(withdrawn.getRetiredReason()).isEqualTo("withdrawn");
        assertThat(personFacts.findById(pf.getId()).orElseThrow().isActive()).isFalse();
    }

    @Test
    void testExperiment_shouldBeDecidedOnlyWhileProposed() {
        HttpHeaders auth = ownerAuthHeaders();
        ExperimentEntity first = experiments.experiment(ownerId(), "proposed", "sleep_avg", "up");
        ExperimentEntity second = experiments.experiment(ownerId(), "proposed", "sleep_avg", "up");

        AtlasTwinNode accepted = post(auth, "experiment:" + first.getId(), "confirm", null, HttpStatus.OK);
        assertThat(accepted.getProvenance().getConfirmation()).isEqualTo("confirmed");
        assertThat(experimentRepository.findById(first.getId()).orElseThrow().getStatus()).isEqualTo("active");
        assertThat(accepted.getAllowedActions()).isEmpty();

        AtlasTwinNode dismissed = post(auth, "experiment:" + second.getId(), "reject", null, HttpStatus.OK);
        assertThat(dismissed.getCategory()).isEqualTo("retired");
        assertThat(dismissed.getRetiredReason()).isEqualTo("dismissed");
        assertThat(experimentRepository.findById(second.getId()).orElseThrow().getStatus()).isEqualTo("dismissed");
        post(auth, "experiment:" + second.getId(), "confirm", null, HttpStatus.CONFLICT);
    }

    @Test
    void testClaim_shouldRecordTheOwnersAnswerThroughTheFeedbackService() {
        HttpHeaders auth = ownerAuthHeaders();
        CharacterClaimEntity claim = claim(ownerId());
        String id = "claim:" + claim.getId();

        AtlasTwinNode confirmed = post(auth, id, "confirm", null, HttpStatus.OK);
        assertThat(confirmed.getProvenance().getConfirmation()).isEqualTo("confirmed");
        assertThat(confirmed.getProvenance().getConfidence()).isGreaterThan(new BigDecimal("0.50"));
        assertThat(claims.findById(claim.getId()).orElseThrow().getUserFeedback().events()).extracting(ClaimFeedbackEnvelope.Event::kind).containsExactly("TALAL");

        post(auth, id, "correct", Map.of("text", "Inkább hetente kétszer."), HttpStatus.OK);
        AtlasTwinNode rejected = post(auth, id, "reject", null, HttpStatus.OK);
        assertThat(rejected.getCategory()).isEqualTo("retired");
        assertThat(claims.findById(claim.getId()).orElseThrow().getStatus()).isEqualTo("RETIRED");
        post(auth, id, "confirm", null, HttpStatus.CONFLICT);
    }

    @Test
    void testPreference_shouldEditAndClearTheOwnersSettingsText() {
        HttpHeaders auth = ownerAuthHeaders();
        aboutMe("Reggel szeretek edzeni.");

        post(auth, "preference:about_me", "correct", Map.of("text", "Este szeretek edzeni."), HttpStatus.OK);
        assertThat(preferences.get(ownerId()).getAboutMe()).isEqualTo("Este szeretek edzeni.");
        assertThat(preferences.get(ownerId()).getUseLearnedProfile()).isTrue();

        exchangeForBody(HttpMethod.DELETE, path("preference:about_me"), null, auth, HttpStatus.NO_CONTENT, String.class);
        assertThat(preferences.get(ownerId()).getAboutMe()).isEmpty();
        getForBody(path("preference:about_me"), auth, HttpStatus.NOT_FOUND, String.class);
    }

    @Test
    void testActions_shouldBeRefusedForAnotherUsersNode() {
        UUID owner = ownerId();
        RegisteredUser other = registerUser("Atlas Twin Actions B");
        String factId = "fact:" + fact("Hetente háromszor edzek.", "train", "manual", null).getId();
        String patternId = "pattern:" + patterns.reflectionNoPlan(owner, "monitoring").getId();

        for (String id : List.of(factId, patternId)) {
            post(other.headers(), id, "confirm", null, HttpStatus.NOT_FOUND);
            post(other.headers(), id, "reject", null, HttpStatus.NOT_FOUND);
            post(other.headers(), id, "correct", Map.of("text", "Átírom."), HttpStatus.NOT_FOUND);
            exchangeForBody(HttpMethod.DELETE, path(id), null, other.headers(), HttpStatus.NOT_FOUND, String.class);
            getForBody(path(id), other.headers(), HttpStatus.NOT_FOUND, String.class);
        }
        assertThat(patternRepository.findById(UUID.fromString(patternId.substring(8))).orElseThrow().getStatus()).isEqualTo("monitoring");
        assertThat(factRepository.findById(UUID.fromString(factId.substring(5))).orElseThrow().getFactText()).isEqualTo("Hetente háromszor edzek.");
    }
}
