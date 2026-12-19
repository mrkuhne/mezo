package io.mrkuhne.mezo.feature.companion.usermodel;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties.UserModelBudget;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModel.Line;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModel.Origin;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModel.Placement;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModel.Section;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModel.SourceRef;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModelComposer.BlockLine;
import io.mrkuhne.mezo.feature.companion.usermodel.UserModelComposer.FactInput;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.Test;

/** Atlas 3.1 (mezo-r36n9.485.9): the picture's pure rules. Invented examples only. */
class UserModelComposerTest {

    private static final UserModelBudget BUDGET = UserModelBudget.DEFAULTS;

    private static FactInput said(String category, String text) {
        return new FactInput(UUID.randomUUID(), category, category, text, " (te mondtad)", Origin.SAID, false, false);
    }

    private static FactInput observed(String category, String text) {
        return new FactInput(UUID.randomUUID(), category, category, text, "", Origin.OBSERVED, false, false);
    }

    private static FactInput temporary(String text) {
        return new FactInput(UUID.randomUUID(), "life", "élet", text, " (2027-01-31-ig)", Origin.SAID, true, false);
    }

    @Test
    void testCompose_shouldPutTemporaryFirstThenSaidThenObserved() {
        FactInput pattern = observed("health", "Kevés alvás után délután elfárad.");
        FactInput chat = said("train", "Hetente háromszor edz.");
        FactInput trip = temporary("Januárban két hétig Lisszabonból dolgozik.");

        UserModel model = UserModelComposer.compose(List.of(pattern, chat, trip), List.of(), BUDGET);

        assertThat(model.compactFacts()).extracting(Line::section)
                .containsExactly(Section.NOW, Section.SAID, Section.OBSERVED);
        assertThat(UserModelComposer.renderCompact(model))
                .startsWith("[Most zajlik")
                .contains("[Amit elmondott", "- (train) Hetente háromszor edz. (te mondtad)\n", "[Megfigyelések");
    }

    @Test
    void testCompose_shouldKeepOnlyTheStrongestObservationsAndReserveTheRest() {
        List<FactInput> facts = new ArrayList<>();
        for (int i = 0; i < 20; i++) {
            facts.add(observed("health", "Megfigyelés a " + i + ". mintáról, amely jól elkülönül."));
        }
        FactInput chat = said("fuel", "Hétköznap előre főzött ebédet visz.");
        facts.add(chat);

        UserModel model = UserModelComposer.compose(facts, List.of(), BUDGET);

        assertThat(model.compactFacts()).hasSize(13);
        assertThat(model.compactFacts()).extracting(Line::factId).contains(chat.id(), facts.get(0).id(), facts.get(11).id());
        assertThat(model.reserve()).extracting(Line::factId)
                .containsExactly(facts.subList(12, 20).stream().map(FactInput::id).toArray(UUID[]::new));
    }

    @Test
    void testCompose_shouldTrimWeakestObservationsOverBudgetButNeverWhatHeSaid() {
        List<FactInput> facts = new ArrayList<>();
        for (int i = 0; i < 10; i++) {
            facts.add(said("life", "Ez a " + i + ". dolog, amit ő maga mondott el magáról a beszélgetésben."));
        }
        for (int i = 0; i < 10; i++) {
            facts.add(observed("train", "Ez a " + i + ". megfigyelés az edzéseiről, hosszabb szöveggel."));
        }

        UserModel model = UserModelComposer.compose(facts, List.of(), new UserModelBudget(900, 12, 2500, 4));

        assertThat(model.compactFacts().stream().filter(l -> l.section() == Section.SAID)).hasSize(10);
        List<Line> kept = model.compactFacts().stream().filter(l -> l.section() == Section.OBSERVED).toList();
        assertThat(kept.size()).isLessThan(10);
        // the survivors are the strongest ones, in rank order
        assertThat(kept).extracting(Line::factId)
                .containsExactly(facts.subList(10, 10 + kept.size()).stream().map(FactInput::id).toArray(UUID[]::new));
    }

