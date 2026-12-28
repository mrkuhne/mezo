package io.mrkuhne.mezo.feature.companion.usermodel.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.service.FactSupersession;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactService;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModel;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModel.Line;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModel.Placement;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModel.SourceRef;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.CompanionPreferencesPopulator;
import io.mrkuhne.mezo.support.populator.KnowledgeFactPopulator;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;

/**
 * Atlas 3.1 (mezo-r36n9.485.9): with {@code user-model} on, the fact block every channel asks for is the compact
 * picture — what he said, what is going on now, the strongest observations — and a paused, forgotten, replaced or
 * ended fact is in no projection. Invented examples only.
 */
@ActiveProfiles("companion-fake")
@TestPropertySource(properties = {
    "mezo.companion.atlas.current-rule=true",
    "mezo.companion.atlas.user-model=true"
})
class UserModelIT extends AbstractIntegrationTest {

    @Autowired private UserModelService userModel;
    @Autowired private KnowledgeFactService facts;
    @Autowired private KnowledgeFactRepository factRepository;
    @Autowired private KnowledgeFactPopulator factPopulator;
    @Autowired private CompanionPreferencesPopulator preferences;
    @Autowired private FactSupersession supersession;
    @Autowired private DatabasePopulator users;
    @Autowired private OwnerToday ownerToday;

    private KnowledgeFactEntity said(UUID user, String text, String category) {
        return factPopulator.fact(user, text, category, 0, true, KnowledgeFactEntity.SOURCE_CHAT);
    }

    private KnowledgeFactEntity observed(UUID user, String text, String category, int reinforcement) {
        return factPopulator.fact(user, text, category, reinforcement, true, KnowledgeFactEntity.SOURCE_PATTERN);
    }

    @Test
    void testRenderPromptBlock_shouldBeTheCompactPicture() {
        UUID user = users.populateUser("um-compact@example.com");
        said(user, "Hetente háromszor edz, hétfőn, szerdán és pénteken.", "train");
        observed(user, "Kevés alvás után délután több édességet kíván.", "health", 3);

        String block = facts.renderPromptBlock(user);

        assertThat(block).contains("KÉP ", "[Amit elmondott", "- (edzés) Hetente háromszor edz, hétfőn, szerdán és pénteken.",
                "[Megfigyelések", "- (egészség) Kevés alvás után délután több édességet kíván.");
        assertThat(block).doesNotContain("MEGERŐSÍTETT TÉNYEK");
        assertThat(block.indexOf("[Amit elmondott")).isLessThan(block.indexOf("[Megfigyelések"));
        assertThat(facts.renderPromptBlock(user)).isEqualTo(block);
        assertThat(facts.turnPicture(user, "Szia!")).isNotNull();
    }

    @Test
    void testPicture_shouldNotCarryPausedForgottenReplacedOrEndedFacts_norAnotherUsers() {
        UUID user = users.populateUser("um-visible@example.com");
        UUID other = users.populateUser("um-other@example.com");
        KnowledgeFactEntity kept = said(user, "Reggel edz, munka előtt.", "train");
        factPopulator.fact(user, "Szüneteltetett: a futópadot unja.", "train", 0, false, KnowledgeFactEntity.SOURCE_CHAT);
        KnowledgeFactEntity forgotten = said(user, "Elfelejtett: szombaton úszni jár.", "train");
        forgotten.setDeleted(true);
        factRepository.saveAndFlush(forgotten);
        KnowledgeFactEntity old = said(user, "Leváltott: hetente kétszer edz.", "train");
        supersession.supersede(user, old, kept.getId(), ownerToday.today());
        KnowledgeFactEntity ended = said(user, "Lejárt: novemberben Lisszabonból dolgozik.", "life");
        ended.setValidTo(ownerToday.today().minusDays(1));
        factRepository.saveAndFlush(ended);
        said(other, "Másé: vegetáriánus.", "fuel");

        UserModel model = userModel.of(user);
        String everything = facts.renderPromptBlock(user) + userModel.detailBlock(user, "Mit edzek ma, és mit egyek?");

        assertThat(model.lines()).extracting(Line::factId).filteredOn(id -> id != null).containsExactly(kept.getId());
        assertThat(everything).contains("Reggel edz, munka előtt.")
                .doesNotContain("Szüneteltetett", "Elfelejtett", "Leváltott", "Lejárt", "Másé");
        assertThat(userModel.recallableFactIds(user, "Mit edzek ma?")).isEmpty();
        assertThat(facts.promptFacts(user, "Szia!", java.util.Set.of())).extracting(KnowledgeFactEntity::getId).containsExactly(kept.getId());
    }

    @Test
    void testPicture_shouldListAStateWithAFutureEndUnderNow() {
        UUID user = users.populateUser("um-now@example.com");
        KnowledgeFactEntity trip = said(user, "Két hétig Lisszabonból dolgozik.", "life");
        trip.setValidTo(ownerToday.today().plusDays(10));
        factRepository.saveAndFlush(trip);
        said(user, "Korán kel, hétköznap 6:15-kor.", "life");

        String block = facts.renderPromptBlock(user);

        assertThat(block).contains("[Most zajlik");
        assertThat(block.indexOf("Két hétig Lisszabonból dolgozik.")).isBetween(block.indexOf("[Most zajlik"),
                block.indexOf("[Amit elmondott"));
    }

