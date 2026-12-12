package io.mrkuhne.mezo.feature.atlas.twin;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasTwin;
import io.mrkuhne.mezo.api.dto.AtlasTwinCategorySummary;
import io.mrkuhne.mezo.api.dto.AtlasTwinEdge;
import io.mrkuhne.mezo.api.dto.AtlasTwinNode;
import io.mrkuhne.mezo.feature.capacity.entity.CapacityPatternEntity;
import io.mrkuhne.mezo.feature.capacity.repository.CapacityPatternRepository;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphEdgeEvidence;
import io.mrkuhne.mezo.feature.companion.graph.entity.GraphNodeEntity;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.people.entity.PersonEntity;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import io.mrkuhne.mezo.feature.people.repository.PersonFactRepository;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;

/** GET /api/atlas/twin — the assembler over the existing stores. */
class AtlasTwinOverviewIT extends AtlasTwinITBase {

    @Autowired private PatternRepository patternRepository;
    @Autowired private CapacityPatternRepository capacityPatterns;
    @Autowired private PersonFactRepository personFacts;

    private void seedCapacityPattern(UUID owner) {
        CapacityPatternEntity e = new CapacityPatternEntity();
        e.setCreatedBy(owner);
        e.setKey("weekday-overload:THURSDAY");
        e.setEvidence(5);
        e.setConsistent(4);
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("title", "például: a csütörtök a gyenge pontod.");
        payload.put("body", "például: 5 napból 4.");
        payload.put("contrast", true);
        e.setPayload(payload);
        capacityPatterns.saveAndFlush(e);
    }

    /** One item for each of the eight categories; returns the ids by role. */
    private Map<String, String> seedEverything(UUID owner) {
        Map<String, String> ids = new LinkedHashMap<>();
        ids.put("stated", "fact:" + fact("Hetente háromszor edzek.", "train", "manual", null).getId());
        ids.put("preference", "fact:" + fact("Szereti a zabkását reggelire.", "fuel", "chat", null).getId());
        ids.put("mutedFact", "fact:" + fact("Régi, elhallgattatott tény.", "life", "chat", "user").getId());
        seedSleep(owner);
        ids.put("measured", "metric:SLEEP_DURATION_H");
        seedCapacityPattern(owner);
        ids.put("statistical", "pattern:" + patterns.statistical(owner, "sleep-quality~next-day-training-rpe", "proposed").getId());
        PatternEntity hypothesis = patterns.reflectionNoPlan(owner, "monitoring");
        hypothesis.setConfidence(new BigDecimal("0.700"));
        patternRepository.saveAndFlush(hypothesis);
        ids.put("hypothesis", "pattern:" + hypothesis.getId());
        ids.put("confirmed", "pattern:" + patterns.statistical(owner, "pair-confirmed", "confirmed").getId());
        ids.put("rejected", "pattern:" + patterns.statistical(owner, "pair-rejected", "rejected").getId());
        return ids;
    }

    @Test
    void testTwin_shouldShowEveryCategory_withTheRightProvenance() {
        UUID owner = ownerId();
        Map<String, String> ids = seedEverything(owner);
        HttpHeaders auth = ownerAuthHeaders();

        AtlasTwin twin = twin(auth, "limit=200");

        assertThat(twin.getSchemaVersion()).isEqualTo(1);
        assertThat(twin.getDisclaimer()).isNotBlank();
        assertThat(twin.getSummary()).extracting(AtlasTwinCategorySummary::getCategory).containsExactly(
            "stated_fact", "measured", "preference", "computed", "hypothesis", "statistical_observation", "confirmed_insight", "retired");
        assertThat(twin.getSummary()).allSatisfy(s -> {
            assertThat(s.getCount()).as(s.getCategory()).isPositive();
            assertThat(s.getWithheld()).isFalse();
        });
        assertThat(node(twin, ids.get("stated")).getCategory()).isEqualTo("stated_fact");
        assertThat(node(twin, ids.get("stated")).getProvenance().getSource()).isEqualTo("user_stated");
        assertThat(node(twin, ids.get("preference")).getCategory()).isEqualTo("preference");
        assertThat(node(twin, ids.get("preference")).getProvenance().getSource()).isEqualTo("preference");
        AtlasTwinNode measured = node(twin, ids.get("measured"));
        assertThat(measured.getCategory()).isEqualTo("measured");
        assertThat(measured.getProvenance().getSource()).isEqualTo("measured");
        assertThat(measured.getUncertainty().getSampleSize()).isEqualTo(12);
        assertThat(measured.getEvidenceRefs()).singleElement().satisfies(r -> assertThat(r.getId()).startsWith("metric:SLEEP_DURATION_H:"));
        assertThat(twin.getNodes()).filteredOn(n -> "capacity".equals(n.getKind())).singleElement().satisfies(n -> {
            assertThat(n.getCategory()).isEqualTo("computed");
            assertThat(n.getProvenance().getSource()).isEqualTo("computed");
            assertThat(n.getAllowedActions()).isEmpty();
        });
        AtlasTwinNode statistical = node(twin, ids.get("statistical"));
        assertThat(statistical.getCategory()).isEqualTo("statistical_observation");
        assertThat(statistical.getProvenance().getSource()).isEqualTo("statistical");
        assertThat(statistical.getDetail()).contains("r = -0.55").contains("n = 12");
        assertThat(node(twin, ids.get("hypothesis")).getCategory()).isEqualTo("hypothesis");
        assertThat(node(twin, ids.get("confirmed")).getCategory()).isEqualTo("confirmed_insight");
        assertThat(node(twin, ids.get("confirmed")).getProvenance().getConfirmation()).isEqualTo("confirmed");
        assertThat(node(twin, ids.get("rejected")).getCategory()).isEqualTo("retired");
    }

