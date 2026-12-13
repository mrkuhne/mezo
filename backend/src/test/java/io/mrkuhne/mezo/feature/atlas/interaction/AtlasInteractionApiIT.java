package io.mrkuhne.mezo.feature.atlas.interaction;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasInteraction;
import io.mrkuhne.mezo.api.dto.AtlasInteractionOrigin;
import io.mrkuhne.mezo.api.dto.AtlasInteractionRequest;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.atlas.core.text.UntrustedContent;
import io.mrkuhne.mezo.feature.atlas.interaction.entity.InteractionEntity;
import io.mrkuhne.mezo.feature.atlas.interaction.repository.InteractionRepository;
import io.mrkuhne.mezo.feature.atlas.interaction.service.InteractionTurnGuidance;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.ExperimentPopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.PatternPopulator;
import io.mrkuhne.mezo.support.populator.PersonPopulator;
import io.mrkuhne.mezo.support.populator.TrainPopulator;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;

/** Interaction contexts over HTTP and the turn guidance that picks them up; the clock is pinned to 2026-12-14 07:00. */
@Import(AtlasInteractionApiIT.PinnedClockConfig.class)
class AtlasInteractionApiIT extends ApiIntegrationTest {

    private static final ZoneId BUD = ZoneId.of("Europe/Budapest");
    private static final Instant NOW = LocalDate.of(2026, 12, 14).atTime(7, 0).atZone(BUD).toInstant();

    @TestConfiguration
    static class PinnedClockConfig {
        @Bean
        Clock atlasInteractionTestClock() {
            return Clock.fixed(NOW, BUD);
        }
    }

    @Autowired private AppUserRepository appUserRepository;
    @Autowired private OwnerProperties ownerProperties;
    @Autowired private TrainPopulator train;
    @Autowired private PatternPopulator patterns;
    @Autowired private ExperimentPopulator experiments;
    @Autowired private KnowledgeFactPopulator factPopulator;
    @Autowired private PersonPopulator personPopulator;
    @Autowired private AtlasEventService events;
    @Autowired private InteractionRepository repository;
    @Autowired private InteractionTurnGuidance guidance;
    @Autowired private AtlasDataUseService dataUse;

    private UUID owner() {
        return appUserRepository.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
    }

    private static AtlasInteractionRequest request(String surface, String kind, String intent, java.util.function.Consumer<AtlasInteractionOrigin> more) {
        AtlasInteractionOrigin origin = AtlasInteractionOrigin.builder().surface(surface).objectKind(kind).build();
        more.accept(origin);
        return AtlasInteractionRequest.builder().origin(origin).intent(intent).build();
    }

    private AtlasInteraction create(HttpHeaders auth, AtlasInteractionRequest request) {
        return postForBody("/api/atlas/interactions", request, auth, HttpStatus.OK, AtlasInteraction.class);
    }

    @Test
    void testCreate_shouldReturn401_whenNotAuthenticated() {
        var r = exchangeForResponse(HttpMethod.POST, "/api/atlas/interactions",
            request("chart", "metric", "analyze", o -> o.setMetric("SLEEP_DURATION_H")), new HttpHeaders());

        assertThat(r.getStatusCode()).isEqualTo(HttpStatus.UNAUTHORIZED);
        assertThat(exchangeForResponse(HttpMethod.GET, "/api/atlas/interactions/" + UUID.randomUUID(), null, new HttpHeaders()).getStatusCode())
            .isEqualTo(HttpStatus.UNAUTHORIZED);
    }

