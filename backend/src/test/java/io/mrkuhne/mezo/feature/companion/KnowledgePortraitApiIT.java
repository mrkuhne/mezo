package io.mrkuhne.mezo.feature.companion;

import io.mrkuhne.mezo.api.dto.KnowledgeFactResponse;
import io.mrkuhne.mezo.api.dto.KnowledgePortraitResponse;
import io.mrkuhne.mezo.api.dto.UpdateFactRequest;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgePortraitRepository;
import io.mrkuhne.mezo.feature.llmlog.context.CallLabels;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

import java.time.temporal.ChronoUnit;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicReference;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.within;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.doAnswer;

/** "Mit tud rólam Boop" — the stored portrait read model over HTTP (mezo-r36n9.319). */
@ActiveProfiles("companion-fake")
class KnowledgePortraitApiIT extends ApiIntegrationTest {

    private static final String PORTRAIT = "/api/companion/portrait";

    @Autowired private KnowledgeFactPopulator facts;
    @MockitoSpyBean private FakeCompanionLlm fakeLlm;
    @Autowired private KnowledgePortraitRepository portraits;
    @Autowired private AppUserRepository users;
    @Autowired private OwnerProperties ownerProperties;
    @Autowired private LlmCallContextHolder contextHolder;

    private UUID owner;

    @BeforeEach
    void setUp() {
        owner = users.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
    }

    private KnowledgePortraitResponse read() {
        return getForBody(PORTRAIT, ownerAuthHeaders(), HttpStatus.OK, KnowledgePortraitResponse.class);
    }

    private KnowledgeFactEntity threeFacts() {
        facts.fact(owner, "Reggel edz, mert akkor van ereje", "train", 2);
        facts.fact(owner, "Laktózérzékeny", "health", 1);
        return facts.fact(owner, "Vacsora után nem eszik", "fuel", 0);
    }

    @Test
    void requiresAToken() {
        getForBody(PORTRAIT, null, HttpStatus.UNAUTHORIZED, Void.class);
    }

    @Test
    void fewFactsNoCall() {
        facts.fact(owner, "Reggel edz", "train", 0);
        facts.fact(owner, "Laktózérzékeny", "health", 0);
        int before = fakeLlm.portraitCallCount();

        KnowledgePortraitResponse response = read();

        assertThat(response.getText()).isNull();
        assertThat(response.getGroups()).isEmpty();
        assertThat(response.getGeneratedAt()).isNull();
        assertThat(fakeLlm.portraitCallCount()).isEqualTo(before);
        assertThat(portraits.findById(owner)).isEmpty();
    }

    @Test
    void firstReadGeneratesAndStores() {
        KnowledgeFactEntity third = threeFacts();
        int before = fakeLlm.portraitCallCount();

        KnowledgePortraitResponse response = read();

        assertThat(response.getText()).isEqualTo(FakeCompanionLlm.PORTRAIT_CANNED_TEXT);
        assertThat(response.getGeneratedAt()).isNotNull();
        assertThat(response.getGroups()).hasSize(3);
        assertThat(response.getGroups()).allSatisfy(g -> {
            assertThat(g.getArt()).isEqualTo("ikon-facts");
            assertThat(g.getFactIds()).hasSize(1);
        });
        assertThat(response.getGroups()).anySatisfy(g -> {
            assertThat(g.getTopic()).isEqualTo("fuel");
            assertThat(g.getFactIds()).containsExactly(third.getId());
        });
        assertThat(fakeLlm.portraitCallCount()).isEqualTo(before + 1);
        assertThat(portraits.findById(owner)).hasValueSatisfying(row -> {
            assertThat(row.getText()).isEqualTo(FakeCompanionLlm.PORTRAIT_CANNED_TEXT);
            assertThat(row.getGroups()).hasSize(3);
            assertThat(row.getInputDigest()).hasSize(3);
            assertThat(row.getFingerprint()).hasSize(64);
        });
    }