    @Test
    void testTwin_shouldKeepAbsentFieldsAbsent_andNeverInventAConfidence() {
        UUID owner = ownerId();
        Map<String, String> ids = seedEverything(owner);

        AtlasTwin twin = twin(ownerAuthHeaders(), "limit=200");

        AtlasTwinNode fact = node(twin, ids.get("stated"));
        assertThat(fact.getProvenance().getConfidence()).isNull();
        assertThat(fact.getProvenance().getValidUntil()).isNull();
        assertThat(fact.getUpdatedAt()).isNull();
        assertThat(fact.getUncertainty()).isNull();
        AtlasTwinNode statistical = node(twin, ids.get("statistical"));
        assertThat(statistical.getProvenance().getConfidence()).isNull();
        assertThat(statistical.getUncertainty().getCoverage()).isNull();
        assertThat(node(twin, ids.get("hypothesis")).getProvenance().getConfidence()).isEqualByComparingTo("0.70");
        assertThat(node(twin, ids.get("measured")).getProvenance().getConfidence()).isNull();
    }

    @Test
    void testTwin_shouldCarryTheStoredReason_onRetiredItems() {
        UUID owner = ownerId();
        Map<String, String> ids = seedEverything(owner);
        KnowledgeFactEntity superseded = fact("Egy felülírt tény.", "life", "chat", "superseded");

        AtlasTwin twin = twin(ownerAuthHeaders(), "category=retired&limit=200");

        assertThat(node(twin, ids.get("mutedFact")).getRetiredReason()).isEqualTo("user");
        assertThat(node(twin, ids.get("mutedFact")).getProvenance().getSource()).isEqualTo("retired");
        assertThat(node(twin, "fact:" + superseded.getId()).getRetiredReason()).isEqualTo("superseded");
        assertThat(node(twin, ids.get("rejected")).getRetiredReason()).isEqualTo("rejected");
        assertThat(twin.getNodes()).allSatisfy(n -> assertThat(n.getCategory()).isEqualTo("retired"));
    }

    @Test
    void testTwin_shouldNotListAnItemTheOwnerDeletedOrForgot() {
        UUID owner = ownerId();
        HttpHeaders auth = ownerAuthHeaders();
        KnowledgeFactEntity gone = fact("Ezt törlöm.", "life", "manual", null);
        PatternEntity forgotten = patterns.reflectionNoPlan(owner, "proposed");
        PatternEntity kept = patterns.reflectionNoPlan(owner, "proposed");

        exchangeForBody(HttpMethod.DELETE, "/api/atlas/twin/nodes/fact/" + gone.getId(), null, auth, HttpStatus.NO_CONTENT, String.class);
        exchangeForBody(HttpMethod.DELETE, "/api/atlas/twin/nodes/pattern/" + forgotten.getId(), null, auth, HttpStatus.NO_CONTENT, String.class);

        AtlasTwin twin = twin(auth, "limit=200");
        assertThat(node(twin, "fact:" + gone.getId())).isNull();
        assertThat(node(twin, "pattern:" + forgotten.getId())).isNull();
        assertThat(node(twin, "pattern:" + kept.getId())).isNotNull();
        getForBody("/api/atlas/twin/nodes/fact/" + gone.getId(), auth, HttpStatus.NOT_FOUND, String.class);
    }

