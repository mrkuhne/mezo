package io.mrkuhne.mezo.feature.companion;

import io.mrkuhne.mezo.api.dto.FactUsageResponse;
import io.mrkuhne.mezo.api.dto.KnowledgeFactResponse;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.memory.entity.MemoryRetrievalRunEntity;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.CreatedAtBackdater;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.MemoryItemPopulator;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;

import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;

/** „Így van" and „Legutóbb ehhez kellett" over HTTP (mezo-r36n9.319). */
class FactConfirmAndUsageApiIT extends ApiIntegrationTest {

    private static final String USAGE = "/api/companion/fact/usage";

    @Autowired private KnowledgeFactPopulator facts;
    @Autowired private MemoryItemPopulator audit;
    @Autowired private CreatedAtBackdater backdater;
    @Autowired private AppUserRepository users;
    @Autowired private OwnerProperties ownerProperties;

    private UUID owner;

    @BeforeEach
    void setUp() {
        owner = users.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
    }

    /** One retrieval run under {@code policy} that SELECTED the fact, {@code age} ago. */
    private MemoryRetrievalRunEntity pick(UUID user, UUID factId, String policy, String rawQuery, Duration age,
                                          boolean selected) {
        MemoryRetrievalRunEntity run = audit.run(user, UUID.randomUUID(), policy, "NEW", rawQuery, Map.of());
        audit.result(user, run, "knowledge_fact", factId, null, 1, selected, "snapshot", null,
                io.mrkuhne.mezo.feature.companion.memory.entity.ScoreBreakdownEnvelope.empty());
        backdater.backdate("memory_retrieval_run", run.getId(), Instant.now().minus(age));
        return run;
    }

    private List<FactUsageResponse> usage(String query) {
        return getForList(USAGE + query, ownerAuthHeaders(), HttpStatus.OK, FactUsageResponse.class);
    }

    @Test
    void confirmIncrementsAndStamps() {
        KnowledgeFactEntity fact = facts.fact(owner, "Reggel edz", "train", 2);

        KnowledgeFactResponse once = postForBody("/api/companion/fact/" + fact.getId() + "/confirm", null,
                ownerAuthHeaders(), HttpStatus.OK, KnowledgeFactResponse.class);
        KnowledgeFactResponse twice = postForBody("/api/companion/fact/" + fact.getId() + "/confirm", null,
                ownerAuthHeaders(), HttpStatus.OK, KnowledgeFactResponse.class);

        assertThat(once.getReinforcementCount()).isEqualTo(3);
        assertThat(once.getLastReinforcedAt()).isNotNull();
        assertThat(once.getOwnerConfirmedAt()).isNotNull();
        assertThat(twice.getReinforcementCount()).isEqualTo(4);
        assertThat(twice.getOwnerConfirmedAt()).isAfterOrEqualTo(once.getOwnerConfirmedAt());
        List<KnowledgeFactResponse> listed = getForList("/api/companion/fact", ownerAuthHeaders(), HttpStatus.OK,
                KnowledgeFactResponse.class);
        assertThat(listed).singleElement().satisfies(f -> assertThat(f.getOwnerConfirmedAt()).isNotNull());
    }

    @Test
    void confirmOtherUsersFact404() {
        RegisteredUser other = registerUser("Mas");
        KnowledgeFactEntity theirs = facts.fact(other.id(), "Az övé", "life", 0);

        postForBody("/api/companion/fact/" + theirs.getId() + "/confirm", null, ownerAuthHeaders(),
                HttpStatus.NOT_FOUND, String.class);
        postForBody("/api/companion/fact/" + UUID.randomUUID() + "/confirm", null, ownerAuthHeaders(),
                HttpStatus.NOT_FOUND, String.class);
        postForBody("/api/companion/fact/" + theirs.getId() + "/confirm", null, null,
                HttpStatus.UNAUTHORIZED, Void.class);
    }

    @Test
    void usageCountsOnlySelectedOwnFacts() {
        RegisteredUser other = registerUser("Mas");
        KnowledgeFactEntity used = facts.fact(owner, "Használt", "train", 0);
        KnowledgeFactEntity shownNotSelected = facts.fact(owner, "Csak jelölt", "fuel", 0);
        KnowledgeFactEntity theirs = facts.fact(other.id(), "Az övé", "life", 0);
        pick(owner, used.getId(), "CHAT_AMBIENT", "kérdés", Duration.ofDays(1), true);
        pick(owner, shownNotSelected.getId(), "CHAT_AMBIENT", "kérdés", Duration.ofDays(1), false);
        pick(other.id(), theirs.getId(), "CHAT_AMBIENT", "kérdés", Duration.ofDays(1), true);

        List<FactUsageResponse> mine = usage("");

        assertThat(mine).extracting(FactUsageResponse::getFactId).containsExactly(used.getId());
        assertThat(mine.get(0).getTotal()).isEqualTo(1);
        List<FactUsageResponse> theirsList = getForList(USAGE, other.headers(), HttpStatus.OK, FactUsageResponse.class);
        assertThat(theirsList).extracting(FactUsageResponse::getFactId).containsExactly(theirs.getId());
    }

