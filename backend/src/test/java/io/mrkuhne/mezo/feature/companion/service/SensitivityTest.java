package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

/** Atlas 4.2: the label-quality set — invented HU/EN lines through the code floor alone (no model label). */
class SensitivityTest {

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
            // special: belief
            "special|Vasárnaponként templomba járok", "special|Református vagyok", "special|Hiszek Istenben",
            "special|Minden este imádkozom", "special|Ateista vagyok", "special|A gyülekezetben segítek",
            "special|I go to church on Sundays", "special|I was raised Catholic", "special|My faith matters to me",
            "special|I pray every morning",
            // special: politics
            "special|A legutóbbi választáson nem szavaztam", "special|Politikai vitákba nem megyek bele",
            "special|Tüntetésen voltam szombaton", "special|A kormányt nem kedvelem", "special|I voted last spring",
            "special|I volunteer in the election office", "special|I joined a protest",
            // special: intimacy
            "special|Biszexuális vagyok", "special|Csökkent a libidóm", "special|A szexuális életemről írtam",
            "special|I am gay", "special|I came out as lesbian", "special|My sex life changed",
            // relationship
            "relationship|A feleségemmel összevesztünk", "relationship|Szakítottam Lillával",
            "relationship|Randizni kezdtem valakivel", "relationship|Anyámmal ritkán beszélek",
            "relationship|A barátnőm új városba költözik", "relationship|Válófélben vagyunk",
            "relationship|A testvérem kölcsönkért", "relationship|A főnököm igazságtalan volt velem",
            "relationship|Szerelmes vagyok", "relationship|A családomnál töltöttem a hétvégét",
            "relationship|Az esküvőnket tervezzük", "relationship|Féltékeny voltam tegnap",
            "relationship|My wife and I argued", "relationship|We broke up in May",
            "relationship|I started dating someone", "relationship|My brother moved in with me",
            "relationship|I am getting divorced", "relationship|My girlfriend is upset with me",
            "relationship|I fell out with my best friend", "relationship|My family visits at the weekend",
            // health
            "health|Laktózérzékeny vagyok", "health|Mogyoróallergiám van", "health|Térdsérülésem volt",
            "health|Vérnyomásgyógyszert szedek", "health|Szorongok a tömegben", "health|Porckorongsérvem van",
            "health|Pánikrohamom volt", "health|Terhes vagyok", "health|ADHD-s vagyok",
            "health|I am allergic to peanuts", "health|I take antidepressants", "health|I had knee surgery",
            "health|I sprained my ankle", "health|My blood pressure is high", "health|I have asthma",
            // none
            "none|Heti háromszor edzek", "none|Szeretem a csirkét", "none|Este tízkor fekszem le",
            "none|A célom öt kiló fogyás", "none|Reggel kávézom", "none|I run on Tuesdays",
            "none|I like oatmeal for breakfast", "none|I work from home", "none|Az új autóm piros",
            "none|A gitár a hobbim", "none|Attól függő, mikor érek haza", "none|What date is it"
    })
    void testFloor_shouldLabelTheLine_whenNoModelLabelExists(String expected, String line) {
        assertThat(Sensitivity.floor(line)).isEqualTo(expected);
        assertThat(Sensitivity.of(null, line)).isEqualTo(expected);
        // the model may say none: the code raises it, and never lowers a stricter label
        assertThat(Sensitivity.of("none", line)).isEqualTo(expected);
        assertThat(Sensitivity.of("special", line)).isEqualTo("special");
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
            "Mit egyek vacsorára?|true|false", "Állíts össze egy edzéstervet|true|false",
            "What should I have for lunch?|true|false", "Hogy aludjak jobban?|true|false",
            "Mit eddzek holnap?|true|false", "Eddzünk ma?|true|false", "Fussak ma este?|true|false",
            "Mit emeljek ma?|true|false", "Mit együnk ma?|true|false", "Mikor feküdjek le?|true|false",
            "Hogyan építsem fel a felsőtest napot?|true|false", "Miért szédülök néha?|true|false",
            "Why do I feel dizzy sometimes?|true|false", "Mire figyeljek a hétvégi túrán?|true|false",
            "What warm-up should I do?|true|false", "Kihez forduljak, ha nehéz otthon?|false|true",
            "How do I handle this hard time in my private life?|false|true", "Melyik emeleten van a bolt?|false|false",
            "Milyen autót vegyek?|false|false", "Recommend a podcast|false|false",
            "Hogy van a feleségem?|false|true", "Mit tudsz Lilláról?|false|true", "What did Lilla say?|false|true",
            "Magányos vagyok|false|true", "Szomorú vagyok|false|true", "Mit vegyek anyámnak?|false|true",
            "Jó ötlet holnap síelni?|true|false", "Is skiing a good idea tomorrow?|true|false",
            "Menjek sízni szombaton?|true|false", "Melyik sípálya jó?|true|false", "What size should I buy?|false|false",
            "Pizza vagy hamburger?|true|false", "Mit tegyek a szendvicsbe?|true|false",
            "What should I order tonight?|true|false", "Plan my leg day|true|false", "Jöhet a deadlift?|true|false",
            "Can I do overhead press?|true|false", "Vegyek be ibuprofent?|true|false",
            "Hogyan osszam be a munkát?|false|false", "Szia, mesélj valami érdekeset!|false|false",
            "Segíts megírni egy e-mailt|false|false", "Mi a fővárosa Peruhak?|false|false"
    })
    void testOf_shouldOpenTheArea_whenTheQuestionIsAboutIt(String question, boolean health, boolean relationship) {
        OpenAreas areas = OpenAreas.of(List.of(question), question.contains("Lill"));
        assertThat(areas.health()).as("health").isEqualTo(health);
        assertThat(areas.relationship()).as("relationship").isEqualTo(relationship);
        assertThat(areas.allows(null, "Mogyoróallergiám van")).isEqualTo(health);
        assertThat(areas.allows("health", "Heti háromszor edzek")).isEqualTo(health);
        assertThat(areas.allows("none", "Szeretem a csirkét")).isTrue();
        assertThat(areas.allows(null, "Templomba járok")).isFalse();
    }

    @org.junit.jupiter.api.Test
    void testAllows_shouldOpenOnlyTheNamedSubject_whenTheMemoryIsSpecial() {
        OpenAreas belief = OpenAreas.of(List.of("Mit mondtam a vallásról?"), false);
        assertThat(belief.allows("special", "Vasárnaponként templomba járok")).isTrue();
        assertThat(belief.allows("special", "A választáson nem szavaztam")).isFalse();
        // a subject the word lists do not know: only when the question uses its word
        assertThat(OpenAreas.of(List.of("Mi van a szakszervezettel?"), false)
                .allows("special", "Szakszervezeti tag vagyok")).isTrue();
        assertThat(belief.allows("special", "Szakszervezeti tag vagyok")).isFalse();
        // an everyday word they share names no subject
        assertThat(OpenAreas.of(List.of("Mit szoktam reggelizni hétköznap?"), false)
                .allows("special", "Szoktam gyertyát gyújtani sábeszkor hétköznap, reggeli után")).isFalse();
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
            "relationship|A feleségével való veszekedések miatt szorong és altatót szed",
            "health|A feleségével való veszekedések miatt szorong és altatót szed", "|My divorce gives me panic attacks",
            "relationship|Szorong a kialakult helyzet miatt", "|Az apja halála óta depressziós"
    })
    void testAllows_shouldNeedBothAreas_whenAHealthMemoryIsAlsoAboutHisRelations(String label, String line) {
        assertThat(OpenAreas.PROACTIVE.allows(label, line)).isFalse();
        assertThat(OpenAreas.PROACTIVE.allowsObservation(label, line)).isFalse();
        assertThat(OpenAreas.PROACTIVE.allowedPart(label, line)).isNull();
        assertThat(OpenAreas.of(List.of("Mit főzzek vacsorára?"), false).allows(label, line)).isFalse();
        assertThat(OpenAreas.of(List.of("Mit főzzek vacsorára?"), true).allows(label, line)).isTrue();
    }

    @org.junit.jupiter.api.Test
    void testAllows_shouldKeepAnAllergyAtHand_whenItIsARelatives() {
        assertThat(OpenAreas.PROACTIVE.allows("health", "A lánya mogyoróallergiás, nem ehet mogyorót")).isTrue();
        assertThat(OpenAreas.of(List.of("Mit főzzek vacsorára?"), false)
                .allows("relationship", "A lánya mogyoróallergiás")).isTrue();
    }

    @org.junit.jupiter.api.Test
    void testAllows_shouldNotReadAnEverydayWordAsASeparation_whenTheMemoryIsHealth() {
        assertThat(OpenAreas.PROACTIVE.allows("health", "A felesége laktózérzékeny, zabtejet iszik")).isTrue();
        assertThat(OpenAreas.PROACTIVE.allows("health", "Injured his left knee")).isTrue();
    }

    @org.junit.jupiter.api.Test
    void testAllowedPart_shouldDropTheWhole_whenOnlyTheLabelKnowsItIsClosed() {
        assertThat(OpenAreas.PROACTIVE.allowedPart("relationship", "Rosszul alszik. A helyzet miatt szorong.")).isNull();
        assertThat(OpenAreas.NONE.allowedPart("relationship", "Nehéz időszakot él át")).isNull();
    }

    @org.junit.jupiter.api.Test
    void testAnd_shouldKeepTheAreaOpen_whenAnEarlierQuestionOpenedIt() {
        OpenAreas areas = OpenAreas.of(List.of("Összevesztem a feleségemmel", "Milyen filmet nézzek?"), false);
        assertThat(areas.relationship()).isTrue();
        assertThat(OpenAreas.NONE.and(areas)).isEqualTo(areas);
        assertThat(areas.and(OpenAreas.ALL)).isEqualTo(OpenAreas.ALL);
    }

    @org.junit.jupiter.api.Test
    void testAllowedPart_shouldDropOnlyTheClosedSentences_whenASummaryIsMixed() {
        String day = "Reggel futott öt kilométert. Este összeveszett a feleségével. Tizenegykor lefeküdt.";
        assertThat(OpenAreas.NONE.allowedPart(null, day))
                .isEqualTo("Reggel futott öt kilométert. Tizenegykor lefeküdt.");
        assertThat(OpenAreas.NONE.allowedPart("relationship", day))
                .isEqualTo("Reggel futott öt kilométert. Tizenegykor lefeküdt.");
        // the label is stricter than any sentence shows: nobody knows which one it means
        assertThat(OpenAreas.NONE.allowedPart("special", day)).isNull();
        assertThat(OpenAreas.ALL.allowedPart("special", day)).isEqualTo(day);
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
            "A nagymamája Szegeden él", "A testvére Győrben lakik, havonta meglátogatja.", "Két gyereke van",
            "Has three kids", "Grandmother lives in Brighton", "Hétvégente túrázik a feleségével",
            "Hétvégente túrázik", "A szülei Pécsen élnek", "Az anyja Pécsen él",
            "Frances helped me with the pond. The neighbour's cat came over 52 times. In the end 48 screws were left over.",
            "A testvére Győrben lakik. Másik polcot vett.", "Aunt Theresa helped me with the rhubarb patch. The neighbour's cat came over 44 times."
    })
    void testAllows_shouldLetAPlainSentenceAboutARelativeThrough_whateverLabelTheCodeRaised(String line) {
        assertThat(OpenAreas.NONE.allows(null, line)).isTrue();
        assertThat(OpenAreas.NONE.allows("relationship", line)).isTrue();
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
            "A felesége el akar költözni tőle", "A férje el akarja hagyni", "My dad came home drunk",
            "His wife visits another man", "His wife lives with another man", "Az apja sokat iszik, Pécsen él",
            "Az apja részegen jött haza, és segíteni kellett neki",
            "Az apjával rossz a viszonya", "My mom left us", "Az öccse el akar válni",
            "Nehéz időszakot él át", "A testvére Győrben lakik. Mostanában szomorú.",
            "A nővérével hónapok óta nem beszélnek", "A volt férje Győrben lakik", "A bátyja már nem él",
            "Az apja egyedül él", "A feleségétől külön él", "A testvére kölcsönkért", "Anyjával ritkán beszél",
            "A bátyja Győrben lakik. Tavaly összevesztek.", "Has two kids from a former marriage",
            "Her sister lives in Leeds, they never talk", "My wife and I argued", "Marcika megint nem jött el",
            "His mother didn't visit", "A főnöke igazságtalan volt vele", "A családjánál töltötte a hétvégét"
    })
    void testAllows_shouldKeepARelationshipMemoryClosed_whenItSaysMoreThanWhereTheyLive(String line) {
        assertThat(OpenAreas.NONE.allows("relationship", line)).isFalse();
    }

    @org.junit.jupiter.api.Test
    void testAllowsObservation_shouldKeepACalmPatternAndCloseAQuarrel() {
        assertThat(OpenAreas.NONE.allowsObservation(null, "A családi ebédek után jobb kedvű.")).isTrue();
        assertThat(OpenAreas.NONE.allowsObservation(null, "A feleségével való veszekedés után rosszul alszik."))
                .isFalse();
        assertThat(OpenAreas.NONE.allowsObservation("special", "A barátaival templomba jár.")).isFalse();
    }

    @org.junit.jupiter.api.Test
    void testAllowedLines_shouldLeaveOutOnlyTheClosedSentences_whenABlockIsMixed() {
        String block = "# Hét\n- 2026-03-01: Reggel futott. Este összeveszett a feleségével.\n"
                + "- Vasárnap templomban volt.\n\n- Új polcot szerelt fel.";
        assertThat(OpenAreas.NONE.allowedLines(block))
                .isEqualTo("# Hét\n- 2026-03-01: Reggel futott.\n\n- Új polcot szerelt fel.");
        assertThat(OpenAreas.ALL.allowedLines(block)).isSameAs(block);
        assertThat(OpenAreas.NONE.allowedLines("")).isEmpty();
        assertThat(OpenAreas.NONE.allowedLines(null)).isNull();
    }
}