    @Test
    void testTwin_shouldLinkOnlyListedNodes_withDerivedAndGraphEdges() {
        UUID owner = ownerId();
        HttpHeaders auth = ownerAuthHeaders();
        KnowledgeFactEntity promoted = fact("Alvás és edzés összefügg.", "health", "pattern", null);
        PatternEntity pattern = patterns.statistical(owner, "pair-promoted", "confirmed");
        pattern.setPromotedFactId(promoted.getId());
        patternRepository.saveAndFlush(pattern);
        PersonEntity person = people.createPerson(owner, "Anna");
        KnowledgeFactEntity about = fact("Anna szeret futni.", "life", "chat", null);
        GraphNodeEntity fromNode = graph.createSourcedNode(owner, "PATTERN", "Alvás", "s", "pattern", pattern.getId());
        GraphNodeEntity toNode = graph.createSourcedNode(owner, "PERSON", "Anna", "s", "person", person.getId());
        graph.createEdgeWithEvidence(owner, fromNode.getId(), toNode.getId(), "SUPPORTS", "0.600",
            List.of(new GraphEdgeEvidence("pattern", pattern.getId(), "példa", Instant.now())));
        GraphNodeEntity orphan = graph.createSourcedNode(owner, "PATTERN", "Árva", "s", "pattern", UUID.randomUUID());
        graph.createEdge(owner, fromNode.getId(), orphan.getId(), "RELATES_TO");

        AtlasTwin twin = twin(auth, "limit=200");

        Set<String> listed = new HashSet<>();
        twin.getNodes().forEach(n -> listed.add(n.getId()));
        assertThat(twin.getEdges()).isNotEmpty().allSatisfy(e -> {
            assertThat(listed).contains(e.getFromId(), e.getToId());
        });
        assertThat(twin.getEdges()).anySatisfy(e -> {
            assertThat(e.getKind()).isEqualTo("promoted_to");
            assertThat(e.getOrigin()).isEqualTo("derived");
            assertThat(e.getFromId()).isEqualTo("pattern:" + pattern.getId());
            assertThat(e.getToId()).isEqualTo("fact:" + promoted.getId());
        });
        AtlasTwinEdge stored = twin.getEdges().stream().filter(e -> "graph".equals(e.getOrigin())).findFirst().orElseThrow();
        assertThat(stored.getKind()).isEqualTo("SUPPORTS");
        assertThat(stored.getWeight()).isEqualByComparingTo("0.600");
        assertThat(stored.getNote()).isEqualTo("példa");
        assertThat(twin.getEdges()).noneMatch(e -> e.getToId().equals("pattern:" + orphan.getSourceId()));

        // a page of one node cannot carry an edge to a node that is not on it
        AtlasTwin small = twin(auth, "limit=1");
        assertThat(small.getNodes()).hasSize(1);
        assertThat(small.getEdges()).isEmpty();
        assertThat(about.getId()).isNotNull();
    }

    @Test
    void testTwin_shouldLinkAFactToItsPerson() {
        UUID owner = ownerId();
        PersonEntity person = people.createPerson(owner, "Béla");
        PersonFactEntity pf = new PersonFactEntity();
        pf.setCreatedBy(owner);
        pf.setPersonId(person.getId());
        pf.setKind(PersonFactEntity.KIND_PREFERENCE);
        pf.setFactText("Béla szereti a hegyi túrát.");
        pf.setConfidence("medium");
        pf.setSourceRefKind(PersonFactEntity.SOURCE_CHAT_TURN);
        pf.setSourceRefId(UUID.randomUUID().toString());
        PersonFactEntity saved = personFacts.saveAndFlush(pf);

        AtlasTwin twin = twin(ownerAuthHeaders(), "limit=200");

        AtlasTwinNode node = node(twin, "fact:" + saved.getId());
        assertThat(node.getCategory()).isEqualTo("preference");
        assertThat(node.getConfidenceLevel()).isEqualTo("medium");
        assertThat(node.getProvenance().getConfidence()).isNull();
        assertThat(twin.getEdges()).anySatisfy(e -> {
            assertThat(e.getKind()).isEqualTo("about_person");
            assertThat(e.getFromId()).isEqualTo("fact:" + saved.getId());
            assertThat(e.getToId()).isEqualTo("person:" + person.getId());
        });
    }

