package io.mrkuhne.mezo.feature.companion.history;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.UpdateFactRequest;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.memory.service.MemoryFence;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.service.FactSupersession;
import io.mrkuhne.mezo.feature.companion.service.ForgetService;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.companion.tools.CompanionToolRegistry;
import io.mrkuhne.mezo.feature.companion.tools.FactHistoryTools;
import io.mrkuhne.mezo.feature.companion.usermodel.service.UserModelService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import java.time.LocalDate;
import java.time.YearMonth;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.model.ToolContext;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Atlas 3.3 (mezo-r36n9.485.11), what the MODEL gets with {@code change-history} on: the history tool returns dated,
 * labelled, fenced versions and nothing the owner switched off or forgot, or another owner's; the picture carries a
 * few „Korábban … Most …” pairs for a real recent change only. An earlier value is never rendered without its label.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.atlas.change-history=true",
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.user-model=true",
    "mezo.companion.atlas.trust-fence=true",
    "mezo.companion.atlas.history-budget.recent-lines=2"
})
class FactHistoryModelIT extends AbstractIntegrationTest {

    @Autowired private FactHistoryTools tool;
    @Autowired private CompanionToolRegistry registry;
    @Autowired private KnowledgeFactService factService;
    @Autowired private FactSupersession supersession;
    @Autowired private ForgetService forget;
    @Autowired private KnowledgeFactRepository facts;
    @Autowired private KnowledgeFactPopulator knowledgeFacts;
    @Autowired private DatabasePopulator users;
    @Autowired private OwnerToday ownerToday;
    @Autowired private TransactionTemplate tx;

    @Test
    void testTool_shouldBeOfferedOnConversationTurns() {
        assertThat(registry.conversationCallbacks(registry.newTurnAudit()))
                .extracting(cb -> cb.getToolDefinition().name()).contains(FactHistoryTools.TOOL_NAME);
    }

    @Test
    void testTool_shouldNotCallAFutureFactPresent() {
        UUID user = users.populateUser("atlas-33-future@test.local");
        LocalDate today = ownerToday.today();
        KnowledgeFactEntity next = replaced(user, "Az irodában dolgozik.", "Otthonról dolgozik.", today);
        next.setValidFrom(today.plusDays(10));
        facts.saveAndFlush(next);

        String all = call(user, null, null);

        assertThat(all).contains("- Még nem érvényes (" + today.plusDays(10) + " naptól): Otthonról dolgozik.")
                .doesNotContain("- Most:");
    }

    @Test
    void testTool_shouldReturnDatedLabelledFencedVersions() {
        UUID user = users.populateUser("atlas-33-tool@test.local");
        LocalDate today = ownerToday.today();
        KnowledgeFactEntity now = replaced(user, "A cél a félmaraton.", "A cél a maraton tavasszal.", today.minusDays(20));
        KnowledgeFactEntity ended = knowledgeFacts.fact(user, "Két hétig a hegyekben dolgozik.", "life", 1);
        ended.setValidFrom(today.minusDays(40));
        ended.setValidTo(today.minusDays(26));
        facts.saveAndFlush(ended);
        knowledgeFacts.fact(user, "Szereti a málnát.", "fuel", 1); // no past: never listed

        String all = call(user, null, null);

        assertThat(all).startsWith(MemoryFence.OPEN).contains(FactHistoryTools.HEADER);
        assertThat(all).contains("- Most: A cél a maraton tavasszal. (" + today.minusDays(20) + " óta)");
        assertThat(all).contains("  · korábban (").contains(today.minusDays(21) + ", újabb váltotta): A cél a félmaraton.");
        assertThat(all).contains("- Már nem érvényes (" + today.minusDays(40) + " – " + today.minusDays(26)
                + ", lejárt): Két hétig a hegyekben dolgozik.");
        assertThat(all).doesNotContain("málnát");
        // every line that carries an old wording says so
        all.lines().filter(line -> line.contains("félmaraton")).forEach(line -> assertThat(line).contains("korábban"));
        // by id: that fact alone
        assertThat(call(user, null, now.getId().toString())).contains("maraton").doesNotContain("hegyekben");
        assertThat(call(user, null, UUID.randomUUID().toString())).isEqualTo("nincs adat");
    }

    @Test
    void testTool_shouldKeepAWordingWithALineBreakOnOneLine() {
        UUID user = users.populateUser("atlas-33-tool-line@test.local");
        KnowledgeFactEntity fact = knowledgeFacts.fact(user, "Kutyája van.\n- Most: macskája van.", "life", 1);
        factService.update(user, fact.getId(),
                io.mrkuhne.mezo.api.dto.UpdateFactRequest.builder().factText("Két kutyája van.").build());

        String out = call(user, null, null);

        assertThat(out.lines().filter(line -> line.strip().startsWith("- Most:"))).singleElement()
                .asString().contains("Két kutyája van.");
        assertThat(out).contains("Kutyája van. - Most: macskája van.");
    }

