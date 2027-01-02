package io.mrkuhne.mezo.feature.companion;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.FactDecisionRequest;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.service.FactCandidateService;
import io.mrkuhne.mezo.feature.companion.service.FactExtractionService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import java.util.concurrent.atomic.AtomicReference;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 2.1 (mezo-r36n9.485.5): with {@code structured-extraction} on, the extractor's labels are checked in code —
 * someone else's sentence, a hypothetical and a one-off event never become a candidate, the kept candidate carries
 * its normalised labels, and accepting it copies them (and the stated window) onto the knowledge fact. A scripted
 * LLM answers extraction with the test's array — not through the turn's text, so the quote check sees only what the
 * user said. Invented examples only.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.atlas.structured-extraction=true",
    "mezo.companion.atlas.supersede-on-correction=true"
})
class AtlasStructuredExtractionIT extends AbstractIntegrationTest {

    @Autowired private FactExtractionService extraction;
    @Autowired private FactCandidateService candidates;
    @Autowired private LearnedFactRepository learnedFactRepository;
    @Autowired private KnowledgeFactRepository factRepository;
    @Autowired private DatabasePopulator users;
    @Autowired private ScriptedLlm llm;
    @Autowired private io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator knowledgeFacts;
    @Autowired private io.mrkuhne.mezo.feature.companion.service.OwnerToday ownerToday;

    static class ScriptedLlm extends FakeCompanionLlm {
        final AtomicReference<String> answer = new AtomicReference<>("[]");
        final AtomicReference<String> lastSystem = new AtomicReference<>();
        @Override public String complete(String system, String message) {
            if (system.contains(FactExtractionService.EXTRACTION_MARKER)) {
                lastSystem.set(system);
                return answer.get();
            }
            return super.complete(system, message);
        }
    }

    @TestConfiguration
    static class Configuration {
        @Bean @Primary ScriptedLlm scriptedLlm() { return new ScriptedLlm(); }
    }

    private static String item(String fact, String category, String owner, String subject, String modality,
                               String quote, String duration, String validFrom, String validTo, String sensitivity) {
        return "{\"fact\":\"" + fact + "\",\"category\":\"" + category + "\",\"owner\":\"" + owner
                + "\",\"subject\":\"" + subject + "\",\"modality\":\"" + modality + "\",\"explicitness\":\"explicit\""
                + ",\"quote\":\"" + quote + "\",\"duration\":\"" + duration + "\""
                + (validFrom == null ? "" : ",\"validFrom\":\"" + validFrom + "\"")
                + (validTo == null ? "" : ",\"validTo\":\"" + validTo + "\"")
                + ",\"sensitivity\":\"" + sensitivity + "\",\"topic\":\"edzes\",\"confidence\":\"high\"}";
    }

    private List<LearnedFactEntity> extract(UUID user, String said, String... items) {
        llm.answer.set("[" + String.join(",", items) + "]");
        extraction.extractFromTurn(user, null, said, "Rendben.");
        return learnedFactRepository.findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(user);
    }

    @Test
    void testExtract_shouldKeepOnlyTheUsersOwnLastingClaims() {
        UUID user = users.populateUser("atlas-21-gate@test.local");

        List<LearnedFactEntity> kept = extract(user,
                "Reggel edzek, munka előtt. A feleségem vegetáriánus. Ha vegán lennék, fogynék. Tegnap futottam.",
                item("Reggel edzek, munka előtt.", "train", "mocor", "self", "asserted", "reggel edzek, munka előtt",
                        "durable", null, null, "none"),
                item("Vegetáriánus vagyok.", "fuel", "falat", "self", "asserted", "a feleségem vegetáriánus",
                        "durable", null, null, "none"),
                item("Vegán vagyok.", "fuel", "falat", "self", "hypothetical", "ha vegán lennék", "durable", null,
                        null, "none"),
                item("Tegnap futottam.", "train", "mocor", "self", "asserted", "tegnap futottam", "event", null, null,
                        "none"));

        assertThat(kept).singleElement().satisfies(c -> {
            assertThat(c.getCandidateText()).isEqualTo("Reggel edzek, munka előtt.");
            assertThat(c.getExplicitness()).isEqualTo("explicit");
            assertThat(c.getSensitivity()).isEqualTo("none");
            assertThat(c.getTopic()).isEqualTo("edzes");
            assertThat(c.getConfidence()).isEqualTo("high");
            assertThat(c.getDuration()).isEqualTo("durable");
            assertThat(c.getEvidenceQuote()).isEqualTo("reggel edzek, munka előtt");
        });
    }