    @Test
    void testCompose_shouldNeverTrimAConfirmedObservation() {
        List<FactInput> facts = new ArrayList<>();
        for (int i = 0; i < 14; i++) {
            facts.add(observed("health", "Megfigyelés a " + i + ". mintáról, amely jól elkülönül."));
        }
        FactInput confirmed = new FactInput(UUID.randomUUID(), "health", "egészség",
                "Megerősített megfigyelés a sor végéről.", "", Origin.OBSERVED, false, true);
        facts.add(confirmed);

        UserModel model = UserModelComposer.compose(facts, List.of(), new UserModelBudget(10, 12, 2500, 4));

        assertThat(model.compactFactIds()).containsExactly(confirmed.id());
    }

    @Test
    void testCompose_shouldDropAWordForWordTwinAndKeepBothSources() {
        FactInput first = said("fuel", "Napi 140 g fehérjét céloz meg.");
        FactInput twin = said("fuel", "napi 140 g fehérjét céloz meg");

        UserModel model = UserModelComposer.compose(List.of(first, twin), List.of(), BUDGET);

        assertThat(model.compactFacts()).hasSize(1);
        assertThat(model.droppedDuplicates()).isEqualTo(1);
        assertThat(model.compactFacts().getFirst().sources()).extracting(SourceRef::id)
                .containsExactly(first.id().toString(), twin.id().toString());
    }

    @Test
    void testCompose_shouldDropAFactTheAboutMeTextAlreadySays() {
        FactInput fact = said("life", "Kedden és csütörtökön otthonról dolgozik.");
        BlockLine about = new BlockLine(Section.PROFILE, "Kedden és csütörtökön otthonról dolgozom, a többi napon az irodában.",
                new SourceRef("about_me", "u1"));

        UserModel model = UserModelComposer.compose(List.of(fact), List.of(about), BUDGET);

        assertThat(model.compactFacts()).isEmpty();
        Line carrier = model.lines().getFirst();
        assertThat(carrier.placement()).isEqualTo(Placement.OWN_BLOCK);
        assertThat(carrier.sources()).extracting(SourceRef::kind).containsExactly("about_me", SourceRef.FACT);
    }

    @Test
    void testCompose_shouldKeepAFactThatDiffersInANumberOrANegation() {
        FactInput number = said("fuel", "Napi 160 g fehérjét céloz meg étkezésenként.");
        FactInput negated = said("fuel", "Már nem eszik húst hétköznap este.");
        List<BlockLine> about = List.of(
                new BlockLine(Section.PROFILE, "Napi 140 g fehérjét célzok meg étkezésenként.", new SourceRef("about_me", "u1")),
                new BlockLine(Section.PROFILE, "Eszem húst hétköznap este is.", new SourceRef("about_me", "u1")));

        UserModel model = UserModelComposer.compose(List.of(number, negated), about, BUDGET);

        assertThat(model.compactFactIds()).containsExactlyInAnyOrder(number.id(), negated.id());
    }

    @Test
    void testCompose_shouldDropAFactWrittenInAnotherPerson() {
        FactInput hu = said("fuel", "Laktózérzékeny, tejterméket nem eszik.");
        FactInput en = said("fuel", "Lactose intolerant, eats no dairy.");
        List<BlockLine> about = List.of(
                new BlockLine(Section.PROFILE, "Laktózérzékeny vagyok, tejterméket nem eszem.", new SourceRef("about_me", "u1")),
                new BlockLine(Section.PROFILE, "I am lactose intolerant and eat no dairy.", new SourceRef("about_me", "u1")));

        UserModel model = UserModelComposer.compose(List.of(hu, en), about, BUDGET);

        assertThat(model.compactFacts()).isEmpty();
        assertThat(model.droppedDuplicates()).isEqualTo(2);
    }

    @Test
    void testCompose_shouldKeepAFactThatSaysOneWordMore_orAnotherNumberWord() {
        FactInput more = said("fuel", "Laktózérzékeny, tejterméket és glutént nem eszik.");
        FactInput numberWord = said("train", "Trains four times a week at home.");
        FactInput shortNumber = said("life", "Reggel hatkor kel, hétvégén is.");
        List<BlockLine> about = List.of(
                new BlockLine(Section.PROFILE, "Laktózérzékeny vagyok, tejterméket nem eszem.", new SourceRef("about_me", "u1")),
                new BlockLine(Section.PROFILE, "I train three times a week at home.", new SourceRef("about_me", "u1")),
                new BlockLine(Section.PROFILE, "Reggel hétkor kelek, hétvégén is.", new SourceRef("about_me", "u1")));

        UserModel model = UserModelComposer.compose(List.of(more, numberWord, shortNumber), about, BUDGET);

        assertThat(model.compactFactIds()).containsExactlyInAnyOrder(more.id(), numberWord.id(), shortNumber.id());
        assertThat(model.droppedDuplicates()).isZero();
    }

