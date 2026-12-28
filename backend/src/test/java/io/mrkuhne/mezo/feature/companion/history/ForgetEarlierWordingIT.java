package io.mrkuhne.mezo.feature.companion.history;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.awaitility.Awaitility.await;

import io.mrkuhne.mezo.api.dto.UpdateFactRequest;
import io.mrkuhne.mezo.feature.companion.entity.AiConversationEntity;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.companion.service.FactSupersession;
import io.mrkuhne.mezo.feature.companion.service.ForgetService;
import io.mrkuhne.mezo.feature.companion.service.ForgetVetoVectors;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.companion.service.history.FactHistoryService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.AiConversationPopulator;
import io.mrkuhne.mezo.support.populator.AiMessagePopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import io.mrkuhne.mezo.support.populator.LearnedFactPopulator;
import io.mrkuhne.mezo.support.populator.PatternPopulator;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.Duration;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Atlas 3.3 residual (mezo-r36n9.485.32): one earlier wording is forgotten on its own. It leaves every place it was kept
 * (revision, replaced row, proposals, the chat turns); the living fact, its present wording and its other earlier
 * versions stay, and the living fact is never taken for a restatement of what was forgotten. Invented examples only.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.atlas.change-history=true",
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.forget-v2=true"
})
class ForgetEarlierWordingIT extends AbstractIntegrationTest {

    @Autowired private ForgetService forget;
    @Autowired private ForgetVetoVectors vetoVectors;
    @Autowired private KnowledgeFactService factService;
    @Autowired private FactHistoryService history;
    @Autowired private FactSupersession supersession;
    @Autowired private KnowledgeFactRepository facts;
    @Autowired private LearnedFactRepository learned;
    @Autowired private AiMessageRepository messageRepository;
    @Autowired private KnowledgeFactPopulator knowledgeFacts;
    @Autowired private LearnedFactPopulator candidates;
    @Autowired private PatternPopulator patterns;
    @Autowired private PatternRepository patternRepository;
    @Autowired private AiConversationPopulator conversations;
    @Autowired private AiMessagePopulator messages;
    @Autowired private DatabasePopulator users;
    @Autowired private OwnerToday ownerToday;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private TransactionTemplate tx;
    @Autowired private io.mrkuhne.mezo.support.populator.AppNotificationPopulator notifications;

    @Test
    void testForget_shouldRemoveOnlyThatRewrite_andKeepTheFactAndItsOtherVersions() {
        UUID user = users.populateUser("atlas-3332-edit@test.local");
        KnowledgeFactEntity fact = knowledgeFacts.fact(user, "Napi négy teát iszik.", "fuel", 2);
        edit(user, fact, "Napi három teát iszik.");
        edit(user, fact, "Napi két teát iszik.");

        forget.forgetEarlierWording(user, fact.getId(), "Napi három teát iszik.");

        assertThat(earlier(user, fact.getId())).containsExactly("Napi négy teát iszik.");
        KnowledgeFactEntity living = facts.findById(fact.getId()).orElseThrow();
        assertThat(living.getFactText()).isEqualTo("Napi két teát iszik.");
        assertThat(living.isDeleted()).isFalse();
        assertThat(living.isIncludeInPrompt()).isTrue();
        assertThat(jdbc.queryForObject("select count(*) from knowledge_fact_revision where fact_id = ? and text_before = ?",
                Integer.class, fact.getId(), "Napi három teát iszik.")).isZero();
    }

    /** mezo-r36n9.485.33: the bell's messages quoting the forgotten wording go; those about the present one stay. */
    @Test
    void testForget_shouldRemoveTheNotificationsWithThatWording_andKeepTheLivingFactsOwn() {
        UUID user = users.populateUser("atlas53-bell-wording@test.local");
        KnowledgeFactEntity fact = knowledgeFacts.fact(user, "Napi három teát iszik.", "fuel", 2);
        edit(user, fact, "Napi két teát iszik.");
        notifications.quoting(user, "fact_reinforced", "Napi három teát iszik.", fact.getId());
        UUID present = notifications.quoting(user, "fact_reinforced", "Napi két teát iszik.", fact.getId()).getId();

        forget.forgetEarlierWording(user, fact.getId(), "Napi három teát iszik.");

        assertThat(jdbc.queryForList("select id from app_notification where created_by = ?", UUID.class, user))
                .containsExactly(present);
    }

