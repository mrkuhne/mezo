package io.mrkuhne.mezo.feature.proactive;

import static org.assertj.core.api.Assertions.assertThat;
import io.mrkuhne.mezo.feature.proactive.service.FeedContextAssembler;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.CompanionMessagePopulator;
import io.mrkuhne.mezo.support.populator.CompanionPreferencesPopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

@ActiveProfiles("companion-fake")
@TestPropertySource(properties = "mezo.feature.contextual-feed.enabled=true")
class FeedContextAssemblerIT extends AbstractIntegrationTest {
    @Autowired private io.mrkuhne.mezo.support.populator.RecoveryPeriodPopulator recoveryPeriodPopulator;
    @Autowired private FeedContextAssembler assembler;
    @Autowired private DatabasePopulator users;
    @Autowired private CompanionMessagePopulator messages;
    @Autowired private CompanionPreferencesPopulator preferences;
    @Autowired private KnowledgeFactPopulator knowledgeFacts;
    @Autowired private io.mrkuhne.mezo.support.populator.JournalPopulator journal;

    @Test
    void testAssemble_shouldPrioritizeFreshEvidenceAndIncludePersonalContext_whenHistoryExists() {
        var user = users.populateUser("context-assemble@test.local");
        var today = LocalDate.of(2026, 9, 23);
        var now = Instant.parse("2026-09-23T10:00:00Z");
        preferences.preferences(user, "Szeretek röplabdázni.", "Legyél konkrét.", false);
        var prior = messages.createMessage(user, today.minusDays(1), "weight", "Előzmény",
                List.of("Megnézzük a következő mérést."), now.minusSeconds(86400));
        var result = assembler.assemble(user, today, now, "weight", "FRISS MÉRÉS: 80,2 kg");
        assertThat(result.text()).startsWith("FRISS MÉRÉS: 80,2 kg")
                .contains("Szeretek röplabdázni", "Legyél konkrét", "Megnézzük a következő mérést");
        assertThat(result.priorMessageIds()).contains(prior.getId());
        assertThat(result.text()).doesNotContain("MEGERŐSÍTETT TÉNYEK");
    }

    @Test
    void testAssemble_shouldIncludeKnowledgeFactBlock_whenPromptIncludedFactExists() {
        var user = users.populateUser("context-assemble-facts@test.local");
        var today = LocalDate.of(2026, 9, 23);
        var now = Instant.parse("2026-09-23T10:00:00Z");
        preferences.preferences(user, "Szeretek röplabdázni.", "Legyél konkrét.", false);
        knowledgeFacts.fact(user, "Balesetveszélyes a bal térde.", "health", 3);
        var result = assembler.assemble(user, today, now, "weight", "FRISS MÉRÉS: 80,2 kg");
        assertThat(result.text()).contains("MEGERŐSÍTETT TÉNYEK", "Balesetveszélyes a bal térde");
    }

    @Test
    void testAssemble_shouldCarryTodaysJournalNote_whenWrittenToday() {
        var user = users.populateUser("context-journal@test.local");
        var today = LocalDate.of(2026, 9, 23);
        journal.createEntry(user, today, "Reggel óta egy falatot sem ettem.", "boop");
        journal.createEntry(user, today.minusDays(1), "Tegnapi bejegyzés.", "boop");

        var result = assembler.assemble(user, today, Instant.parse("2026-09-23T10:00:00Z"), "midday", "");

        assertThat(result.text()).contains("2026-09-23, szerda:\n- Naplóbejegyzés; saját szavaival: „Reggel óta egy falatot sem ettem.”",
                "2026-09-22, kedd:\n- Naplóbejegyzés; saját szavaival: „Tegnapi bejegyzés.”");
    }

    @Test
    void testAssemble_shouldStayNarrow_whenKindIsAdvice() {
        var user = users.populateUser("context-advice@test.local");
        var today = LocalDate.of(2026, 9, 23);
        var now = Instant.parse("2026-09-23T10:00:00Z");
        knowledgeFacts.fact(user, "Balesetveszélyes a bal térde.", "health", 3);
        journal.createEntry(user, today, "Mai gondolat.", "boop");
        messages.createMessage(user, today.minusDays(1), "weight", "Súly", List.of("Súlyos előzmény."),
                now.minusSeconds(86400));
        messages.createMessage(user, today.minusDays(1), "advice", "Tanács", List.of("Korábbi tanács."),
                now.minusSeconds(86400));

        var result = assembler.assemble(user, today, now, "advice", "TÉNYEK:\n- rövid alvás\n");

        assertThat(result.text()).contains("[Regeneráció]", "Korábbi tanács.")
                .doesNotContain("MEGERŐSÍTETT TÉNYEK", "Mai gondolat.", "Súlyos előzmény.", "[Mai üzemanyag]",
                        "[Gyógyszer]");
    }

    @Test
    void testAssemble_shouldCarryOnlyTheHealthLimits_whenKindIsAdvice() {
        var user = users.populateUser("context-advice-health@test.local");
        knowledgeFacts.fact(user, "Laktózérzékeny, tejet nem ihat.", "health", 3);
        knowledgeFacts.fact(user, "Szereti a jazz zenét.", "life", 3);

        var result = assembler.assemble(user, LocalDate.of(2026, 9, 23), Instant.parse("2026-09-23T10:00:00Z"),
                "advice", "TÉNYEK: rövid alvás");

        assertThat(result.text()).contains("[Egészségi korlátok: ehhez igazodjon a tanács; másra ne használd, "
                        + "okot ne vonj le belőlük]\n- Laktózérzékeny, tejet nem ihat.")
                .doesNotContain("jazz", "MEGERŐSÍTETT TÉNYEK");
    }

    @Test
    void testAssemble_shouldKeepTheRecoveryLine_whenTheAdviceIsNotAboutTraining() {
        var user = users.populateUser("context-advice-recovery@test.local");
        var today = LocalDate.of(2026, 9, 23);
        recoveryPeriodPopulator.open(user, io.mrkuhne.mezo.feature.train.entity.PlannedSkipEntity.Reason.ILLNESS,
                today.minusDays(1), io.mrkuhne.mezo.feature.train.entity.RecoveryPeriodEntity.Estimate.UNKNOWN);

        var result = assembler.assemble(user, today, Instant.parse("2026-09-23T10:00:00Z"), "advice",
                "TÉNYEK: rövid alvás");

        assertThat(result.text()).contains("Kímélő mód");
    }
}