    @Test
    void testTwin_shouldFilterByCategoryAndText_andPage() {
        UUID owner = ownerId();
        seedEverything(owner);
        HttpHeaders auth = ownerAuthHeaders();

        AtlasTwin onlyFacts = twin(auth, "category=stated_fact&limit=200");
        assertThat(onlyFacts.getNodes()).isNotEmpty().allSatisfy(n -> assertThat(n.getCategory()).isEqualTo("stated_fact"));
        assertThat(onlyFacts.getSummary()).hasSize(8);
        assertThat(onlyFacts.getSummary().stream().mapToInt(AtlasTwinCategorySummary::getCount).sum()).isGreaterThan(onlyFacts.getTotal());

        AtlasTwin found = twin(auth, "q=zabkása");
        assertThat(found.getNodes()).singleElement().satisfies(n -> assertThat(n.getLabel()).contains("zabkását"));

        AtlasTwin all = twin(auth, "limit=200");
        AtlasTwin first = twin(auth, "limit=3");
        AtlasTwin second = twin(auth, "limit=3&offset=3");
        assertThat(first.getTotal()).isEqualTo(all.getTotal());
        assertThat(first.getNodes()).hasSize(3);
        assertThat(second.getNodes()).extracting(AtlasTwinNode::getId)
            .containsExactlyElementsOf(all.getNodes().subList(3, 6).stream().map(AtlasTwinNode::getId).toList());
    }

    @Test
    void testTwin_shouldReturn400_onAnUnknownCategoryOrBadPaging() {
        HttpHeaders auth = ownerAuthHeaders();

        getForBody("/api/atlas/twin?category=nonsense", auth, HttpStatus.BAD_REQUEST, String.class);
        getForBody("/api/atlas/twin?limit=0", auth, HttpStatus.BAD_REQUEST, String.class);
        getForBody("/api/atlas/twin?limit=201", auth, HttpStatus.BAD_REQUEST, String.class);
        getForBody("/api/atlas/twin?offset=-1", auth, HttpStatus.BAD_REQUEST, String.class);
    }

    @Test
    void testTwin_shouldBeIsolatedPerUser() {
        UUID owner = ownerId();
        Map<String, String> ids = seedEverything(owner);
        RegisteredUser other = registerUser("Atlas Twin B");

        AtlasTwin twin = twin(other.headers(), "limit=200");

        assertThat(twin.getNodes()).isEmpty();
        assertThat(twin.getEdges()).isEmpty();
        assertThat(twin.getTotal()).isZero();
        for (String id : ids.values()) {
            getForBody(path(id), other.headers(), HttpStatus.NOT_FOUND, String.class);
        }
        exchangeForBody(HttpMethod.DELETE, path(ids.get("stated")), null, other.headers(), HttpStatus.NOT_FOUND, String.class);
        post(other.headers(), ids.get("stated"), "confirm", null, HttpStatus.NOT_FOUND);
        post(other.headers(), ids.get("stated"), "reject", null, HttpStatus.NOT_FOUND);
        post(other.headers(), ids.get("stated"), "correct", java.util.Map.of("text", "Átírom."), HttpStatus.NOT_FOUND);
        assertThat(factRepository.findByIdAndCreatedByAndDeletedFalse(UUID.fromString(ids.get("stated").substring(5)), owner)).isPresent();
    }

    @Test
    void testTwin_shouldReturn401_withoutAToken() {
        UUID id = UUID.randomUUID();
        for (var response : List.of(
            exchangeForResponse(HttpMethod.GET, "/api/atlas/twin", null, null),
            exchangeForResponse(HttpMethod.GET, "/api/atlas/twin/nodes/fact/" + id, null, null),
            exchangeForResponse(HttpMethod.POST, "/api/atlas/twin/nodes/fact/" + id + "/confirm", null, null),
            exchangeForResponse(HttpMethod.POST, "/api/atlas/twin/nodes/fact/" + id + "/reject", null, null),
            exchangeForResponse(HttpMethod.DELETE, "/api/atlas/twin/nodes/fact/" + id, null, null),
            exchangeForResponse(HttpMethod.GET, "/api/atlas/twin/data-use", null, null))) {
            assertThat(response.getStatusCode()).isEqualTo(HttpStatus.UNAUTHORIZED);
        }
    }

    @Test
    void testTwin_shouldReturn400_forAnUnknownKind_and404ForAMissingItem() {
        HttpHeaders auth = ownerAuthHeaders();

        getForBody("/api/atlas/twin/nodes/banana/" + UUID.randomUUID(), auth, HttpStatus.BAD_REQUEST, String.class);
        getForBody("/api/atlas/twin/nodes/fact/not-a-uuid", auth, HttpStatus.NOT_FOUND, String.class);
        getForBody("/api/atlas/twin/nodes/pattern/" + UUID.randomUUID(), auth, HttpStatus.NOT_FOUND, String.class);
        getForBody("/api/atlas/twin/nodes/metric/NOT_A_METRIC", auth, HttpStatus.NOT_FOUND, String.class);
    }
}