    /** Review finding (fresh review, 2026-12-19): sharing every word is not saying the same thing. */
    @Test
    void testCompose_shouldKeepAFactThatReusesTheWordsOfAnotherClause() {
        FactInput office = said("life", "Csütörtökön az irodában dolgozik.");
        FactInput officeEn = said("life", "Works from the office on Thursdays.");
        FactInput coffee = said("fuel", "Este nem iszik kávét.");
        List<BlockLine> about = List.of(
                new BlockLine(Section.PROFILE, "Kedden és csütörtökön otthonról dolgozom, a többi napon az irodában.", new SourceRef("about_me", "u1")),
                new BlockLine(Section.PROFILE, "I work from home on Tuesdays and Thursdays, in the office on the other days.", new SourceRef("about_me", "u1")),
                new BlockLine(Section.PROFILE, "Reggel kávét iszom, este teát nem iszom.", new SourceRef("about_me", "u1")));

        UserModel model = UserModelComposer.compose(List.of(office, officeEn, coffee), about, BUDGET);

        assertThat(model.compactFactIds()).containsExactlyInAnyOrder(office.id(), officeEn.id(), coffee.id());
        assertThat(model.droppedDuplicates()).isZero();
    }

    @Test
    void testCompose_shouldKeepAFactThatIsOnlyAPartOfALongClause() {
        FactInput part = said("life", "Hétvégén a Balatonnál vitorlázik.");
        BlockLine about = new BlockLine(Section.PROFILE,
                "Hétvégén a Balatonnál vitorlázom vagy otthon kertészkedem vagy barátokkal túrázom hegyekben.",
                new SourceRef("about_me", "u1"));

        UserModel model = UserModelComposer.compose(List.of(part), List.of(about), BUDGET);

        assertThat(model.compactFactIds()).containsExactly(part.id());
    }

    @Test
    void testCompose_shouldNeverDropAConfirmedFact_norWhatHeSaidForADerivedLine_norAnythingForTheDossier() {
        FactInput confirmed = new FactInput(java.util.UUID.randomUUID(), "life", "élet",
                "Kedden és csütörtökön otthonról dolgozik.", "", Origin.SAID, false, true);
        FactInput saidFact = said("fuel", "Laktózérzékeny, tejterméket nem eszik.");
        FactInput observedFact = observed("train", "Hétfőn reggel edz legjobban.");
        List<BlockLine> blocks = List.of(
                new BlockLine(Section.PROFILE, "Kedden és csütörtökön otthonról dolgozom.", new SourceRef("about_me", "u1")),
                new BlockLine(Section.PROFILE, "Laktózérzékeny, tejterméket nem eszik.", new SourceRef("learned", "u1"), false),
                new BlockLine(Section.CHARACTER, "Hétfőn reggel edz legjobban.", new SourceRef("character_claim", "c1"), false));

        UserModel model = UserModelComposer.compose(List.of(confirmed, saidFact, observedFact), blocks, BUDGET);

        assertThat(model.compactFactIds()).containsExactlyInAnyOrder(confirmed.id(), saidFact.id(), observedFact.id());
    }

    @Test
    void testCompose_shouldDropAnObservationTheLearnedProfileAlreadySays() {
        FactInput observedFact = observed("train", "Hétfőn reggel edz legjobban.");
        BlockLine learned = new BlockLine(Section.PROFILE, "Hétfőn reggel edz legjobban.", new SourceRef("learned", "u1"), false);

        UserModel model = UserModelComposer.compose(List.of(observedFact), List.of(learned), BUDGET);

        assertThat(model.compactFacts()).isEmpty();
    }