    /** The exact-text rule: the present wording is nearly the forgotten one, so no veto vector may exist. */
    @Test
    void testForget_shouldNotMakeTheLivingFactAParaphraseOfTheForgottenOne() {
        UUID user = users.populateUser("atlas-3332-near@test.local");
        KnowledgeFactEntity fact = knowledgeFacts.fact(user, "Napi három teát iszik.", "fuel", 2);
        edit(user, fact, "Napi két teát iszik.");

        forget.forgetEarlierWording(user, fact.getId(), "Napi három teát iszik.");

        // the propagation has run once its job is recorded; the veto row stands without a vector
        await().during(Duration.ofSeconds(2)).atMost(Duration.ofSeconds(10)).untilAsserted(() ->
                assertThat(jdbc.queryForList("select embedding is null from memory_forget_veto where created_by = ?"
                        + " and domain = 'fact_text'", Boolean.class, user)).containsExactly(true));
        assertThat(vetoVectors.check(user, "Napi két teát iszik.")).isEqualTo(ForgetVetoVectors.Check.CLEAR);
    }

    @Test
    void testForgetAReplacedFact_shouldKeepWhatItHadReplaced_asVersionsOfTheLivingFact() {
        UUID user = users.populateUser("atlas-3332-chain@test.local");
        LocalDate today = ownerToday.today();
        KnowledgeFactEntity first = fact(user, "A cél a tízkilométeres futás.", today.minusDays(200));
        KnowledgeFactEntity second = fact(user, "A cél a félmaratonn.", today.minusDays(90));
        KnowledgeFactEntity third = fact(user, "A cél a maratonn.", today.minusDays(20));
        edit(user, second, "A cél a félmaraton.");
        replace(user, first, second, today.minusDays(90));
        replace(user, second, third, today.minusDays(20));
        edit(user, third, "A cél a maraton.");
        assertThat(earlier(user, third.getId())).containsExactlyInAnyOrder("A cél a maratonn.", "A cél a félmaraton.",
                "A cél a félmaratonn.", "A cél a tízkilométeres futás.");

        forget.forgetEarlierWording(user, third.getId(), "A cél a félmaraton.");

        assertThat(earlier(user, third.getId())).containsExactlyInAnyOrder("A cél a maratonn.", "A cél a félmaratonn.",
                "A cél a tízkilométeres futás.");
        assertThat(deleted("knowledge_fact", second.getId())).isTrue();
        KnowledgeFactEntity oldest = facts.findById(first.getId()).orElseThrow();
        assertThat(oldest.getSupersededBy()).isEqualTo(third.getId());
        assertThat(oldest.getMutedReason()).isEqualTo(KnowledgeFactEntity.MUTED_SUPERSEDED); // never back as a fact of its own
        assertThat(history.pasts(user)).extracting(p -> p.fact().getId()).containsExactly(third.getId());
        // the taken-over revision does not stretch the living fact's own first wording back in time
        assertThat(history.historyOf(user, facts.findById(third.getId()).orElseThrow()).earlier())
                .filteredOn(v -> v.text().equals("A cél a maratonn.")).singleElement()
                .satisfies(v -> assertThat(v.from()).isNotNull());
    }

    @Test
    void testForget_shouldPurgeItsProposals_andBlockTheTurnsThatQuotedIt_butNoOther() {
        UUID user = users.populateUser("atlas-3332-turns@test.local");
        AiConversationEntity conversation = conversations.conversation(user);
        UUID taught = messages.message(conversation, AiMessageEntity.ROLE_USER, "Napi három teát iszom.").getId();
        UUID corrected = messages.message(conversation, AiMessageEntity.ROLE_USER, "Nem hármat, kettőt iszom.").getId();
        UUID bystander = messages.message(conversation, AiMessageEntity.ROLE_USER, "Szeretek úszni.").getId();
        KnowledgeFactEntity fact = knowledgeFacts.fact(user, "Napi három teát iszik.", "fuel", 1);
        LearnedFactEntity original = candidates.candidate(user, "Napi három teát iszik.", "fuel", taught);
        decided(original, fact, null);
        LearnedFactEntity correction = candidates.candidate(user, "Napi két teát iszik.", "fuel", corrected);
        decided(correction, fact, "Napi három teát iszik.");
        LearnedFactEntity other = candidates.candidate(user, "Szeret úszni.", "life", bystander);
        edit(user, fact, "Napi két teát iszik.");

        forget.forgetEarlierWording(user, fact.getId(), "Napi három teát iszik.");

        assertThat(deleted("learned_fact", original.getId())).isTrue();
        assertThat(deleted("learned_fact", correction.getId())).as("it taught the living wording").isFalse();
        assertThat(learned.findById(correction.getId()).orElseThrow().getPreviousText()).isNull();
        assertThat(deleted("learned_fact", other.getId())).isFalse();
        assertThat(messageRepository.findById(taught).orElseThrow().isExtractionBlocked()).isTrue();
        assertThat(messageRepository.findById(corrected).orElseThrow().isExtractionBlocked()).isTrue();
        assertThat(messageRepository.findById(bystander).orElseThrow().isExtractionBlocked()).isFalse();
    }

