package io.mrkuhne.mezo.feature.companion.reflection;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.PatternEventEntity;
import io.mrkuhne.mezo.feature.companion.llm.FakeCompanionLlm;
import io.mrkuhne.mezo.feature.companion.reflection.service.HypothesisCardWordingService;
import io.mrkuhne.mezo.feature.companion.repository.PatternEventRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.populator.PatternEventPopulator;
import io.mrkuhne.mezo.support.populator.PatternPopulator;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;

/**
 * mezo-r36n9 (owner 2026-12-31): the nightly step that rewords label-titled hypothesis cards. The
 * fake answers from a {@code [fake-wording:{…}]} sentinel in the card text; without one it answers
 * nothing, which must leave the row alone.
 */
@ActiveProfiles("companion-fake")
class HypothesisCardWordingServiceIT extends AbstractIntegrationTest {

    private static final String LABEL = "Időkeret és tervezett edzésintenzitás";
    private static final String REWORDED = """
            [fake-wording:{"aboutPerson":true,"title":"Ha több időd van edzeni, keményebb edzést tervezel",\
            "mechanism":"A hosszabb edzésablakos napokon keményebb edzést írtál be."}]""";
    private static final String ABOUT_THE_SYSTEM = """
            [fake-wording:{"aboutPerson":false,"title":"A kész szokások száma nálad minden nap ugyanannyi.",\
            "mechanism":"Az egyik szokást a rendszer pipálja ki."}]""";

    @Autowired private HypothesisCardWordingService wording;
    @Autowired private PatternRepository patterns;
    @Autowired private PatternEventRepository events;
    @Autowired private PatternPopulator patternPopulator;
    @Autowired private PatternEventPopulator eventPopulator;
    @Autowired private UserPopulator users;
    @Autowired private io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator facts;
    @Autowired private FakeCompanionLlm fakeLlm;

    private PatternEntity card(UUID owner, String status, String title, String mechanism) {
        PatternEntity row = patternPopulator.reflectionNoPlan(owner, status);
        row.setTitle(title);
        row.setMechanism(mechanism);
        return patternPopulator.save(row);
    }

    /** The step's own calls. The fake's total call count is shared with background callers. */
    private long wordingCalls() {
        return fakeLlm.systemPrompts().stream()
                .filter(prompt -> prompt.startsWith(HypothesisCardWordingService.WORDING_MARKER)).count();
    }

    private PatternEntity reloaded(PatternEntity row) {
        return patterns.findById(row.getId()).orElseThrow();
    }

    @Test
    void testReword_shouldSayTheHypothesisAsASentence_whenTheTitleIsALabel() {
        UUID owner = users.createUser().getId();
        PatternEntity row = card(owner, PatternEntity.STATUS_PROPOSED, LABEL, "Ha több időd van… " + REWORDED);
        String key = row.getPairKey();

        assertThat(wording.reword(owner)).isEqualTo(1);

        PatternEntity after = reloaded(row);
        // the model left the period off: the stored title still ends like a sentence
        assertThat(after.getTitle()).isEqualTo("Ha több időd van edzeni, keményebb edzést tervezel.");
        assertThat(after.getMechanism()).isEqualTo("A hosszabb edzésablakos napokon keményebb edzést írtál be.");
        assertThat(after.getStatus()).isEqualTo(PatternEntity.STATUS_PROPOSED);
        assertThat(after.getPairKey()).isEqualTo(key);
        assertThat(events.findByCreatedByAndPatternIdAndDeletedFalseOrderByOccurredAtAsc(owner, row.getId())).isEmpty();
    }

    @Test
    void testReword_shouldBeDone_whenRunASecondTime() {
        UUID owner = users.createUser().getId();
        card(owner, PatternEntity.STATUS_PROPOSED, LABEL, "Elmélet. " + REWORDED);
        wording.reword(owner);
        long before = wordingCalls();

        assertThat(wording.reword(owner)).isZero();
        assertThat(wordingCalls()).isEqualTo(before);
    }

    @Test
    void testReword_shouldHandTheModelWhatTheDailyCardAsked_whenAnObservationExists() {
        UUID owner = users.createUser().getId();
        PatternEntity row = card(owner, PatternEntity.STATUS_PROPOSED, LABEL, "Elmélet. " + REWORDED);
        eventPopulator.observation(owner, row.getId(), "Kedden több időd volt edzeni.\n\nÍgy van?",
                List.of(), true, Instant.now());
        int before = fakeLlm.userMessages().size();

        wording.reword(owner);

        List<String> all = fakeLlm.userMessages();
        assertThat(all.subList(before, all.size())).anySatisfy(message -> assertThat(message)
                .contains("CÍM: " + LABEL)
                .contains("MEGFIGYELÉS ÉS KÉRDÉS: Kedden több időd volt edzeni."));
        List<String> prompts = fakeLlm.systemPrompts();
        assertThat(prompts.subList(before, prompts.size())).anySatisfy(prompt -> assertThat(prompt)
                .startsWith(HypothesisCardWordingService.WORDING_MARKER)
                .contains("EGYETLEN teljes állító mondat")
                .contains("ne találj ki ilyet")
                .doesNotContain("{{NÉV}}"));
    }