    @Test
    void testCompose_shouldKeepWhatHeSaidWhenAnObservationRepeatsItWordForWord() {
        FactInput strongObservation = observed("train", "Hétfőn reggel edz legjobban.");
        FactInput saidTwin = said("train", "Hétfőn reggel edz legjobban.");

        UserModel model = UserModelComposer.compose(List.of(strongObservation, saidTwin), List.of(), BUDGET);

        assertThat(model.compactFacts()).singleElement().satisfies(line -> {
            assertThat(line.section()).isEqualTo(Section.SAID);
            assertThat(line.factId()).isEqualTo(saidTwin.id());
            assertThat(line.sources()).extracting(SourceRef::id)
                    .containsExactlyInAnyOrder(strongObservation.id().toString(), saidTwin.id().toString());
        });
    }

    @Test
    void testSameWord_shouldAcceptFormsOfOneWordOnly() {
        assertThat(UserModelComposer.sameWord("eszik", "eszem")).isTrue();
        assertThat(UserModelComposer.sameWord("eats", "eat")).isTrue();
        assertThat(UserModelComposer.sameWord("dolgozik", "dolgozom")).isTrue();
        assertThat(UserModelComposer.sameWord("four", "three")).isFalse();
        assertThat(UserModelComposer.sameWord("kedden", "kedves")).isFalse();
        assertThat(UserModelComposer.sameWord("six", "sit")).isFalse();
        assertThat(UserModelComposer.sameWord("nem", "nem")).isTrue();
    }

    @Test
    void testCompose_shouldNotJudgeAShortFactContained() {
        FactInput shortFact = said("train", "Reggel edz.");
        BlockLine about = new BlockLine(Section.PROFILE, "Reggel edzek, este olvasok.", new SourceRef("about_me", "u1"));

        UserModel model = UserModelComposer.compose(List.of(shortFact), List.of(about), BUDGET);

        assertThat(model.compactFactIds()).containsExactly(shortFact.id());
    }

    @Test
    void testCompose_shouldBeDeterministic() {
        List<FactInput> facts = List.of(said("life", "Korán kel, hétköznap 6:15-kor."),
                observed("health", "Kevés alvás után több édességet kíván."), temporary("Januárban Lisszabonból dolgozik."));
        List<BlockLine> blocks = List.of(new BlockLine(Section.CHARACTER, "Kitartó, ha látja az értelmét.",
                new SourceRef("character_claim", "c1")));

        UserModel one = UserModelComposer.compose(facts, blocks, BUDGET);
        UserModel two = UserModelComposer.compose(facts, blocks, BUDGET);

        assertThat(two).isEqualTo(one);
        assertThat(UserModelComposer.renderCompact(two)).isEqualTo(UserModelComposer.renderCompact(one));
    }

    @Test
    void testCompose_shouldGiveEveryLineASource() {
        UserModel model = UserModelComposer.compose(
                List.of(said("life", "Korán kel, hétköznap 6:15-kor."), observed("health", "Kevés alvás után fáradt.")),
                List.of(new BlockLine(Section.PROFILE, "Magasság: például 180 cm", new SourceRef("profile", "u1"))), BUDGET);

        assertThat(model.lines()).allSatisfy(line -> assertThat(line.sources()).isNotEmpty());
    }

    @Test
    void testDetail_shouldReturnOnlyTheAskedDomainWithinItsBudget() {
        List<FactInput> facts = new ArrayList<>();
        for (int i = 0; i < 12; i++) {
            facts.add(observed("health", "Erős megfigyelés a " + i + ". mintáról, amely jól elkülönül."));
        }
        FactInput train = observed("train", "Gyenge megfigyelés: a guggolás után két nappal fáradtabb.");
        FactInput fuel = observed("fuel", "Gyenge megfigyelés: hétvégén kevesebb fehérjét eszik.");
        facts.add(train);
        facts.add(fuel);
        UserModel model = UserModelComposer.compose(facts, List.of(), BUDGET);

        assertThat(UserModelComposer.detail(model, Set.of("train"), 2500)).extracting(Line::factId).containsExactly(train.id());
        assertThat(UserModelComposer.detail(model, Set.of("train", "fuel"), 2500)).hasSize(2);
        assertThat(UserModelComposer.detail(model, Set.of("train"), 10)).isEmpty();
        assertThat(UserModelComposer.detail(model, Set.of(), 2500)).isEmpty();
    }
}