    /** The observation behind a rewritten fact still says the old sentence: it goes quiet, the living fact stays. */
    @Test
    void testForget_shouldRetireTheObservationThatStillSaysIt_andKeepItsLivingFact() {
        UUID user = users.populateUser("atlas-3332-pattern@test.local");
        KnowledgeFactEntity fact = knowledgeFacts.fact(user, "Kávé után rosszabbul alszik.", "health", 2);
        PatternEntity pattern = patterns.reflectionNoPlan(user, PatternEntity.STATUS_CONFIRMED);
        pattern.setTitle("Kávé után rosszabbul alszik.");
        pattern.setPromotedFactId(fact.getId());
        patterns.save(pattern);
        edit(user, fact, "Délutáni kávé után rosszabbul alszik.");

        forget.forgetEarlierWording(user, fact.getId(), "Kávé után rosszabbul alszik.");

        assertThat(patternRepository.findById(pattern.getId()).orElseThrow().isForgotten()).isTrue();
        assertThat(factService.list(user)).singleElement().satisfies(f -> {
            assertThat(f.getFactText()).isEqualTo("Délutáni kávé után rosszabbul alszik.");
            assertThat(f.getPatternTitle()).isNull();
        });
    }

    /** An observation that says something else than the forgotten wording is none of this forget's business. */
    @Test
    void testForget_shouldLeaveAnObservationThatSaysSomethingElse() {
        UUID user = users.populateUser("atlas-3332-pattern-other@test.local");
        KnowledgeFactEntity fact = knowledgeFacts.fact(user, "Este kocog.", "train", 2);
        PatternEntity pattern = patterns.reflectionNoPlan(user, PatternEntity.STATUS_CONFIRMED);
        pattern.setPromotedFactId(fact.getId());
        patterns.save(pattern);
        edit(user, fact, "Reggel kocog.");

        forget.forgetEarlierWording(user, fact.getId(), "Este kocog.");

        assertThat(patternRepository.findById(pattern.getId()).orElseThrow().isForgotten()).isFalse();
    }

    /** „Már nem X, hanem Y": the turn that replaced the fact quoted the old sentence. */
    @Test
    void testForget_shouldBlockTheTurnThatReplacedTheFact() {
        UUID user = users.populateUser("atlas-3332-supersede@test.local");
        UUID turn = messages.message(conversations.conversation(user), AiMessageEntity.ROLE_USER,
                "Már nem a félmaraton a cél, hanem a maraton.").getId();
        LocalDate today = ownerToday.today();
        KnowledgeFactEntity old = fact(user, "A cél a félmaraton.", today.minusDays(90));
        KnowledgeFactEntity living = fact(user, "A cél a maraton.", today.minusDays(20));
        replace(user, old, living, today.minusDays(20));
        LearnedFactEntity proposal = candidates.candidate(user, "A cél a maraton.", "train", turn);
        proposal.setDecision("SUPERSEDE");
        proposal.setReplacesFactId(old.getId());
        decided(proposal, living, null);

        forget.forgetEarlierWording(user, living.getId(), "A cél a félmaraton.");

        assertThat(messageRepository.findById(turn).orElseThrow().isExtractionBlocked()).isTrue();
        assertThat(deleted("learned_fact", proposal.getId())).as("it taught the living fact").isFalse();
        assertThat(facts.findById(living.getId()).orElseThrow().isIncludeInPrompt()).isTrue();
    }