    @Test
    void testCreate_shouldOpenAChatOverAMetricPeriod_whenAChartIsTapped() {
        AtlasInteraction i = create(ownerAuthHeaders(), request("chart", "metric", "discuss", o -> {
            o.setMetric("SLEEP_DURATION_H");
            o.setFrom(LocalDate.of(2026, 12, 1));
            o.setTo(LocalDate.of(2026, 12, 7));
        }));

        assertThat(i.getInteractionId()).isNotNull();
        assertThat(i.getDestination().getKind()).isEqualTo("chat");
        assertThat(i.getOpener().getSuggestedMessage()).contains("dec. 1.");
        assertThat(i.getOpener().getView().getBlocks()).isNotEmpty();
        assertThat(i.getContextRefs()).hasSize(1);
        assertThat(i.getContextRefs().getFirst().getId()).startsWith("metric:SLEEP_DURATION_H:2026-12-01..2026-12-07");
        assertThat(i.getExpiresAt().toInstant()).isAfter(NOW);
        AtlasInteraction again = getForBody("/api/atlas/interactions/" + i.getInteractionId(), ownerAuthHeaders(), HttpStatus.OK, AtlasInteraction.class);
        assertThat(again.getInteractionId()).isEqualTo(i.getInteractionId());
        assertThat(again.getOpener().getTitle()).isEqualTo(i.getOpener().getTitle());
    }

    @Test
    void testCreate_shouldAnswerWithAViewDestination_whenAMetricIsToBeAnalysed() {
        AtlasInteraction i = create(ownerAuthHeaders(), request("chart", "metric", "analyze", o -> o.setMetric("SLEEP_DURATION_H")));

        assertThat(i.getDestination().getKind()).isEqualTo("view");
    }

    @Test
    void testCreate_shouldReturn404_whenTheMetricIsUnknown() {
        postForBody("/api/atlas/interactions", request("chart", "metric", "discuss", o -> o.setMetric("NO_SUCH_METRIC")),
            ownerAuthHeaders(), HttpStatus.NOT_FOUND, String.class);
    }

    @Test
    void testCreate_shouldAcceptADayAndRejectAFutureOne() {
        HttpHeaders auth = ownerAuthHeaders();

        AtlasInteraction i = create(auth, request("dashboard", "day", "celebrate", o -> o.setFrom(LocalDate.of(2026, 12, 10))));
        postForBody("/api/atlas/interactions", request("dashboard", "day", "discuss", o -> o.setFrom(LocalDate.of(2026, 12, 20))),
            auth, HttpStatus.BAD_REQUEST, String.class);
        postForBody("/api/atlas/interactions", request("dashboard", "day", "discuss", o -> { }), auth, HttpStatus.BAD_REQUEST, String.class);

        assertThat(i.getOpener().getSuggestedMessage()).isNotBlank();
        assertThat(i.getIntent()).isEqualTo("celebrate");
    }

    @Test
    void testCreate_shouldNamePeriodAndSceneForAReviewScene() {
        AtlasInteraction i = create(ownerAuthHeaders(), request("review", "review_scene", "explain_source", o -> {
            o.setSceneId("key_metrics");
            o.setReviewKind("week");
            o.setFrom(LocalDate.of(2026, 12, 7));
            o.setTo(LocalDate.of(2026, 12, 13));
        }));

        assertThat(i.getDestination().getKind()).isEqualTo("review");
        assertThat(i.getOpener().getSuggestedMessage()).isNotBlank();
        assertThat(i.getContextRefs().getFirst().getId()).startsWith("review:");
        postForBody("/api/atlas/interactions", request("review", "review_scene", "discuss", o -> o.setSceneId("key_metrics")),
            ownerAuthHeaders(), HttpStatus.BAD_REQUEST, String.class);
    }