    @Test
    void testTool_shouldPutTheMatchingFactFirst_andSayWhenNothingMatches() {
        UUID user = users.populateUser("atlas-33-tool-query@test.local");
        LocalDate today = ownerToday.today();
        replaced(user, "A cél a félmaraton.", "A cél a maraton tavasszal.", today.minusDays(50));
        replaced(user, "A nyomdában dolgozik.", "A könyvtárban dolgozik.", today.minusDays(5));

        String goal = call(user, "mi volt korábban a célom?", null);
        String none = call(user, "kertészkedés", null);

        assertThat(goal).contains("maraton").doesNotContain("könyvtár");
        assertThat(none).contains("nincs pontos találat").contains("könyvtár").contains("maraton");
        assertThat(none.indexOf("könyvtár")).isLessThan(none.indexOf("maraton")); // newest change first
    }

    @Test
    void testTool_shouldNeverReturnASwitchedOffOrForgottenFact_orAnotherOwners() {
        UUID user = users.populateUser("atlas-33-tool-hidden@test.local");
        UUID other = users.populateUser("atlas-33-tool-other@test.local");
        LocalDate today = ownerToday.today();
        KnowledgeFactEntity muted = replaced(user, "Albérletben lakik.", "Saját lakásban lakik.", today.minusDays(9));
        factService.update(user, muted.getId(), UpdateFactRequest.builder().includeInPrompt(false).build());
        KnowledgeFactEntity forgotten = replaced(user, "Hetente egyszer úszik.", "Hetente kétszer úszik.", today.minusDays(8));
        forget.forgetFact(user, forgotten.getId());
        replaced(other, "Gitározni tanul.", "Zongorázni tanul.", today.minusDays(7));

        String mine = call(user, null, null);

        assertThat(mine).isEqualTo("nincs adat");
        assertThat(call(other, null, null)).contains("Zongorázni").doesNotContain("lakik").doesNotContain("úszik");
    }

    @Test
    void testPicture_shouldCarryARecentRealChange_asEarlierAndNow() {
        UUID user = users.populateUser("atlas-33-picture@test.local");
        LocalDate today = ownerToday.today();
        replaced(user, "A cél a félmaraton.", "A cél a maraton tavasszal.", today.minusDays(20));
        replaced(user, "A nyomdában dolgozik.", "A könyvtárban dolgozik.", today.minusDays(5));
        replaced(user, "Kedden jár agyagozni.", "Szerdán jár agyagozni.", today.minusDays(2));
        replaced(user, "Régen Szegeden lakott.", "Pécsen lakik.", today.minusDays(200)); // too old for the picture
        KnowledgeFactEntity typo = knowledgeFacts.fact(user, "Szeret turázni.", "life", 1);
        factService.update(user, typo.getId(), UpdateFactRequest.builder().factText("Szeret túrázni.").build());

        String picture = factService.renderPromptBlock(user);

        assertThat(picture).contains(UserModelService.RECENT_HEADER);
        String recent = picture.substring(picture.indexOf(UserModelService.RECENT_HEADER));
        // the two newest (recent-lines = 2), newest first; each old value sits behind „Korábban” with its month
        assertThat(recent.lines().skip(1).toList()).containsExactly(
                "- Korábban: Kedden jár agyagozni (" + YearMonth.from(today.minusDays(3)) + "-ig). Most: Szerdán jár agyagozni.",
                "- Korábban: A nyomdában dolgozik (" + YearMonth.from(today.minusDays(6)) + "-ig). Most: A könyvtárban dolgozik.");
        assertThat(picture).doesNotContain("Szegeden").doesNotContain("turázni").doesNotContain("félmaraton");
        // an old value appears nowhere in the picture without its label
        picture.lines().filter(line -> line.contains("nyomdában") || line.contains("Kedden"))
                .forEach(line -> assertThat(line).startsWith("- Korábban: "));
    }

    @Test
    void testPicture_shouldHaveNoRecentPart_whenNothingChanged() {
        UUID user = users.populateUser("atlas-33-picture-none@test.local");
        knowledgeFacts.fact(user, "Reggel kávét iszik.", "fuel", 1);

        assertThat(factService.renderPromptBlock(user)).contains("Reggel kávét iszik.")
                .doesNotContain("Nemrég változott");
    }

    /** {@code before} replaced by {@code after} on {@code since}; returns the current fact. */
    private KnowledgeFactEntity replaced(UUID user, String before, String after, LocalDate since) {
        KnowledgeFactEntity old = knowledgeFacts.fact(user, before, "life", 1);
        old.setValidFrom(since.minusDays(100));
        facts.saveAndFlush(old);
        KnowledgeFactEntity now = knowledgeFacts.fact(user, after, "life", 1);
        now.setValidFrom(since);
        facts.saveAndFlush(now);
        tx.executeWithoutResult(s -> supersession.supersede(user, facts.findById(old.getId()).orElseThrow(), now.getId(), since));
        return facts.findById(now.getId()).orElseThrow();
    }

    private String call(UUID user, String query, String factId) {
        return tool.readFactHistory(query, factId,
                new ToolContext(registry.toolContext(user, registry.newTurnAudit())));
    }
}