    /** Two merged-away rows with the same wording go together; a third one stays; another owner's twin is untouched. */
    @Test
    void testForget_shouldTakeEveryRowWithThatWording_ofThisOwnerOnly() {
        UUID user = users.populateUser("atlas-3332-merged@test.local");
        UUID other = users.populateUser("atlas-3332-merged-other@test.local");
        KnowledgeFactEntity living = knowledgeFacts.fact(user, "Hetente háromszor edz.", "train", 3);
        KnowledgeFactEntity one = merged(user, "Hetente kétszer edz.", living);
        KnowledgeFactEntity two = merged(user, "Hetente kétszer edz.", living);
        KnowledgeFactEntity kept = merged(user, "Hetente egyszer edz.", living);
        KnowledgeFactEntity theirs = knowledgeFacts.fact(other, "Hetente kétszer edz.", "train", 1);

        forget.forgetEarlierWording(user, living.getId(), "Hetente kétszer edz.");

        assertThat(deleted("knowledge_fact", one.getId())).isTrue();
        assertThat(deleted("knowledge_fact", two.getId())).isTrue();
        assertThat(deleted("knowledge_fact", kept.getId())).isFalse();
        assertThat(deleted("knowledge_fact", theirs.getId())).isFalse();
        assertThat(earlier(user, living.getId())).containsExactly("Hetente egyszer edz.");
    }

    @Test
    void testForget_shouldRefuseAnotherOwnersFact_andAWordingItNeverHad() {
        UUID mine = users.populateUser("atlas-3332-mine@test.local");
        UUID theirs = users.populateUser("atlas-3332-theirs@test.local");
        KnowledgeFactEntity fact = knowledgeFacts.fact(theirs, "Reggel kocog.", "train", 1);
        edit(theirs, fact, "Este kocog.");

        assertThatThrownBy(() -> forget.forgetEarlierWording(mine, fact.getId(), "Reggel kocog."))
                .isInstanceOf(SystemRuntimeErrorException.class);
        assertThatThrownBy(() -> forget.forgetEarlierWording(theirs, fact.getId(), "Este kocog."))
                .isInstanceOf(SystemRuntimeErrorException.class);
        assertThat(earlier(theirs, fact.getId())).containsExactly("Reggel kocog.");
        assertThat(jdbc.queryForObject("select count(*) from memory_forget_veto where created_by in (?, ?)", Integer.class,
                mine, theirs)).isZero();
    }

    // ---- helpers

    private List<String> earlier(UUID user, UUID factId) {
        return history.historyOf(user, facts.findById(factId).orElseThrow()).earlier().stream()
                .map(FactHistoryService.Version::text).toList();
    }

    private KnowledgeFactEntity merged(UUID user, String text, KnowledgeFactEntity survivor) {
        KnowledgeFactEntity row = knowledgeFacts.fact(user, text, "train", 1);
        row.mute(KnowledgeFactEntity.MUTED_MERGED, java.time.Instant.now());
        row.setSupersededBy(survivor.getId());
        return facts.saveAndFlush(row);
    }

    private void edit(UUID user, KnowledgeFactEntity fact, String text) {
        factService.update(user, fact.getId(), UpdateFactRequest.builder().factText(text).build());
    }

    private KnowledgeFactEntity fact(UUID user, String text, LocalDate from) {
        KnowledgeFactEntity fact = knowledgeFacts.fact(user, text, "train", 1);
        fact.setValidFrom(from);
        return facts.saveAndFlush(fact);
    }

    private void replace(UUID user, KnowledgeFactEntity old, KnowledgeFactEntity successor, LocalDate from) {
        tx.executeWithoutResult(s -> supersession.supersede(user, facts.findById(old.getId()).orElseThrow(),
                successor.getId(), from));
    }

    /** An accepted proposal of {@code fact}; {@code previousText} set makes it the correction that rewrote it. */
    private void decided(LearnedFactEntity candidate, KnowledgeFactEntity fact, String previousText) {
        candidate.setUserDecision("accept");
        if (previousText == null) {
            candidate.setPromotedFactId(fact.getId());
        } else {
            candidate.setDecision("CORRECT");
            candidate.setTargetFactId(fact.getId());
            candidate.setPreviousText(previousText);
        }
        learned.saveAndFlush(candidate);
    }

    private boolean deleted(String table, UUID id) {
        return Boolean.TRUE.equals(jdbc.queryForObject("select is_deleted from " + table + " where id = ?", Boolean.class, id));
    }
}