    @Test
    void testAccept_shouldCopyTheLabelsAndTheStatedWindowOntoTheFact() {
        UUID user = users.populateUser("atlas-21-accept@test.local");
        LearnedFactEntity candidate = extract(user, "Januárban Lisszabonban dolgozom.",
                item("Januárban Lisszabonban dolgozom.", "life", "mezo", "self", "asserted",
                        "januárban lisszabonban dolgozom", "temporary", "2027-01-01", "2027-01-31", "none"))
                .getFirst();
        FactDecisionRequest accept = new FactDecisionRequest();
        accept.setDecision(FactDecisionRequest.DecisionEnum.ACCEPT);

        UUID factId = candidates.decide(user, candidate.getId(), accept).getPromotedFactId();

        KnowledgeFactEntity fact = factRepository.findById(factId).orElseThrow();
        assertThat(fact.getValidFrom()).isEqualTo(LocalDate.of(2027, 1, 1));
        assertThat(fact.getValidTo()).isEqualTo(LocalDate.of(2027, 1, 31));
        assertThat(fact.getDuration()).isEqualTo("temporary");
        assertThat(fact.getExplicitness()).isEqualTo("explicit");
        assertThat(fact.getSensitivity()).isEqualTo("none");
    }

    /** Review finding: a replacement with a later stated start would leave neither fact current until then. */
    @Test
    void testAccept_shouldStartAReplacementTheDayItWasSaid_andEndTheOldFactTheDayBefore() {
        UUID user = users.populateUser("atlas-21-replace@test.local");
        KnowledgeFactEntity old = knowledgeFacts.fact(user, "Szereti a marhapörköltet", "fuel", 1);
        LocalDate today = ownerToday.today();
        String said = "Januártól vegetáriánus leszek, a marhapörköltet is elhagyom.";
        // The stated start must lie ahead of the day the test runs, or there is nothing to bring forward.
        LearnedFactEntity candidate = extract(user, said,
                item("Vegetáriánus", "fuel", "falat", "self", "asserted", "januártól vegetáriánus leszek",
                        "durable", today.plusMonths(1).toString(), null, "none").replace("}", ",\"replaces\":\"F1\"}"))
                .getFirst();
        assertThat(candidate.getReplacesFactId()).isEqualTo(old.getId());
        FactDecisionRequest accept = new FactDecisionRequest();
        accept.setDecision(FactDecisionRequest.DecisionEnum.ACCEPT);

        UUID factId = candidates.decide(user, candidate.getId(), accept).getPromotedFactId();

        assertThat(factRepository.findById(factId).orElseThrow().getValidFrom()).isEqualTo(today);
        KnowledgeFactEntity replaced = factRepository.findById(old.getId()).orElseThrow();
        assertThat(replaced.getSupersededBy()).isEqualTo(factId);
        assertThat(replaced.getValidTo()).isEqualTo(today.minusDays(1));
    }

    @Test
    void testExtract_shouldRaiseHealthSensitivity_andMarkAnUnfoundQuoteInferred() {
        UUID user = users.populateUser("atlas-21-raise@test.local");

        LearnedFactEntity c = extract(user, "Hosszú futás után megint fájt.",
                item("Fáj a térdem hosszú futás után.", "health", "deru", "self", "asserted",
                        "a térdem mindig fáj", "durable", null, null, "none")).getFirst();

        assertThat(c.getSensitivity()).isEqualTo("health");
        assertThat(c.getExplicitness()).isEqualTo("inferred");
    }

    @Test
    void testExtract_shouldAskForTheLabelsWithTheOwnersToday() {
        UUID user = users.populateUser("atlas-21-prompt@test.local");

        extract(user, "Reggel edzek.");

        assertThat(llm.lastSystem.get()).contains("\"subject\"", "\"quote\"", "a mai nap: ");
    }
}