    @Test
    void testCreate_shouldCoverEachObjectKindTheOwnerHas() {
        UUID owner = owner();
        HttpHeaders auth = ownerAuthHeaders();
        UUID workout = train.createWorkoutSession(owner, null, "Hát nap", "gym", 1, "completed").getId();
        UUID pattern = patterns.statistical(owner).getId();
        UUID experiment = experiments.experiment(owner, "completed", "SLEEP_DURATION_H", "up").getId();
        UUID fact = factPopulator.fact(owner, "Szeretek korán kelni", "life", 1).getId();
        UUID person = personPopulator.createPerson(owner, "Teszt Elek").getId();
        UUID imported = UUID.randomUUID();
        events.record(owner, AtlasEventService.IMPORT_CONFIRMED, "import", imported, NOW, Map.of(), "import:" + imported);

        assertThat(create(auth, request("workout", "workout", "celebrate", o -> o.setObjectId(workout))).getContextRefs()).hasSize(1);
        AtlasInteraction discovery = create(auth, request("discovery", "discovery", "explain_source", o -> o.setObjectId(pattern)));
        assertThat(discovery.getDestination().getKind()).isEqualTo("discovery");
        assertThat(discovery.getDestination().getObjectId()).isEqualTo(pattern);
        assertThat(create(auth, request("experiment", "experiment", "analyze", o -> o.setObjectId(experiment))).getDestination().getKind())
            .isEqualTo("experiment");
        assertThat(create(auth, request("twin", "twin_node", "explain_source", o -> o.setObjectId(fact))).getDestination().getKind())
            .isEqualTo("twin_node");
        assertThat(create(auth, request("twin", "twin_node", "discuss", o -> o.setObjectId(person))).getDestination().getKind())
            .isEqualTo("chat");
        assertThat(create(auth, request("chat", "import", "discuss", o -> o.setObjectId(imported))).getContextRefs().getFirst().getId())
            .startsWith("import:");
    }

    @Test
    void testCreate_shouldReturn404_whenTheObjectIsMissingOrForeign() {
        UUID owner = owner();
        RegisteredUser other = registerUser("Interaction B");
        UUID workout = train.createWorkoutSession(owner, null, "Hát nap", "gym", 1, "completed").getId();
        UUID pattern = patterns.statistical(owner).getId();
        UUID fact = factPopulator.fact(owner, "Szeretek korán kelni", "life", 1).getId();
        HttpHeaders theirs = other.headers();
        HttpHeaders mine = ownerAuthHeaders();

        for (String[] kind : new String[][] {{"workout", "workout"}, {"discovery", "discovery"}, {"twin", "twin_node"}, {"experiment", "experiment"}, {"chat", "import"}}) {
            postForBody("/api/atlas/interactions", request(kind[0], kind[1], "discuss", o -> o.setObjectId(UUID.randomUUID())),
                mine, HttpStatus.NOT_FOUND, String.class);
        }
        postForBody("/api/atlas/interactions", request("workout", "workout", "discuss", o -> o.setObjectId(workout)), theirs, HttpStatus.NOT_FOUND, String.class);
        postForBody("/api/atlas/interactions", request("discovery", "discovery", "discuss", o -> o.setObjectId(pattern)), theirs, HttpStatus.NOT_FOUND, String.class);
        postForBody("/api/atlas/interactions", request("twin", "twin_node", "discuss", o -> o.setObjectId(fact)), theirs, HttpStatus.NOT_FOUND, String.class);
        postForBody("/api/atlas/interactions", request("workout", "workout", "discuss", o -> { }), mine, HttpStatus.NOT_FOUND, String.class);
    }

    @Test
    void testCreate_shouldRejectUnknownIntentAndKind_atTheContractEdge() {
        postForBody("/api/atlas/interactions", request("chart", "metric", "fly_away", o -> o.setMetric("SLEEP_DURATION_H")),
            ownerAuthHeaders(), HttpStatus.BAD_REQUEST, String.class);
        postForBody("/api/atlas/interactions", request("chart", "spaceship", "discuss", o -> { }),
            ownerAuthHeaders(), HttpStatus.BAD_REQUEST, String.class);
    }

    @Test
    void testGet_shouldReturn404_whenMissingForeignOrExpired() {
        HttpHeaders mine = ownerAuthHeaders();
        AtlasInteraction i = create(mine, request("chart", "metric", "discuss", o -> o.setMetric("SLEEP_DURATION_H")));
        RegisteredUser other = registerUser("Interaction C");

        getForBody("/api/atlas/interactions/" + UUID.randomUUID(), mine, HttpStatus.NOT_FOUND, String.class);
        getForBody("/api/atlas/interactions/" + i.getInteractionId(), other.headers(), HttpStatus.NOT_FOUND, String.class);
        InteractionEntity row = repository.findById(i.getInteractionId()).orElseThrow();
        row.setExpiresAt(NOW.minusSeconds(1));
        repository.saveAndFlush(row);
        getForBody("/api/atlas/interactions/" + i.getInteractionId(), mine, HttpStatus.NOT_FOUND, String.class);
    }