    @Test
    void testPortrait_shouldLogUnderItsOwnFeature_whenGenerated() {
        threeFacts();
        AtomicReference<LlmCallContext> captured = new AtomicReference<>();
        doAnswer(invocation -> {
            captured.set(contextHolder.get());
            return invocation.callRealMethod();
        }).when(fakeLlm).complete(anyString(), anyString());

        read();

        assertThat(captured.get()).isEqualTo(CallLabels.label("companion_portrait", "generate", null, null));
    }

    @Test
    void secondReadSameFactsServesStored() {
        threeFacts();
        int before = fakeLlm.portraitCallCount();

        KnowledgePortraitResponse first = read();
        KnowledgePortraitResponse second = read();

        assertThat(fakeLlm.portraitCallCount()).isEqualTo(before + 1);
        assertThat(second.getText()).isEqualTo(first.getText());
        // Postgres rounds to micros; a freshly generated portrait carries the JVM clock's nanos (Linux CI).
        assertThat(second.getGeneratedAt()).isCloseTo(first.getGeneratedAt(), within(1, ChronoUnit.MICROS));
    }

    @Test
    void forgetRegeneratesAtOnce() {
        KnowledgeFactEntity third = threeFacts();
        facts.fact(owner, "Napi 3 liter vizet iszik", "life", 0);
        int before = fakeLlm.portraitCallCount();
        read();

        deleteAndExpect("/api/companion/fact/" + third.getId(), ownerAuthHeaders(), HttpStatus.NO_CONTENT);
        KnowledgePortraitResponse after = read();

        assertThat(fakeLlm.portraitCallCount()).isEqualTo(before + 2);
        assertThat(after.getGroups()).flatExtracting(g -> g.getFactIds()).doesNotContain(third.getId());
        assertThat(after.getGroups()).hasSize(3);
    }

    @Test
    void anAddedFactWaitsForTheDailyRefresh() {
        threeFacts();
        int before = fakeLlm.portraitCallCount();
        read();

        facts.fact(owner, "Új tény ma", "life", 0);
        KnowledgePortraitResponse second = read();

        assertThat(fakeLlm.portraitCallCount()).isEqualTo(before + 1);
        assertThat(second.getGroups()).flatExtracting(g -> g.getFactIds()).hasSize(3);
    }

    @Test
    void llmGarbageDegrades() {
        facts.fact(owner, "Reggel edz " + FakeCompanionLlm.PORTRAIT_GARBAGE, "train", 2);
        facts.fact(owner, "Laktózérzékeny", "health", 1);
        facts.fact(owner, "Vacsora után nem eszik", "fuel", 0);

        KnowledgePortraitResponse response = read();

        assertThat(response.getText()).isNull();
        assertThat(response.getGroups()).isEmpty();
        assertThat(response.getGeneratedAt()).isNull();
        assertThat(portraits.findById(owner)).isEmpty();
    }

    @Test
    void llmGarbageAfterAStoredPortraitKeepsTheStoredOne() {
        KnowledgeFactEntity first = threeFacts();
        KnowledgePortraitResponse stored = read();

        patchForBody("/api/companion/fact/" + first.getId(),
                UpdateFactRequest.builder().factText("Vacsora után nem eszik " + FakeCompanionLlm.PORTRAIT_GARBAGE).build(),
                ownerAuthHeaders(), HttpStatus.OK, KnowledgeFactResponse.class);
        KnowledgePortraitResponse after = read();

        assertThat(after.getText()).isEqualTo(stored.getText());
        assertThat(after.getGeneratedAt()).isCloseTo(stored.getGeneratedAt(), within(1, ChronoUnit.MICROS));
    }

    @Test
    void otherUsersFactsNeverInPrompt() {
        RegisteredUser other = registerUser("Mas");
        facts.fact(other.id(), "TITKOS-MAS-TENY egy", "health", 5);
        facts.fact(other.id(), "TITKOS-MAS-TENY ketto", "train", 5);
        facts.fact(other.id(), "TITKOS-MAS-TENY harom", "fuel", 5);
        threeFacts();

        KnowledgePortraitResponse response = read();

        assertThat(response.getGroups()).hasSize(3);
        assertThat(fakeLlm.lastPortraitUserMessage()).doesNotContain("TITKOS-MAS-TENY").contains("Laktózérzékeny");
    }
}
