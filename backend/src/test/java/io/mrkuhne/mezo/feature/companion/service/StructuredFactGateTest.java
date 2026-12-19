package io.mrkuhne.mezo.feature.companion.service;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.companion.service.FactExtractionService.ExtractedFact;
import io.mrkuhne.mezo.feature.companion.service.StructuredFactGate.Verdict;
import java.time.LocalDate;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

/** Atlas 2.1 (mezo-r36n9.485.5): code decides what a structured extraction may become. Invented examples only. */
class StructuredFactGateTest {

    private static final LocalDate TODAY = LocalDate.of(2026, 12, 17);

    private static ExtractedFact fact(String text, String category, String owner, String subject, String modality,
                                      String explicitness, String quote, String duration, String validFrom,
                                      String validTo, String sensitivity, String topic, String confidence) {
        return new ExtractedFact(text, category, owner, null, subject, modality, explicitness, quote, duration,
                validFrom, validTo, sensitivity, topic, confidence);
    }

    private static ExtractedFact plain(String text, String quote) {
        return fact(text, "train", "mocor", "self", "asserted", "explicit", quote, "durable", null, null, "none",
                "edzes", "high");
    }

    private static Verdict judge(ExtractedFact f, String said) {
        return StructuredFactGate.judge(f, said, TODAY);
    }

    @Test
    void testJudge_shouldKeepAPlainExplicitFact() {
        Verdict v = judge(plain("Reggel edzek, munka előtt.", "reggel edzek, munka előtt"),
                "Amúgy reggel edzek, munka előtt.");

        assertThat(v.kept()).isTrue();
        assertThat(v.fact().explicitness()).isEqualTo("explicit");
        assertThat(v.fact().sensitivity()).isEqualTo("none");
        assertThat(v.fact().topic()).isEqualTo("edzes");
        assertThat(v.fact().quoteVerified()).isTrue();
    }

    @ParameterizedTest
    @CsvSource({
        "other, asserted, durable, subject",
        "unclear, asserted, durable, subject",
        "self, hypothetical, durable, modality",
        "self, quoted, durable, modality",
        "self, question, durable, modality",
        "self, instruction, durable, modality",
        "self, asserted, event, event",
    })
    void testJudge_shouldDropWhatIsNotTheUsersOwnLastingClaim(String subject, String modality, String duration,
                                                             String reason) {
        ExtractedFact f = fact("Vegán vagyok.", "fuel", "falat", subject, modality, "explicit", "vegán vagyok",
                duration, null, null, "none", "etkezes", "high");

        Verdict v = judge(f, "Vegán vagyok.");

        assertThat(v.kept()).isFalse();
        assertThat(v.reason()).isEqualTo(reason);
    }

    @Test
    void testJudge_shouldDropATemporaryFactWithoutAnEnd() {
        ExtractedFact f = fact("Megfáztam.", "health", "deru", "self", "asserted", "explicit", "megfáztam",
                "temporary", null, null, "health", "egeszseg", "high");

        assertThat(judge(f, "Megfáztam.").reason()).isEqualTo("temporary-without-end");
    }

    @Test
    void testJudge_shouldKeepATemporaryFactWithItsWindow() {
        ExtractedFact f = fact("Januárban Lisszabonban dolgozom.", "life", "mezo", "self", "asserted", "explicit",
                "januárban lisszabonban dolgozom", "temporary", "2027-01-01", "2027-01-31", "none", "munka", "high");

        Verdict v = judge(f, "Januárban Lisszabonban dolgozom.");

        assertThat(v.kept()).isTrue();
        assertThat(v.fact().validFrom()).isEqualTo(LocalDate.of(2027, 1, 1));
        assertThat(v.fact().validTo()).isEqualTo(LocalDate.of(2027, 1, 31));
    }

    @Test
    void testJudge_shouldDropDatesOutsideTheSaneWindow_butKeepTheFact() {
        ExtractedFact f = fact("Úszom.", "train", "mocor", "self", "asserted", "explicit", "úszom", "durable",
                "1901-01-01", "2099-01-01", "none", "edzes", "high");

        Verdict v = judge(f, "Úszom.");

        assertThat(v.kept()).isTrue();
        assertThat(v.fact().validFrom()).isNull();
        assertThat(v.fact().validTo()).isNull();
    }