    @Test
    void usageGroupsByPlace() {
        KnowledgeFactEntity fact = facts.fact(owner, "Sokszor kell", "health", 0);
        pick(owner, fact.getId(), "MORNING_BRIEFING", "reggel", Duration.ofDays(1), true);
        pick(owner, fact.getId(), "CHAT_AMBIENT", "a", Duration.ofDays(2), true);
        pick(owner, fact.getId(), "CHAT_AMBIENT", "b", Duration.ofDays(3), true);
        pick(owner, fact.getId(), "WEEKLY_MEMOIR", "hét", Duration.ofDays(4), true);
        pick(owner, fact.getId(), "EXTRACTION", "valami üzenet", Duration.ofDays(5), true);
        pick(owner, fact.getId(), "EXTRACTION", "NAPI ÖSSZEFOGLALÓ: sok minden", Duration.ofDays(6), true);
        pick(owner, fact.getId(), "PREDICTION_EVIDENCE", "x", Duration.ofDays(7), true);
        pick(owner, fact.getId(), "REFLECTION", "y", Duration.ofDays(8), true);

        FactUsageResponse u = usage("").get(0);

        assertThat(u.getTotal()).isEqualTo(8);
        assertThat(u.getPlaces().getMorning()).isEqualTo(1);
        assertThat(u.getPlaces().getChat()).isEqualTo(2);
        assertThat(u.getPlaces().getWeekly()).isEqualTo(1);
        assertThat(u.getPlaces().getLearning()).isEqualTo(1);
        assertThat(u.getPlaces().getDaySummary()).isEqualTo(1);
        assertThat(u.getPlaces().getBackground()).isEqualTo(2);
        assertThat(u.getLastUsedAt()).isNotNull();
    }

    @Test
    void usageRespectsDays() {
        KnowledgeFactEntity fact = facts.fact(owner, "Régen kellett", "health", 0);
        pick(owner, fact.getId(), "CHAT_AMBIENT", "régi", Duration.ofDays(40), true);

        assertThat(usage("")).isEmpty();
        assertThat(usage("?days=30")).isEmpty();
        assertThat(usage("?days=60")).singleElement().satisfies(u -> assertThat(u.getTotal()).isEqualTo(1));
        getForBody(USAGE + "?days=0", ownerAuthHeaders(), HttpStatus.BAD_REQUEST, String.class);
        getForBody(USAGE + "?days=91", ownerAuthHeaders(), HttpStatus.BAD_REQUEST, String.class);
    }

    @Test
    void unusedFactAbsent() {
        facts.fact(owner, "Senki nem kérte", "life", 0);

        assertThat(usage("")).isEmpty();
    }

    @Test
    void recentKeepsThreeNewestWithChatQuestionOnly() {
        KnowledgeFactEntity fact = facts.fact(owner, "Gyakran kell", "health", 0);
        String longQuestion = "Mit egyek edzés után? ".repeat(20);
        pick(owner, fact.getId(), "CHAT_AMBIENT", "legrégebbi kérdés", Duration.ofDays(10), true);
        pick(owner, fact.getId(), "CHAT_AMBIENT", longQuestion, Duration.ofDays(1), true);
        pick(owner, fact.getId(), "MORNING_BRIEFING", "reggeli lekérdezés", Duration.ofDays(2), true);
        pick(owner, fact.getId(), "CHAT_AMBIENT", "  Fáj a térdem  ", Duration.ofDays(3), true);

        FactUsageResponse u = usage("").get(0);

        assertThat(u.getTotal()).isEqualTo(4);
        assertThat(u.getRecent()).hasSize(3);
        ZoneId zone = ZoneId.of("Europe/Budapest");
        assertThat(u.getRecent()).extracting(r -> r.getDate())
                .containsExactly(Instant.now().minus(Duration.ofDays(1)).atZone(zone).toLocalDate(),
                        Instant.now().minus(Duration.ofDays(2)).atZone(zone).toLocalDate(),
                        Instant.now().minus(Duration.ofDays(3)).atZone(zone).toLocalDate());
        assertThat(u.getRecent()).extracting(r -> r.getPlace()).containsExactly("chat", "morning", "chat");
        assertThat(u.getRecent().get(0).getQuestion()).hasSize(120).startsWith("Mit egyek edzés után?");
        assertThat(u.getRecent().get(1).getQuestion()).isNull();
        assertThat(u.getRecent().get(2).getQuestion()).isEqualTo("Fáj a térdem");
    }
}