    @Test
    void testGuidance_shouldReactToTheMarkerAtTheStartOfTheMessage() {
        UUID owner = owner();
        AtlasInteraction i = create(ownerAuthHeaders(), request("chart", "metric", "analyze", o -> o.setMetric("SLEEP_DURATION_H")));
        String marker = "[atlas-interaction:" + i.getInteractionId() + "]";

        Optional<String> hit = guidance.guidance(owner, marker + " Nézzük meg ezt.");

        assertThat(hit).isPresent();
        assertThat(hit.get()).contains("SLEEP_DURATION_H").contains("analyze");
        assertThat(guidance.guidance(owner, "Nézzük meg ezt. " + marker)).isEmpty();
        assertThat(guidance.guidance(owner, "Szia!")).isEmpty();
        assertThat(guidance.guidance(owner, null)).isEmpty();
        assertThat(guidance.guidance(owner, "[atlas-interaction:nem-uuid] szia")).isEmpty();
    }

    @Test
    void testGuidance_shouldGiveNothing_whenUnknownExpiredOrForeign() {
        UUID owner = owner();
        AtlasInteraction i = create(ownerAuthHeaders(), request("chart", "metric", "analyze", o -> o.setMetric("SLEEP_DURATION_H")));
        RegisteredUser other = registerUser("Interaction D");
        String marker = "[atlas-interaction:" + i.getInteractionId() + "] szia";

        assertThat(guidance.guidance(owner, "[atlas-interaction:" + UUID.randomUUID() + "] szia")).isEmpty();
        assertThat(guidance.guidance(other.id(), marker)).isEmpty();
        InteractionEntity row = repository.findById(i.getInteractionId()).orElseThrow();
        row.setExpiresAt(NOW.minusSeconds(1));
        repository.saveAndFlush(row);
        assertThat(guidance.guidance(owner, marker)).isEmpty();
    }

    @Test
    void testCreate_shouldReturn404AndStoreNothing_whenTheObjectsDataDomainIsSwitchedOff() {
        UUID owner = owner();
        HttpHeaders auth = ownerAuthHeaders();
        UUID workout = train.createWorkoutSession(owner, null, "Hát nap", "gym", 1, "completed").getId();
        UUID fact = factPopulator.fact(owner, "Szeretek korán kelni", "life", 1).getId();
        UUID person = personPopulator.createPerson(owner, "Teszt Elek").getId();
        long before = repository.count();
        dataUse.set(owner, Map.of("memory", false, "people", false, "training", false));

        postForBody("/api/atlas/interactions", request("twin", "twin_node", "discuss", o -> o.setObjectId(fact)), auth, HttpStatus.NOT_FOUND, String.class);
        postForBody("/api/atlas/interactions", request("twin", "twin_node", "discuss", o -> o.setObjectId(person)), auth, HttpStatus.NOT_FOUND, String.class);
        postForBody("/api/atlas/interactions", request("workout", "workout", "discuss", o -> o.setObjectId(workout)), auth, HttpStatus.NOT_FOUND, String.class);

        assertThat(repository.count()).isEqualTo(before);
        dataUse.set(owner, Map.of("memory", true, "people", true, "training", true));
        assertThat(create(auth, request("twin", "twin_node", "discuss", o -> o.setObjectId(fact))).getContextRefs()).hasSize(1);
    }

    @Test
    void testGuidance_shouldFenceTheFreeTextAndCarryTheRule() {
        UUID owner = owner();
        AtlasInteraction i = create(ownerAuthHeaders(), request("chart", "metric", "analyze", o -> o.setMetric("SLEEP_DURATION_H")));

        String text = guidance.guidance(owner, "[atlas-interaction:" + i.getInteractionId() + "] szia").orElseThrow();

        assertThat(text).contains(UntrustedContent.RULE).contains("<<<ADAT:metric>>>\nSLEEP_DURATION_H\n<<<ADAT-VÉGE:metric>>>");
    }
}