    @Test
    void testJudge_shouldDropAWindowThatEndsBeforeItStarts() {
        ExtractedFact f = fact("Úszom.", "train", "mocor", "self", "asserted", "explicit", "úszom", "durable",
                "2026-12-10", "2026-12-01", "none", "edzes", "high");

        Verdict v = judge(f, "Úszom.");

        assertThat(v.fact().validFrom()).isEqualTo(LocalDate.of(2026, 12, 10));
        assertThat(v.fact().validTo()).isNull();
    }

    @Test
    void testJudge_shouldMarkAnUnverifiedQuoteAsInferred() {
        Verdict v = judge(plain("Szereted a hegyeket.", "imádom a hegyeket"), "Hétvégén megint túráztunk.");

        assertThat(v.kept()).isTrue();
        assertThat(v.fact().quoteVerified()).isFalse();
        assertThat(v.fact().explicitness()).isEqualTo("inferred");
    }

    @Test
    void testJudge_shouldAcceptAQuoteWithDifferentAccentsCaseAndPunctuation() {
        Verdict v = judge(plain("Reggel edzek.", "Reggel edzek"), "...REGGEL  EDZEK!");

        assertThat(v.fact().quoteVerified()).isTrue();
    }

    @Test
    void testJudge_shouldAcceptAnInflectedQuoteByWordStems() {
        Verdict v = judge(plain("Hetente háromszor futok.", "hetente háromszor futok"),
                "Hetente háromszor futottam, és ezt tartom.");

        assertThat(v.fact().quoteVerified()).isTrue();
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
        "Vegetáriánus vagyok.|a feleségem vegetáriánus",
        "Minden reggel futok.|anyám minden reggel fut",
        "Nem eszem húst.|a barátom nem eszik húst",
        "I am vegetarian.|my wife is vegetarian",
        "I run marathons.|my brother runs marathons",
    })
    void testJudge_shouldDropARelativesSentenceStoredAsTheUsersOwn(String text, String quote) {
        ExtractedFact f = fact(text, "fuel", "falat", "self", "asserted", "explicit", quote, "durable", null, null,
                "none", "etkezes", "high");

        Verdict v = judge(f, quote);

        assertThat(v.kept()).isFalse();
        assertThat(v.reason()).isEqualTo("third-party");
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
        "A feleségem vegetáriánus.|a feleségem vegetáriánus",
        "A nagymamája Szegeden él.|a nagymamám Szegeden él",
        "A feleségemmel futok hétvégén.|a feleségemmel futok hétvégén",
        "With my wife I run on weekends.|with my wife i run on weekends",
        "Grandmother lives in Brighton.|my grandmother lives in Brighton",
    })
    void testJudge_shouldKeepAFactThatSaysWhoItIsAbout_asRelationshipSensitive(String text, String quote) {
        ExtractedFact f = fact(text, "life", "mezo", "self", "asserted", "explicit", quote, "durable", null, null,
                "none", "kapcsolatok", "high");

        Verdict v = judge(f, quote);

        assertThat(v.kept()).isTrue();
        assertThat(v.fact().sensitivity()).isEqualTo("relationship");
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
        "Minden reggel fut.|a feleségemmel minden reggel futok",
        "Vegetáriánus.|a feleségem és én vegetáriánusok vagyunk",
        "Vegetarian.|my wife and i are vegetarian",
        "Hétvégén túrázik.|az anyámmal hétvégén túrázom",
    })
    void testJudge_shouldKeepTheUsersOwnFactDoneWithARelative(String text, String quote) {
        Verdict v = judge(plain(text, quote), quote);

        assertThat(v.kept()).isTrue();
    }

    @Test
    void testJudge_shouldDropARelativesBirthYearStoredAsTheUsersOwn() {
        String quote = "Anyám 1960-ban született";

        Verdict v = judge(plain("1960-ban született.", quote), quote);

        assertThat(v.reason()).isEqualTo("third-party");
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
        "Nem eszik paradicsomot.|nem eszem paradicsomot",
        "Születésnapján tortát süt.|a születésnapomon tortát sütök",
        "Kedvesen bánik a kollégákkal.|kedvesen bánok a kollégákkal",
        "Para neki a vezetés.|para nekem a vezetés",
        "A fiúk edzésére jár.|a fiúk edzésére járok",
    })
    void testJudge_shouldNotTakeEverydayHungarianWordsForRelatives(String text, String quote) {
        Verdict v = judge(plain(text, quote), quote);

        assertThat(v.kept()).isTrue();
        assertThat(v.fact().sensitivity()).isEqualTo("none");
    }

    @Test
    void testJudge_shouldKeepAStartFromDecadesAgo() {
        ExtractedFact f = fact("Fut.", "train", "mocor", "self", "asserted", "explicit", "1995 óta futok", "durable",
                "1995-01-01", null, "none", "edzes", "high");

        Verdict v = judge(f, "1995 óta futok");

        assertThat(v.fact().validFrom()).isEqualTo(java.time.LocalDate.of(1995, 1, 1));
    }

    @Test
    void testJudge_shouldNotTakeEverydayWordsForRelatives() {
        Verdict v = judge(plain("Pár napig pihenek, aztán fiatalos tempóban futok.",
                "pár napig pihenek, aztán fiatalos tempóban futok"), "Pár napig pihenek, aztán fiatalos tempóban futok.");

        assertThat(v.fact().sensitivity()).isEqualTo("none");
    }

    @Test
    void testJudge_shouldRaiseSensitivityFromTheCategory_neverLowerIt() {
        ExtractedFact health = fact("Fáj a térdem futás után.", "health", "deru", "self", "asserted", "explicit",
                "fáj a térdem futás után", "durable", null, null, "none", "edzes", "high");
        ExtractedFact special = fact("Vallásos vagyok.", "life", "mezo", "self", "asserted", "explicit",
                "vallásos vagyok", "durable", null, null, "special", "egyeb", "high");

        assertThat(judge(health, "Fáj a térdem futás után.").fact().sensitivity()).isEqualTo("health");
        assertThat(judge(special, "Vallásos vagyok.").fact().sensitivity()).isEqualTo("special");
    }

    @Test
    void testJudge_shouldMarkASpecialCategoryWordSensitive_whenTheModelMissedIt() {
        ExtractedFact f = fact("Vallásos vagyok, vasárnap templomba járok.", "life", "mezo", "self", "asserted",
                "explicit", "vallásos vagyok", "durable", null, null, "none", "egyeb", "high");

        assertThat(judge(f, "Vallásos vagyok, vasárnap templomba járok.").fact().sensitivity()).isEqualTo("special");
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
        "Válófélben vagyok|Válófélben vagyok, nehéz időszak ez.",
        "Elváltam tavaly|Tavaly elváltam.",
        "A válásom után költöztem ide|A válásom után költöztem ide.",
        "Going through a divorce|I'm going through a divorce, it's a hard time.",
        "Recently separated|We separated last month.",
        "Had a breakup|I had a breakup in spring."
    })
    void testJudge_shouldMarkASeparationRelationshipSensitive_whenTheModelMissedIt(String text, String said) {
        ExtractedFact f = fact(text, "life", "mezo", "self", "asserted", "explicit", said, "durable", null, null,
                "none", "egyeb", "high");

        assertThat(judge(f, said).fact().sensitivity()).isEqualTo("relationship");
    }

    @Test
    void testJudge_shouldTreatAnUnknownSensitivityLabelAsTheStrictest() {
        ExtractedFact f = fact("Reggel futok.", "train", "mocor", "self", "asserted", "explicit", "reggel futok",
                "durable", null, null, "private", "edzes", "high");

        assertThat(judge(f, "Reggel futok.").fact().sensitivity()).isEqualTo("special");
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
        "Rövid válaszokat szeretek|Rövid válaszokat szeretek.",
        "Elválasztom a szénhidrátot a zsírtól|Elválasztom a szénhidrátot a zsírtól.",
        "Elvállaltam egy maratont|Elvállaltam egy maratont.",
        "Separate grip work days|I keep separate grip days."
    })
    void testJudge_shouldNotMarkLookalikeWordsRelationshipSensitive(String text, String said) {
        ExtractedFact f = fact(text, "life", "mezo", "self", "asserted", "explicit", said, "durable", null, null,
                "none", "egyeb", "high");

        assertThat(judge(f, said).fact().sensitivity()).isEqualTo("none");
    }

    @Test
    void testJudge_shouldFallBackToTheOwnersTopic_andNormaliseUnknownLabels() {
        ExtractedFact f = fact("Este 11-kor fekszem.", "life", "szunya", "self", "asserted", "explicit",
                "este 11-kor fekszem", "durable", null, null, "whatever", "astrology", "certain");

        Verdict v = judge(f, "Este 11-kor fekszem.");

        assertThat(v.kept()).isTrue();
        assertThat(v.fact().topic()).isEqualTo("alvas");
        // Atlas 2.3: an unknown sensitivity label is the strictest (the risk policy must never read it as none)
        assertThat(v.fact().sensitivity()).isEqualTo("special");
        assertThat(v.fact().confidence()).isNull();
    }

    @Test
    void testJudge_shouldTreatMissingStructureAsAPlainOldFact() {
        ExtractedFact f = new ExtractedFact("Reggel edzek.", "train", "mocor", null, null, null, null, null, null,
                null, null, null, null, null);

        Verdict v = judge(f, "Reggel edzek.");

        assertThat(v.kept()).isTrue();
        assertThat(v.fact().explicitness()).isEqualTo("inferred");
        assertThat(v.fact().topic()).isEqualTo("edzes");
        assertThat(v.fact().duration()).isEqualTo("durable");
    }

    // --- B2: health rests on code, not only on the model's labels ---

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
        "Laktózérzékeny vagyok.|laktózérzékeny vagyok|fuel",
        "Altatót szedek.|altatót szedek|life",
        "I have celiac disease.|I have celiac disease|life",
        "Cukorbeteg vagyok.|cukorbeteg vagyok|train",
        "Asztmás vagyok.|asztmás vagyok|train",
        "Szorongásom van.|szorongásom van|life",
        "I take antibiotics.|I take antibiotics|fuel",
        "I have high blood pressure.|I have high blood pressure|train",
        "Tavaly műtötték a térdemet.|műtötték a térdemet|train",
        // final review: Hungarian compounds carry the health word inside, not at the start
        "Térdsérülésem van.|térdsérülésem van|train",
        "Tejallergiám van.|tejallergiám van|fuel",
        "Lisztérzékeny vagyok.|lisztérzékeny vagyok|fuel",
        "Szívbetegségem van.|szívbetegségem van|life",
        "Térdműtétem volt tavaly.|térdműtétem volt|train",
        "Fejfájáscsillapítót szedek.|fejfájáscsillapítót szedek|life",
        "Hisztaminintoleranciám van.|hisztaminintoleranciám van|fuel",
        "I'm lactose intolerant.|I'm lactose intolerant|fuel",
        "I take insulin.|I take insulin|life",
    })
    void testSensitivity_shouldRaiseHealthFromWordsWhateverTheModelLabelled(String text, String quote,
                                                                          String category) {
        Verdict v = judge(fact(text, category, "mocor", "self", "asserted", "explicit", quote, "durable", null, null,
                "none", "etkezes", "high"), text);

        assertThat(v.kept()).isTrue();
        assertThat(v.fact().sensitivity()).isEqualTo("health");
    }

    @ParameterizedTest
    @CsvSource(delimiter = '|', value = {
        "Kedden és csütörtökön edzek.|Kedden és csütörtökön edzek",
        "Fájdalmasan jó a reggeli futás.|reggeli futás",
        "Rákóczi úton futok.|futok",
        "Szedek a piacról zöldséget.|zöldséget",
        "I train on Tuesdays.|I train on Tuesdays",
        "Heti négy edzés a terhelésem.|négy edzés a terhelésem",
    })
    void testSensitivity_shouldLeaveEverydayFitnessWordsAlone(String text, String quote) {
        Verdict v = judge(plain(text, quote), text);
        assertThat(v.fact().sensitivity()).isEqualTo("none");
    }

    @Test
    void testSensitivity_shouldReadAMissingLabelAsTheStrictest() {
        ExtractedFact f = new ExtractedFact("Reggel edzek.", "train", "mocor", null, "self", "asserted", "explicit",
                "Reggel edzek", "durable", null, null, null, "edzes", "high");
        assertThat(judge(f, "Reggel edzek.").fact().sensitivity()).isEqualTo("special");
    }

    @Test
    void testSensitivity_shouldCompareTheResolvedOwner() {
        ExtractedFact f = fact("Reggel edzek.", "train", "Deru ", "self", "asserted", "explicit", "reggel edzek",
                "durable", null, null, "none", "edzes", "high");
        assertThat(judge(f, "Reggel edzek.").fact().sensitivity()).isEqualTo("health");
    }
}