    @Test
    void testDetailAndRecall_shouldReachTheObservationsThatDidNotFit() {
        UUID user = users.populateUser("um-reserve@example.com");
        said(user, "Hetente háromszor edz.", "train");
        List<KnowledgeFactEntity> strong = new ArrayList<>();
        for (int i = 0; i < 12; i++) {
            strong.add(observed(user, "Erős megfigyelés a " + i + ". egészségmintáról, jól elkülönülő szöveggel.", "health", 5));
        }
        KnowledgeFactEntity weakTrain = observed(user, "Gyenge megfigyelés: guggolás után két nappal fáradtabb.", "train", 0);
        KnowledgeFactEntity weakFuel = observed(user, "Gyenge megfigyelés: hétvégén kevesebb fehérjét eszik.", "fuel", 0);

        String compact = facts.renderPromptBlock(user);
        String detail = userModel.detailBlock(user, "Milyen edzés legyen holnap?");

        assertThat(compact).contains("Hetente háromszor edz.", "Erős megfigyelés a 0.").doesNotContain("Gyenge megfigyelés");
        assertThat(detail).contains("[Kép róla", "guggolás után két nappal fáradtabb").doesNotContain("kevesebb fehérjét");
        assertThat(userModel.detailBlock(user, "Szia, mi újság?")).isEmpty();
        assertThat(userModel.promptFactIds(user, "Milyen edzés legyen holnap?")).contains(weakTrain.getId())
                .doesNotContain(weakFuel.getId());
        // recall may bring back only what the prompt does not already carry for this question
        assertThat(userModel.recallableFactIds(user, "Milyen edzés legyen holnap?")).containsExactly(weakFuel.getId());
        assertThat(userModel.recallableFactIds(user, "Szia, mi újság?"))
                .containsExactlyInAnyOrder(weakTrain.getId(), weakFuel.getId());
        // answer attribution is offered what the answer was given: compact, this question's detail, recalled facts
        assertThat(facts.promptFacts(user, "Szia!", java.util.Set.of())).hasSize(13);
        assertThat(facts.promptFacts(user, "Milyen edzés legyen holnap?", java.util.Set.of()))
                .extracting(KnowledgeFactEntity::getId).hasSize(14).contains(weakTrain.getId());
        assertThat(facts.promptFacts(user, "Szia!", java.util.Set.of(weakFuel.getId())))
                .extracting(KnowledgeFactEntity::getId).hasSize(14).contains(weakFuel.getId());
    }

    @Test
    void testPicture_shouldNotRepeatAFactTheAboutMeTextAlreadySays() {
        UUID user = users.populateUser("um-overlap@example.com");
        preferences.preferences(user, "Kedden és csütörtökön otthonról dolgozom, a többi napon az irodában.", "", false);
        KnowledgeFactEntity twin = said(user, "Kedden és csütörtökön otthonról dolgozik.", "life");
        KnowledgeFactEntity own = said(user, "Este olvasással vezeti le a napot.", "life");

        UserModel model = userModel.of(user);

        assertThat(model.compactFactIds()).containsExactly(own.getId());
        assertThat(model.droppedDuplicates()).isEqualTo(1);
        // the chat prompt carries the „Rólam” text next to the facts; a prompt without it gets every fact
        assertThat(facts.renderChatPromptBlock(user)).contains("Este olvasással").doesNotContain("otthonról dolgozik");
        assertThat(facts.renderPromptBlock(user)).contains("Este olvasással", "Kedden és csütörtökön otthonról dolgozik.");
        assertThat(model.lines()).filteredOn(line -> line.placement() == Placement.OWN_BLOCK)
                .anySatisfy(line -> assertThat(line.sources()).extracting(SourceRef::id).contains(twin.getId().toString()));
        assertThat(model.lines()).allSatisfy(line -> assertThat(line.sources()).isNotEmpty());
    }

    /** mezo-r36n9.485.28: a merged sentence is the model's own; its originals decide whose words it stands under. */
    @Test
    void testPicture_shouldListAMergedFactAsAnObservation_unlessHeSaidEveryOriginal() {
        UUID user = users.populateUser("um-merged@example.com");
        KnowledgeFactEntity mixed = merged(user, "Este nyújt, és attól jobban alszik.",
                said(user, "Este nyújt.", "health"), observed(user, "Nyújtás után jobban alszik.", "health", 1));
        KnowledgeFactEntity own = merged(user, "Kávét csak reggel iszik, cukor nélkül.",
                said(user, "Csak reggel kávézik.", "fuel"), said(user, "Cukor nélkül issza a kávét.", "fuel"));

        String block = facts.renderPromptBlock(user);

        int observations = block.indexOf("[Megfigyelések");
        assertThat(observations).isPositive();
        assertThat(block.indexOf(mixed.getFactText())).isGreaterThan(observations);
        assertThat(block.indexOf(own.getFactText())).isBetween(block.indexOf("[Amit elmondott"), observations);
    }

    private KnowledgeFactEntity merged(UUID user, String text, KnowledgeFactEntity... originals) {
        KnowledgeFactEntity merged = factPopulator.fact(user, text, originals[0].getCategory(), 0, true,
                KnowledgeFactEntity.SOURCE_MERGE);
        for (KnowledgeFactEntity original : originals) {
            supersession.supersede(user, original, merged.getId(), ownerToday.today());
            original.setIncludeInPrompt(false);
            original.setMutedReason(KnowledgeFactEntity.MUTED_MERGED);
            factRepository.saveAndFlush(original);
        }
        return merged;
    }
}