    @Test
    void testReword_shouldRetireTheCard_whenItIsAboutTheSystemAndUnanswered() {
        UUID owner = users.createUser().getId();
        PatternEntity row = card(owner, PatternEntity.STATUS_PROPOSED, "Állandó egy kész szokás",
                "Ha a napi kész szokások száma… " + ABOUT_THE_SYSTEM);

        assertThat(wording.reword(owner)).isEqualTo(1);

        PatternEntity after = reloaded(row);
        assertThat(after.getStatus()).isEqualTo(PatternEntity.STATUS_TRIVIAL);
        assertThat(after.getTitle()).isEqualTo("Állandó egy kész szokás");
        assertThat(events.findByCreatedByAndPatternIdAndDeletedFalseOrderByOccurredAtAsc(owner, row.getId()))
                .singleElement().satisfies(e -> assertThat(e.getKind()).isEqualTo(PatternEventEntity.KIND_TRIVIAL));
    }

    @Test
    void testReword_shouldRetireTheCard_whenOnlyTheEngineMovedItToMonitoring() {
        UUID owner = users.createUser().getId();
        // the nightly evaluation turns a row monitoring on its first hit: that is not his answer
        PatternEntity row = card(owner, PatternEntity.STATUS_MONITORING, "Állandó egy kész szokás",
                "Ha a napi kész szokások száma… " + ABOUT_THE_SYSTEM);

        assertThat(wording.reword(owner)).isEqualTo(1);

        assertThat(reloaded(row).getStatus()).isEqualTo(PatternEntity.STATUS_TRIVIAL);
    }

    @Test
    void testReword_shouldOnlyRewordIt_whenHeAnsweredACardAboutTheSystem() {
        UUID owner = users.createUser().getId();
        PatternEntity row = card(owner, PatternEntity.STATUS_MONITORING, "Állandó egy kész szokás",
                "Ha a napi kész szokások száma… " + ABOUT_THE_SYSTEM);
        eventPopulator.userReply(owner, row.getId(), "chip", "watch", null);

        assertThat(wording.reword(owner)).isEqualTo(1);

        PatternEntity after = reloaded(row);
        assertThat(after.getStatus()).isEqualTo(PatternEntity.STATUS_MONITORING);
        assertThat(after.getTitle()).isEqualTo("A kész szokások száma nálad minden nap ugyanannyi.");
    }

    @Test
    void testReword_shouldCloseTheLabelAndNotAskAgain_whenTheModelDeclinesAnAnsweredCard() {
        UUID owner = users.createUser().getId();
        PatternEntity row = card(owner, PatternEntity.STATUS_PROPOSED, "Állandó egy kész szokás",
                "Elmélet. [fake-wording:{\"aboutPerson\":false}]");
        eventPopulator.userReply(owner, row.getId(), "chip", "reject", null);

        assertThat(wording.reword(owner)).isEqualTo(1);

        PatternEntity after = reloaded(row);
        assertThat(after.getStatus()).isEqualTo(PatternEntity.STATUS_PROPOSED);
        assertThat(after.getTitle()).isEqualTo("Állandó egy kész szokás.");
        long before = wordingCalls();
        assertThat(wording.reword(owner)).isZero();
        assertThat(wordingCalls()).isEqualTo(before);
    }

    @Test
    void testReword_shouldLeaveTheRowAlone_whenTheModelGivesNoAnswer() {
        UUID owner = users.createUser().getId();
        PatternEntity row = card(owner, PatternEntity.STATUS_PROPOSED, LABEL, "Elmélet, válasz nélkül.");

        assertThat(wording.reword(owner)).isZero();

        assertThat(reloaded(row).getTitle()).isEqualTo(LABEL);
        assertThat(reloaded(row).getMechanism()).isEqualTo("Elmélet, válasz nélkül.");
    }

    @Test
    void testReword_shouldNotAskTheModel_whenNoCardIsALabelFromTheHypothesisLoop() {
        UUID owner = users.createUser().getId();
        // already a sentence
        card(owner, PatternEntity.STATUS_PROPOSED, "Hosszú munkanap után később fekszel le.", "Elmélet. " + REWORDED);
        // answered by him: his words stand as he read them
        card(owner, PatternEntity.STATUS_CONFIRMED, LABEL, "Elmélet. " + REWORDED);
        // a quick notice takes its title from the sentence the model wrote for him
        PatternEntity notice = card(owner, PatternEntity.STATUS_PROPOSED, "Rövid észrevétel", "Elmélet. " + REWORDED);
        notice.setOrigin(PatternEntity.ORIGIN_QUICK_NOTICE);
        patternPopulator.save(notice);
        // a card that already minted a fact: the fact carries the title as its text
        PatternEntity minted = card(owner, PatternEntity.STATUS_MONITORING, LABEL, "Elmélet. " + REWORDED);
        minted.setPromotedFactId(facts.fact(owner, "Több idővel keményebb edzést tervez.", "train", 1).getId());
        patternPopulator.save(minted);
        // a statistical pattern is worded by code
        PatternEntity statistical = patternPopulator.statistical(owner);
        statistical.setTitle("Alvás és edzés");
        patternPopulator.save(statistical);
        long before = wordingCalls();

        assertThat(wording.reword(owner)).isZero();

        assertThat(wordingCalls()).isEqualTo(before);
        assertThat(reloaded(notice).getTitle()).isEqualTo("Rövid észrevétel");
        assertThat(reloaded(minted).getTitle()).isEqualTo(LABEL);
        assertThat(reloaded(statistical).getTitle()).isEqualTo("Alvás és edzés");
    }

    @Test
    void testReword_shouldNotTouchAnotherUsersCard_whenRunForOneUser() {
        UUID owner = users.createUser().getId();
        UUID other = users.createUser().getId();
        PatternEntity foreign = card(other, PatternEntity.STATUS_PROPOSED, LABEL, "Elmélet. " + REWORDED);

        assertThat(wording.reword(owner)).isZero();

        assertThat(reloaded(foreign).getTitle()).isEqualTo(LABEL);
    }
}
