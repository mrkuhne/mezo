package io.mrkuhne.mezo.feature.character;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.CharacterClaimDto;
import io.mrkuhne.mezo.api.dto.CharacterClaimFeedbackRequest;
import io.mrkuhne.mezo.api.dto.SzakertokCard;
import io.mrkuhne.mezo.api.dto.SzakertokPage;
import io.mrkuhne.mezo.api.dto.SzakertokToday;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.entity.AppUserEntity;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.character.entity.CharacterClaimEntity;
import io.mrkuhne.mezo.feature.character.entity.CharacterDimensionEntity;
import io.mrkuhne.mezo.feature.character.entity.ClaimConfidenceHistoryEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ClaimEvidenceEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ClaimFeedbackEnvelope;
import io.mrkuhne.mezo.feature.character.repository.CharacterClaimRepository;
import io.mrkuhne.mezo.feature.character.repository.CharacterDimensionRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.UserPopulator;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;

/** HTTP-level IT for the Szakértők feed (mezo-r36n9.362 S1): {@code /api/character/szakertok[/today]}. */
class SzakertokFeedIT extends ApiIntegrationTest {

    private static final String TODAY = "/api/character/szakertok/today";
    private static final String PAGE = "/api/character/szakertok";

    @Autowired private CharacterDimensionRepository dimensionRepository;
    @Autowired private CharacterClaimRepository claimRepository;
    @Autowired private OwnerProperties ownerProperties;
    @Autowired private UserPopulator userPopulator;
    @Autowired private AppUserRepository appUserRepository;
    @Autowired private io.mrkuhne.mezo.support.populator.ExperimentPopulator experimentPopulator;
    @Autowired private io.mrkuhne.mezo.feature.proactive.repository.ExperimentRepository experimentRepository;
    @Autowired private io.mrkuhne.mezo.support.populator.SleepLogPopulator sleepLogPopulator;
    @Autowired private io.mrkuhne.mezo.support.populator.PredictionPopulator predictionPopulator;
    @Autowired private io.mrkuhne.mezo.feature.character.repository.CharacterSzakertokDayRepository dayRepository;

    /** The seeded owner, made premium unless {@code premium} is false. */
    private UUID owner(boolean premium) {
        AppUserEntity user = userPopulator.createUser(ownerProperties.ownerEmail());
        user.setPremium(premium);
        return userPopulator.save(user).getId();
    }

    private UUID dimension(UUID owner) {
        CharacterDimensionEntity entity = new CharacterDimensionEntity();
        entity.setCreatedBy(owner);
        entity.setKey("discipline");
        entity.setTitle("Fegyelem");
        entity.setKind("CORE");
        entity.setExpertKey("drill");
        return dimensionRepository.save(entity).getId();
    }

    private CharacterClaimEntity claim(UUID owner, UUID dimensionId, String expert, String text, Instant updatedAt) {
        CharacterClaimEntity entity = new CharacterClaimEntity();
        entity.setCreatedBy(owner);
        entity.setDimensionId(dimensionId);
        entity.setText(text);
        entity.setConfidence(new BigDecimal("0.60"));
        entity.setStatus("ACTIVE");
        entity.setProposedBy(expert);
        entity.setEvidence(new ClaimEvidenceEnvelope(List.of()));
        entity.setSensitive(false);
        entity.setUserFeedback(new ClaimFeedbackEnvelope(List.of()));
        entity.setConfidenceHistory(new ClaimConfidenceHistoryEnvelope(List.of()));
        entity.setUpdatedAt(updatedAt);
        return claimRepository.save(entity);
    }

    /** The day's pick without the always-last WAITING signal card (it is not part of the one-card pick). */
    private static List<SzakertokCard> picked(List<SzakertokCard> cards) {
        return cards.stream().filter(c -> c.getKind() != SzakertokCard.KindEnum.WAITING).toList();
    }

    private static Instant daysAgo(int days) {
        return Instant.now().minus(days, ChronoUnit.DAYS);
    }

    @Test
    void testToday_shouldBeUnavailable_whenNotPremium() {
        UUID owner = owner(false);
        claim(owner, dimension(owner), "edzo", "Reggel erősebb.", daysAgo(5));

        SzakertokToday today = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class);

        assertThat(today.getAvailable()).isFalse();
        assertThat(today.getCards()).isEmpty();
    }

    @Test
    void testToday_shouldBeUnavailable_whenCouncilNeverRan() {
        owner(true);

        SzakertokToday today = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class);

        assertThat(today.getAvailable()).isFalse();
        assertThat(today.getCards()).isEmpty();
    }

    @Test
    void testToday_shouldAskOldestUnansweredOpinion() {
        UUID owner = owner(true);
        UUID dim = dimension(owner);
        claim(owner, dim, "edzo", "Közepes.", daysAgo(5));
        CharacterClaimEntity oldest = claim(owner, dim, "szomnologus", "A legrégebbi.", daysAgo(20));
        claim(owner, dim, "doki", "Új.", daysAgo(1));

        SzakertokToday today = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class);

        assertThat(today.getAvailable()).isTrue();
        assertThat(picked(today.getCards())).singleElement().satisfies(card -> {
            assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.CONFIRM);
            assertThat(card.getClaimId()).isEqualTo(oldest.getId());
            assertThat(card.getExpertKey()).isEqualTo("szomnologus");
            assertThat(card.getTitle()).isEqualTo("Boop · a Szomnológusod szerint");
            assertThat(card.getBody()).isEqualTo("A legrégebbi.");
            assertThat(card.getAnswered()).isFalse();
        });
    }

    @Test
    void testToday_shouldSkipSensitiveAndRecentlyAnswered() {
        UUID owner = owner(true);
        UUID dim = dimension(owner);
        CharacterClaimEntity sensitive = claim(owner, dim, "pszichologus", "Érzékeny.", daysAgo(30));
        sensitive.setSensitive(true);
        claimRepository.save(sensitive);
        CharacterClaimEntity recent = claim(owner, dim, "edzo", "Nemrég válaszolt.", daysAgo(29));
        recent.setAnsweredAt(daysAgo(59));
        claimRepository.save(recent);
        CharacterClaimEntity old = claim(owner, dim, "doki", "Rég válaszolt.", daysAgo(28));
        old.setAnsweredAt(daysAgo(61));
        claimRepository.save(old);

        SzakertokToday today = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class);

        assertThat(picked(today.getCards())).singleElement()
                .satisfies(card -> assertThat(card.getClaimId()).isEqualTo(old.getId()));
    }

    @Test
    void testToday_shouldKeepAnsweredPick_whenRefetchedSameDay() {
        UUID owner = owner(true);
        UUID dim = dimension(owner);
        CharacterClaimEntity first = claim(owner, dim, "edzo", "Az első.", daysAgo(10));
        claim(owner, dim, "doki", "A második.", daysAgo(5));
        HttpHeaders headers = ownerAuthHeaders();

        SzakertokToday before = getForBody(TODAY, headers, HttpStatus.OK, SzakertokToday.class);
        assertThat(before.getCards().get(0).getClaimId()).isEqualTo(first.getId());

        postForBody("/api/character/claim/" + first.getId() + "/feedback",
                CharacterClaimFeedbackRequest.builder().kind(CharacterClaimFeedbackRequest.KindEnum.TALAL).build(),
                headers, HttpStatus.OK, CharacterClaimDto.class);

        SzakertokToday after = getForBody(TODAY, headers, HttpStatus.OK, SzakertokToday.class);
        assertThat(picked(after.getCards())).singleElement().satisfies(card -> {
            assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.CONFIRM);
            assertThat(card.getClaimId()).isEqualTo(first.getId());
            assertThat(card.getAnswered()).isTrue();
        });
    }

    @Test
    void testToday_shouldShowRecordFallback_whenNothingToAsk() {
        UUID owner = owner(true);
        UUID dim = dimension(owner);
        CharacterClaimEntity answered = claim(owner, dim, "edzo", "Már megválaszolt.", daysAgo(10));
        answered.setAnsweredAt(daysAgo(3));
        claimRepository.save(answered);

        SzakertokToday today = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class);

        assertThat(today.getAvailable()).isTrue();
        assertThat(picked(today.getCards())).singleElement().satisfies(card -> {
            assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.RECORD);
            assertThat(card.getTitle()).isEqualTo("Hét szakértő figyel rád");
            assertThat(card.getBody()).isEqualTo("1 véleményük van rólad");
        });
    }

    @Test
    void testPage_shouldListOpinionsWithoutSensitiveOrSkeptic() {
        UUID owner = owner(true);
        UUID dim = dimension(owner);
        claim(owner, dim, "edzo", "Látható.", daysAgo(3));
        claim(owner, dim, "szkeptikus", "A Szkeptikus megjegyzése.", daysAgo(3));
        CharacterClaimEntity sensitive = claim(owner, dim, "pszichologus", "Érzékeny.", daysAgo(3));
        sensitive.setSensitive(true);
        claimRepository.save(sensitive);

        SzakertokPage page = getForBody(PAGE, ownerAuthHeaders(), HttpStatus.OK, SzakertokPage.class);

        assertThat(page.getAvailable()).isTrue();
        assertThat(page.getExperts()).hasSize(7);
        assertThat(page.getOpinionCount()).isEqualTo(1);
        assertThat(page.getOpinions()).singleElement()
                .satisfies(o -> assertThat(o.getText()).isEqualTo("Látható."));
    }

    @Test
    void testPage_shouldNotLeak_whenOtherUser() {
        UUID owner = owner(true);
        claim(owner, dimension(owner), "edzo", "Csak az övé.", daysAgo(3));
        RegisteredUser other = registerUser("Masik");
        AppUserEntity otherUser = appUserRepository.findById(other.id()).orElseThrow();
        otherUser.setPremium(true);
        appUserRepository.save(otherUser);

        SzakertokPage page = getForBody(PAGE, other.headers(), HttpStatus.OK, SzakertokPage.class);
        SzakertokToday today = getForBody(TODAY, other.headers(), HttpStatus.OK, SzakertokToday.class);

        assertThat(page.getOpinions()).isEmpty();
        assertThat(page.getOpinionCount()).isZero();
        assertThat(today.getCards()).isEmpty();
    }

    // ---------------------------------------------------------------- S2: experiments

    private static final java.time.LocalDate NOW = java.time.LocalDate.now(java.time.ZoneId.of("Europe/Budapest"));

    private io.mrkuhne.mezo.feature.proactive.entity.ExperimentEntity completed(UUID owner, String verdict) {
        var e = experimentPopulator.council(owner, "szomnologus", "sleep_quality", "up", NOW.minusDays(16));
        e.setStatus("completed");
        e.setVerdict(verdict);
        if ("insufficient".equals(verdict)) {
            e.setYesMean(new BigDecimal("8.00"));
            e.setNoMean(new BigDecimal("6.00"));
            e.setYesDays((short) 4);
            e.setNoDays((short) 9);
            e.setOutcome("Kevés adat: 4 Igen és 9 Nem nap volt mérve.");
        } else {
            e.setYesMean(new BigDecimal("7.40"));
            e.setNoMean(new BigDecimal("6.60"));
            e.setYesDays((short) 9);
            e.setNoDays((short) 5);
            e.setOutcome("A te adataidban az Igen napokon alvásminőség átlag 7,4 volt, a Nem napokon 6,6.");
        }
        return experimentRepository.saveAndFlush(e);
    }

    @Test
    void testToday_shouldPutTickFirst_andStillOnePick() {
        UUID owner = owner(true);
        UUID dim = dimension(owner);
        claim(owner, dim, "edzo", "Reggel erősebb.", daysAgo(5));
        var running = experimentPopulator.council(owner, "szomnologus", "sleep_quality", "up", NOW.minusDays(5));

        SzakertokToday today = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class);

        assertThat(today.getCards()).extracting(SzakertokCard::getKind)
                .containsExactly(SzakertokCard.KindEnum.TICK, SzakertokCard.KindEnum.CONFIRM);
        SzakertokCard tick = today.getCards().getFirst();
        assertThat(tick.getExperimentId()).isEqualTo(running.getId());
        assertThat(tick.getDayIndex()).isEqualTo(5);
        assertThat(tick.getTotalDays()).isEqualTo(14);
        assertThat(tick.getBody()).isEqualTo("Képernyő nélkül voltál 22:30 után tegnap?");
        assertThat(tick.getAnswered()).isFalse();
        assertThat(tick.getDays()).hasSize(14);
        assertThat(tick.getDays().get(4)).isEqualTo(SzakertokCard.DaysEnum.PENDING);
    }

    @Test
    void testToday_shouldShowResultBeforeOffer() {
        UUID owner = owner(true);
        claim(owner, dimension(owner), "edzo", "Reggel erősebb.", daysAgo(5));
        var result = completed(owner, "better");
        experimentPopulator.council(owner, "edzo", "energy", "up", null);

        SzakertokToday today = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class);

        assertThat(picked(today.getCards())).singleElement().satisfies(card -> {
            assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.EXPERIMENT_RESULT);
            assertThat(card.getExperimentId()).isEqualTo(result.getId());
            assertThat(card.getAnswered()).isFalse();
        });
    }

    @Test
    void testToday_valueUsesDecimalComma() {
        UUID owner = owner(true);
        claim(owner, dimension(owner), "edzo", "Reggel erősebb.", daysAgo(5));
        completed(owner, "better");

        SzakertokCard card = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class)
                .getCards().getFirst();

        assertThat(card.getValue()).isEqualTo("7,4 vs 6,6");
        assertThat(card.getVerdict()).isEqualTo("better");
        assertThat(card.getCanExtend()).isFalse();
    }

    @Test
    void testToday_insufficientResultOffersExtend_withoutBigValue() {
        UUID owner = owner(true);
        claim(owner, dimension(owner), "edzo", "Reggel erősebb.", daysAgo(5));
        completed(owner, "insufficient");

        SzakertokCard card = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class)
                .getCards().getFirst();

        assertThat(card.getValue()).isNull();
        assertThat(card.getCanExtend()).isTrue();
    }

    @Test
    void testToday_offerStaysAnswered_afterAccepting() {
        UUID owner = owner(true);
        claim(owner, dimension(owner), "edzo", "Reggel erősebb.", daysAgo(5));
        var offer = experimentPopulator.council(owner, "szomnologus", "sleep_quality", "up", null);
        SzakertokCard shown = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class)
                .getCards().getFirst();
        assertThat(shown.getKind()).isEqualTo(SzakertokCard.KindEnum.EXPERIMENT_OFFER);
        assertThat(shown.getMetricLabel()).isEqualTo("alvásminőség");
        assertThat(shown.getAnswered()).isFalse();

        postForBody("/api/character/szakertok/experiment/" + offer.getId() + "/decision",
                io.mrkuhne.mezo.api.dto.SzakertokExperimentDecisionRequest.builder()
                        .decision(io.mrkuhne.mezo.api.dto.SzakertokExperimentDecisionRequest.DecisionEnum.ACCEPT).build(),
                ownerAuthHeaders(), HttpStatus.OK, io.mrkuhne.mezo.api.dto.SzakertokExperiment.class);

        SzakertokToday again = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class);
        assertThat(picked(again.getCards())).singleElement().satisfies(card -> {
            assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.EXPERIMENT_OFFER);
            assertThat(card.getAnswered()).isTrue();
        });
    }

    @Test
    void testToday_tickAnswered_afterPut() {
        UUID owner = owner(true);
        var running = experimentPopulator.council(owner, "szomnologus", "sleep_quality", "up", NOW.minusDays(5));
        claim(owner, dimension(owner), "edzo", "Reggel erősebb.", daysAgo(5));

        putForBody("/api/character/szakertok/experiment/" + running.getId() + "/day/" + NOW.minusDays(1),
                io.mrkuhne.mezo.api.dto.SzakertokTickRequest.builder().did(true).build(), ownerAuthHeaders(),
                HttpStatus.OK, io.mrkuhne.mezo.api.dto.SzakertokExperiment.class);

        SzakertokCard tick = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class)
                .getCards().getFirst();
        assertThat(tick.getKind()).isEqualTo(SzakertokCard.KindEnum.TICK);
        assertThat(tick.getAnswered()).isTrue();
        assertThat(tick.getDays().get(4)).isEqualTo(SzakertokCard.DaysEnum.DONE);
    }

    @Test
    void testToday_tickAsksMissingMeasurement_andStopsAfterValue() {
        UUID owner = owner(true);
        var running = experimentPopulator.council(owner, "szomnologus", "sleep_quality", "up", NOW.minusDays(5));
        claim(owner, dimension(owner), "edzo", "Reggel erősebb.", daysAgo(5));

        SzakertokCard tick = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class)
                .getCards().getFirst();
        assertThat(tick.getAsk()).isNotNull();
        assertThat(tick.getAsk().getMetric()).isEqualTo(io.mrkuhne.mezo.api.dto.SzakertokAsk.MetricEnum.SLEEP_QUALITY);
        assertThat(tick.getAsk().getInput()).isEqualTo(io.mrkuhne.mezo.api.dto.SzakertokAsk.InputEnum.SCALE);
        assertThat(tick.getAsk().getDay()).isEqualTo(NOW);

        putForBody("/api/character/szakertok/experiment/" + running.getId() + "/day/" + NOW.minusDays(1),
                io.mrkuhne.mezo.api.dto.SzakertokTickRequest.builder().value(new BigDecimal("8")).build(),
                ownerAuthHeaders(), HttpStatus.OK, io.mrkuhne.mezo.api.dto.SzakertokExperiment.class);

        SzakertokCard after = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class)
                .getCards().getFirst();
        assertThat(after.getAsk()).isNull();
        assertThat(after.getAnswered()).isFalse();   // the value alone is not the Igen / Nem
    }

    @Test
    void testToday_tickAsksForHours_whenSleepHoursMeasured_andNothingWhenPresent() {
        UUID owner = owner(true);
        experimentPopulator.council(owner, "szomnologus", "sleep_avg", "up", NOW.minusDays(5));
        claim(owner, dimension(owner), "edzo", "Reggel erősebb.", daysAgo(5));

        SzakertokCard tick = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class)
                .getCards().getFirst();
        assertThat(tick.getAsk().getInput()).isEqualTo(io.mrkuhne.mezo.api.dto.SzakertokAsk.InputEnum.HOURS);

        sleepLogPopulator.createSleepLog(owner, NOW, new BigDecimal("7.0"), 6);

        assertThat(getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class)
                .getCards().getFirst().getAsk()).isNull();
    }

    @Test
    void testPage_listsRunningAndClosed() {
        UUID owner = owner(true);
        claim(owner, dimension(owner), "edzo", "Reggel erősebb.", daysAgo(5));
        var closed = completed(owner, "better");
        closed.setDecision("kept");
        experimentRepository.saveAndFlush(closed);
        var running = experimentPopulator.council(owner, "edzo", "energy", "up", NOW.minusDays(2));

        SzakertokPage page = getForBody(PAGE, ownerAuthHeaders(), HttpStatus.OK, SzakertokPage.class);

        assertThat(page.getRunning().getId()).isEqualTo(running.getId());
        assertThat(page.getClosed()).singleElement().satisfies(e -> {
            assertThat(e.getId()).isEqualTo(closed.getId());
            assertThat(e.getDecision()).isEqualTo("kept");
            assertThat(e.getYesMean()).isEqualByComparingTo("7.40");
        });
    }

    // ---------------------------------------------------------------- predictions and records (S3)

    /** An owner with one answered opinion, so the council "ran" and nothing is left to ask. */
    private UUID ownerWithQuietCouncil() {
        UUID owner = owner(true);
        CharacterClaimEntity answered = claim(owner, dimension(owner), "edzo", "Már megválaszolt.", daysAgo(10));
        answered.setAnsweredAt(daysAgo(3));
        claimRepository.save(answered);
        return owner;
    }

    @Test
    void testToday_predictionResultShownOnce() {
        UUID owner = ownerWithQuietCouncil();
        for (int i = 0; i < 4; i++) {
            predictionPopulator.resolved(owner, "edzo", true, daysAgo(20 + i));
        }
        var fresh = predictionPopulator.resolved(owner, "edzo", false, Instant.now());

        SzakertokToday today = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class);

        assertThat(picked(today.getCards())).singleElement().satisfies(card -> {
            assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.PREDICTION_RESULT);
            assertThat(card.getPredictionId()).isEqualTo(fresh.getId());
            assertThat(card.getExpertKey()).isEqualTo("edzo");
            assertThat(card.getTitle()).isEqualTo("Boop · az Edződ jóslata");
            assertThat(card.getValue()).isEqualTo("Nem jött be");
            assertThat(card.getNote()).isEqualTo("mért: 6,1 óra");
            assertThat(card.getRecent()).containsExactly(true, true, true, true, false);
            assertThat(card.getTotal()).isEqualTo(5);
            assertThat(card.getHits()).isEqualTo(4);
        });
        // the same card on a refetch the same day; and never again on a later day (a day row of the past is the proof)
        assertThat(picked(getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class).getCards()))
                .singleElement().satisfies(card -> assertThat(card.getPredictionId()).isEqualTo(fresh.getId()));
        dayRepository.findAll().forEach(row -> {
            row.setDay(row.getDay().minusDays(1));
            dayRepository.saveAndFlush(row);
        });
        assertThat(picked(getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class).getCards()))
                .singleElement().satisfies(card -> assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.RECORD));
    }

    @Test
    void testToday_newPredictionCard_withDeadline() {
        UUID owner = ownerWithQuietCouncil();
        var p = predictionPopulator.expert(owner, "szomnologus", "sleep_avg", "lt", "6.5",
                java.time.LocalDate.now(java.time.ZoneId.of("Europe/Budapest")).plusDays(1));

        SzakertokToday today = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class);

        assertThat(picked(today.getCards())).singleElement().satisfies(card -> {
            assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.PREDICTION_NEW);
            assertThat(card.getPredictionId()).isEqualTo(p.getId());
            assertThat(card.getTitle()).isEqualTo("Boop · a Szomnológusod jósol");
            assertThat(card.getBody()).isEqualTo("Holnap kevesebbet alszol.");
            assertThat(card.getValue()).isEqualTo("< 6,5");
            assertThat(card.getMetricLabel()).isEqualTo("óra alvás");
            assertThat(card.getNote()).isEqualTo("Holnapután reggel kiderül.");
        });
    }

    @Test
    void testToday_resultComesBeforeNewPrediction() {
        UUID owner = ownerWithQuietCouncil();
        predictionPopulator.expert(owner, "edzo", "sleep_avg", "lt", "6.5",
                java.time.LocalDate.now(java.time.ZoneId.of("Europe/Budapest")).plusDays(1));
        var resolved = predictionPopulator.resolved(owner, "doki", true, Instant.now());

        SzakertokToday today = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class);

        assertThat(picked(today.getCards())).singleElement().satisfies(card -> {
            assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.PREDICTION_RESULT);
            assertThat(card.getPredictionId()).isEqualTo(resolved.getId());
            assertThat(card.getValue()).isEqualTo("Bejött");
        });
    }

    @Test
    void testRecords_percentNull_whenFewerThanTen() {
        UUID owner = ownerWithQuietCouncil();
        for (int i = 0; i < 9; i++) {
            predictionPopulator.resolved(owner, "edzo", i < 6, daysAgo(30 - i));
        }

        SzakertokPage nine = getForBody(PAGE, ownerAuthHeaders(), HttpStatus.OK, SzakertokPage.class);

        assertThat(nine.getRecords()).singleElement().satisfies(r -> {
            assertThat(r.getExpertKey()).isEqualTo("edzo");
            assertThat(r.getTotal()).isEqualTo(9);
            assertThat(r.getHits()).isEqualTo(6);
            assertThat(r.getPercent()).isNull();
            assertThat(r.getRecent()).hasSize(9);
        });

        predictionPopulator.resolved(owner, "edzo", true, daysAgo(1));

        SzakertokPage ten = getForBody(PAGE, ownerAuthHeaders(), HttpStatus.OK, SzakertokPage.class);

        assertThat(ten.getRecords()).singleElement().satisfies(r -> {
            assertThat(r.getTotal()).isEqualTo(10);
            assertThat(r.getHits()).isEqualTo(7);
            assertThat(r.getPercent()).isEqualTo(70);
        });
    }

    @Test
    void testRecords_expiredNotCounted() {
        UUID owner = ownerWithQuietCouncil();
        predictionPopulator.resolved(owner, "edzo", true, daysAgo(30));
        predictionPopulator.expired(owner, "edzo", daysAgo(29));
        predictionPopulator.expired(owner, "doki", daysAgo(29));

        SzakertokPage page = getForBody(PAGE, ownerAuthHeaders(), HttpStatus.OK, SzakertokPage.class);

        assertThat(page.getRecords()).singleElement().satisfies(r -> {
            assertThat(r.getExpertKey()).isEqualTo("edzo");
            assertThat(r.getTotal()).isEqualTo(1);
            assertThat(r.getHits()).isEqualTo(1);
        });
    }

    @Test
    void testToday_recordFallbackUsesBestExpert() {
        UUID owner = ownerWithQuietCouncil();
        for (int i = 0; i < 5; i++) {
            predictionPopulator.resolved(owner, "edzo", i != 2, daysAgo(30 - i));
        }
        predictionPopulator.resolved(owner, "doki", true, daysAgo(30));
        predictionPopulator.resolved(owner, "doki", true, daysAgo(29));

        SzakertokToday today = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class);

        assertThat(picked(today.getCards())).singleElement().satisfies(card -> {
            assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.RECORD);
            assertThat(card.getExpertKey()).isEqualTo("edzo");
            assertThat(card.getTitle()).isEqualTo("Edző mérlege: 4/5 bejött");
            assertThat(card.getRecent()).containsExactly(true, true, false, true, true);
        });
    }

    @Test
    void testRecords_otherUsersNotLeaked() {
        UUID owner = ownerWithQuietCouncil();
        UUID other = userPopulator.createUser("szak-other@test.local").getId();
        predictionPopulator.resolved(other, "edzo", true, Instant.now());

        SzakertokPage page = getForBody(PAGE, ownerAuthHeaders(), HttpStatus.OK, SzakertokPage.class);

        assertThat(page.getRecords()).isEmpty();
        assertThat(picked(getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class).getCards()))
                .singleElement().satisfies(card -> assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.RECORD));
    }

    @Test
    void testToday_shouldShowOpenOfferBeforeOlderPredictionResult_thenTheResultOnceOfferIsGone() {
        UUID owner = ownerWithQuietCouncil();
        var result = predictionPopulator.resolved(owner, "edzo", true, daysAgo(2));
        var offer = experimentPopulator.council(owner, "edzo", "energy", "up", null);

        SzakertokToday first = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class);

        assertThat(picked(first.getCards())).singleElement().satisfies(card -> {
            assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.EXPERIMENT_OFFER);
            assertThat(card.getExperimentId()).isEqualTo(offer.getId());
        });
        // the offer is answered (a real „Most nem”): the result was not lost
        offer.setStatus("dismissed");
        experimentRepository.saveAndFlush(offer);
        dayRepository.findAll().forEach(row -> {
            row.setDay(row.getDay().minusDays(1));
            dayRepository.saveAndFlush(row);
        });

        SzakertokToday second = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class);

        assertThat(picked(second.getCards())).singleElement().satisfies(card -> {
            assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.PREDICTION_RESULT);
            assertThat(card.getPredictionId()).isEqualTo(result.getId());
        });
    }

    @Autowired private io.mrkuhne.mezo.feature.character.service.szakertok.SzakertokFeedService feed;
    @Autowired private org.springframework.jdbc.core.JdbcTemplate jdbc;

    @Test
    void testToday_shouldPickAgainOnce_whenStoredPickPredatesTheDailyJob() {
        UUID owner = owner(true);
        UUID dim = dimension(owner);
        claim(owner, dim, "edzo", "Reggel erősebb.", daysAgo(20));
        java.time.ZoneId zone = java.time.ZoneId.of("Europe/Budapest");
        java.time.LocalDate day = java.time.LocalDate.now(zone);
        Instant at0400 = day.atTime(4, 0).atZone(zone).toInstant();
        Instant at0500 = day.atTime(5, 0).atZone(zone).toInstant();
        Instant at0600 = day.atTime(6, 0).atZone(zone).toInstant();

        // 04:00: before the job (05:40) — the opinion question is picked and stored
        assertThat(picked(feed.today(owner, day, at0400).getCards())).singleElement()
                .satisfies(card -> assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.CONFIRM));
        jdbc.update("update character_szakertok_day set created_at = ?", java.sql.Timestamp.from(at0400));
        // the job then made an offer
        var offer = experimentPopulator.council(owner, "edzo", "energy", "up", null);

        // 05:00: still before the job time — the stored pick stays
        assertThat(picked(feed.today(owner, day, at0500).getCards())).singleElement()
                .satisfies(card -> assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.CONFIRM));
        // 06:00: the job time has passed since the pick — picked once more, now with the offer
        assertThat(picked(feed.today(owner, day, at0600).getCards())).singleElement().satisfies(card -> {
            assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.EXPERIMENT_OFFER);
            assertThat(card.getExperimentId()).isEqualTo(offer.getId());
        });
        // and that pick is stored now (created after the job time): it stays
        assertThat(picked(feed.today(owner, day, at0600).getCards())).singleElement()
                .satisfies(card -> assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.EXPERIMENT_OFFER));
    }

    @Test
    void testToday_waitingCardLast_whenCoverageLow_andPageCarriesDataStatus() {
        UUID owner = owner(true);
        claim(owner, dimension(owner), "edzo", "Reggel erősebb.", daysAgo(5));
        sleepLogPopulator.createSleepLog(owner, NOW.minusDays(1), new BigDecimal("7.0"), 6);
        sleepLogPopulator.createSleepLog(owner, NOW.minusDays(2), new BigDecimal("6.5"), 5);

        var cards = getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class).getCards();

        assertThat(cards).hasSize(2);
        assertThat(cards.get(0).getKind()).isEqualTo(SzakertokCard.KindEnum.CONFIRM);
        SzakertokCard waiting = cards.getLast();
        assertThat(waiting.getKind()).isEqualTo(SzakertokCard.KindEnum.WAITING);
        assertThat(waiting.getTitle()).isEqualTo("Boop · a kísérlet és a jóslat adatra vár");
        assertThat(waiting.getValue()).isEqualTo("2/10");
        assertThat(waiting.getBody()).contains("legalább 10 napnyi").contains("Most a legtöbb: 2 nap alvás.");
        assertThat(waiting.getDataStatus().getMetrics()).extracting("key", "covered")
                .containsExactly(org.assertj.core.api.Assertions.tuple(
                                io.mrkuhne.mezo.api.dto.SzakertokDataMetric.KeyEnum.SLEEP_AVG, 2),
                        org.assertj.core.api.Assertions.tuple(
                                io.mrkuhne.mezo.api.dto.SzakertokDataMetric.KeyEnum.SLEEP_QUALITY, 2),
                        org.assertj.core.api.Assertions.tuple(
                                io.mrkuhne.mezo.api.dto.SzakertokDataMetric.KeyEnum.ENERGY, 0));
        assertThat(dayRepository.findAll()).noneMatch(r -> "WAITING".equals(r.getKind()));

        var status = getForBody(PAGE, ownerAuthHeaders(), HttpStatus.OK, SzakertokPage.class).getDataStatus();
        assertThat(status.getNeeded()).isEqualTo(10);
        assertThat(status.getWaiting()).isTrue();
        assertThat(status.getMetrics()).hasSize(3);
    }

    @Test
    void testToday_noWaitingCard_whenAnExperimentRuns() {
        UUID owner = owner(true);
        claim(owner, dimension(owner), "edzo", "Reggel erősebb.", daysAgo(5));
        experimentPopulator.council(owner, "szomnologus", "sleep_quality", "up", NOW.minusDays(5));

        assertThat(getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class).getCards())
                .noneMatch(c -> c.getKind() == SzakertokCard.KindEnum.WAITING);
    }

    @Test
    void testToday_readyCard_whenCoverageReached_tellsWhenTheJobProposes() {
        UUID owner = owner(true);
        claim(owner, dimension(owner), "edzo", "Reggel erősebb.", daysAgo(5));
        for (int d = 1; d <= 10; d++) {
            sleepLogPopulator.createSleepLog(owner, NOW.minusDays(d), new BigDecimal("7.0"), 6);
        }
        java.time.ZoneId zone = java.time.ZoneId.of("Europe/Budapest");

        // after the job time (05:40): it proposes tomorrow morning
        SzakertokCard ready = feed.today(owner, NOW, NOW.atTime(9, 0).atZone(zone).toInstant()).getCards().getLast();
        assertThat(ready.getKind()).isEqualTo(SzakertokCard.KindEnum.WAITING);
        assertThat(ready.getReady()).isTrue();
        assertThat(ready.getTitle()).isEqualTo("Boop · holnap reggel érkezik");
        assertThat(ready.getValue()).isEqualTo("Az első kísérlet és jóslat úton van");
        assertThat(ready.getBody()).isEqualTo(
                "Holnap reggel 6 óra körül egy szakértő javasol egy kéthetes kísérletet, és tesz egy jóslatot.");
        assertThat(ready.getDataStatus().getWaiting()).isFalse();
        // before the job time: this morning
        SzakertokCard early = feed.today(owner, NOW, NOW.atTime(5, 0).atZone(zone).toInstant()).getCards().getLast();
        assertThat(early.getTitle()).isEqualTo("Boop · ma reggel érkezik");
        assertThat(early.getBody()).startsWith("Ma reggel 6 óra körül");
        // over HTTP it is the last card too, and the page says the data is enough
        assertThat(getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class).getCards().getLast())
                .satisfies(c -> assertThat(c.getReady()).isTrue());
        var status = getForBody(PAGE, ownerAuthHeaders(), HttpStatus.OK, SzakertokPage.class).getDataStatus();
        assertThat(status.getWaiting()).isFalse();
    }

    @Test
    void testToday_waitingCardIsNotReady_andNoStatusCard_whenAPredictionIsPending() {
        UUID owner = owner(true);
        claim(owner, dimension(owner), "edzo", "Reggel erősebb.", daysAgo(5));
        sleepLogPopulator.createSleepLog(owner, NOW.minusDays(1), new BigDecimal("7.0"), 6);
        assertThat(getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class).getCards().getLast())
                .satisfies(c -> {
                    assertThat(c.getKind()).isEqualTo(SzakertokCard.KindEnum.WAITING);
                    assertThat(c.getReady()).isFalse();
                });

        predictionPopulator.expert(owner, "szomnologus", "sleep_avg", "lt", "6.5", NOW.plusDays(1));
        assertThat(getForBody(TODAY, ownerAuthHeaders(), HttpStatus.OK, SzakertokToday.class).getCards())
                .noneMatch(c -> c.getKind() == SzakertokCard.KindEnum.WAITING);
    }

    @Test
    void testPage_listsPendingThenResolvedPredictions() {
        UUID owner = ownerWithQuietCouncil();
        var pending = predictionPopulator.expert(owner, "szomnologus", "sleep_avg", "lt", "6.5", NOW.plusDays(1));
        var older = predictionPopulator.resolved(owner, "edzo", true, daysAgo(3));
        var newer = predictionPopulator.resolved(owner, "doki", false, daysAgo(1));

        var list = getForBody(PAGE, ownerAuthHeaders(), HttpStatus.OK, SzakertokPage.class).getPredictions();

        assertThat(list).extracting("id").containsExactly(pending.getId(), newer.getId(), older.getId());
        assertThat(list.get(0)).satisfies(p -> {
            assertThat(p.getStatus()).isEqualTo(io.mrkuhne.mezo.api.dto.SzakertokPrediction.StatusEnum.PENDING);
            assertThat(p.getExpertKey()).isEqualTo("szomnologus");
            assertThat(p.getSentence()).isEqualTo("Holnap kevesebbet alszol.");
            assertThat(p.getValue()).isEqualTo("< 6,5");
            assertThat(p.getMetricLabel()).isEqualTo("óra alvás");
            assertThat(p.getNote()).isEqualTo("Holnapután reggel kiderül.");
        });
        assertThat(list.get(1).getStatus()).isEqualTo(io.mrkuhne.mezo.api.dto.SzakertokPrediction.StatusEnum.MISS);
        assertThat(list.get(1).getNote()).isEqualTo("mért: 6,1 óra");
        assertThat(list.get(2).getStatus()).isEqualTo(io.mrkuhne.mezo.api.dto.SzakertokPrediction.StatusEnum.HIT);
    }

    // ---------------------------------------------------------------- Boop's weekly predictions (mezo-r36n9.457)

    @Autowired private io.mrkuhne.mezo.feature.proactive.repository.PredictionRepository predictionRepository;
    @Autowired private io.mrkuhne.mezo.support.populator.FeedbackPopulator feedbackPopulator;

    private static final java.time.ZoneId BUDAPEST = java.time.ZoneId.of("Europe/Budapest");
    /** A fixed Monday, so the weekly day does not depend on the day the suite runs. */
    private static final java.time.LocalDate WMON = java.time.LocalDate.of(2026, 12, 7);
    private static final java.time.LocalDate THIS_MONDAY =
            NOW.with(java.time.temporal.TemporalAdjusters.previousOrSame(java.time.DayOfWeek.MONDAY));

    private static Instant at(java.time.LocalDate day, int hour, int minute) {
        return day.atTime(hour, minute).atZone(BUDAPEST).toInstant();
    }

    private io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity weeklyAt(UUID owner, java.time.LocalDate week,
            String metric, String op, String target, String baseline, Instant generated) {
        var p = predictionPopulator.weekly(owner, week, metric, op, target, baseline);
        p.setGeneratedAt(generated);
        return predictionRepository.saveAndFlush(p);
    }

    private io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity legacyResolved(UUID owner, java.time.LocalDate week,
            Instant at) {
        var p = predictionPopulator.prediction(owner, week, "sleep_avg", "up",
                io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity.STATUS_VALIDATED);
        p.setActual("átlag 7.0 h vs 6.0 h (+1.0)");
        p.setResolvedAt(at);
        return predictionRepository.saveAndFlush(p);
    }

    @Test
    void testPage_weeklyFirstAsBoop() {
        UUID owner = ownerWithQuietCouncil();
        var expert = predictionPopulator.expert(owner, "szomnologus", "sleep_avg", "lt", "6.5", NOW.plusDays(1));
        var weekly = predictionPopulator.weekly(owner, THIS_MONDAY, "sleep_avg", "gt", "7.00", "6.90");

        var list = getForBody(PAGE, ownerAuthHeaders(), HttpStatus.OK, SzakertokPage.class).getPredictions();

        assertThat(list).extracting("id").containsExactly(weekly.getId(), expert.getId());
        assertThat(list.get(0)).satisfies(p -> {
            assertThat(p.getExpertKey()).isEqualTo("boop");
            assertThat(p.getWeekly()).isTrue();
            assertThat(p.getStatus()).isEqualTo(io.mrkuhne.mezo.api.dto.SzakertokPrediction.StatusEnum.PENDING);
            assertThat(p.getSentence()).isEqualTo("A heti alvásátlagod 7 óra fölött lesz.");
            assertThat(p.getValue()).isEqualTo("> 7");
            assertThat(p.getMetricLabel()).isEqualTo("óra alvás · heti átlag");
            assertThat(p.getBaseline()).isEqualTo("múlt héten 6,9");
            assertThat(p.getNote()).isEqualTo("hétfő reggel kiderül");
            assertThat(p.getFeedback()).isNull();
        });
        assertThat(list.get(1).getWeekly()).isFalse();
    }

    @Test
    void testPage_hidesLegacyAndExpired() {
        UUID owner = ownerWithQuietCouncil();
        predictionPopulator.prediction(owner, THIS_MONDAY, "sleep_avg", "up",
                io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity.STATUS_PENDING);
        legacyResolved(owner, THIS_MONDAY.minusDays(7), daysAgo(1));
        var expired = predictionPopulator.weekly(owner, THIS_MONDAY.minusDays(14), "sleep_avg", "gt", "7.00", "6.90");
        expired.setStatus(io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity.STATUS_EXPIRED);
        expired.setResolvedAt(daysAgo(2));
        predictionRepository.saveAndFlush(expired);

        assertThat(getForBody(PAGE, ownerAuthHeaders(), HttpStatus.OK, SzakertokPage.class).getPredictions()).isEmpty();
    }

    @Test
    void testPage_feedbackEchoed() {
        UUID owner = ownerWithQuietCouncil();
        var rated = predictionPopulator.weeklyResolved(owner, THIS_MONDAY.minusDays(7), true, daysAgo(1));
        var expertOld = predictionPopulator.resolved(owner, "edzo", false, daysAgo(3));
        feedbackPopulator.createVerdict(owner, "prediction", rated.getId(), "up", null);

        var list = getForBody(PAGE, ownerAuthHeaders(), HttpStatus.OK, SzakertokPage.class).getPredictions();

        assertThat(list).extracting("id").containsExactly(rated.getId(), expertOld.getId());
        assertThat(list.get(0)).satisfies(p -> {
            assertThat(p.getStatus()).isEqualTo(io.mrkuhne.mezo.api.dto.SzakertokPrediction.StatusEnum.HIT);
            assertThat(p.getNote()).isEqualTo("7,1 óra lett");
            assertThat(p.getFeedback()).isEqualTo(io.mrkuhne.mezo.api.dto.SzakertokPrediction.FeedbackEnum.UP);
        });
        assertThat(list.get(1).getFeedback()).isNull();
    }

    @Test
    void testRecords_boopFromNumberBasedOnly() {
        UUID owner = ownerWithQuietCouncil();
        predictionPopulator.weeklyResolved(owner, THIS_MONDAY.minusDays(7), true, daysAgo(1));
        predictionPopulator.weeklyResolved(owner, THIS_MONDAY.minusDays(14), false, daysAgo(8));
        for (int i = 0; i < 3; i++) {
            legacyResolved(owner, THIS_MONDAY.minusDays(21 + 7 * i), daysAgo(15 + 7 * i));
        }
        predictionPopulator.resolved(owner, "edzo", true, daysAgo(2));

        var records = getForBody(PAGE, ownerAuthHeaders(), HttpStatus.OK, SzakertokPage.class).getRecords();

        assertThat(records).extracting("expertKey").containsExactly("boop", "edzo");
        assertThat(records.get(0)).satisfies(r -> {
            assertThat(r.getTotal()).isEqualTo(2);
            assertThat(r.getHits()).isEqualTo(1);
            assertThat(r.getRecent()).containsExactly(false, true);
        });
    }

    @Test
    void testToday_weeklyCardOnWeeklyDay() {
        UUID owner = ownerWithQuietCouncil();
        var result = predictionPopulator.weeklyResolved(owner, WMON.minusDays(7), true, at(WMON, 6, 15));
        feedbackPopulator.createVerdict(owner, "prediction", result.getId(), "down", null);
        var first = weeklyAt(owner, WMON, "sleep_avg", "gt", "7.00", "6.90", at(WMON, 6, 30));
        weeklyAt(owner, WMON, "training_volume", "gt", "3", "3", at(WMON, 6, 31));
        experimentPopulator.council(owner, "edzo", "energy", "up", null);   // an offer: WEEKLY still comes first

        assertThat(picked(feed.today(owner, WMON, at(WMON, 7, 0)).getCards())).singleElement().satisfies(card -> {
            assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.WEEKLY);
            assertThat(card.getExpertKey()).isEqualTo("boop");
            assertThat(card.getAnswered()).isFalse();
            assertThat(card.getResult()).satisfies(r -> {
                assertThat(r.getPredictionId()).isEqualTo(result.getId());
                assertThat(r.getHit()).isTrue();
                assertThat(r.getNote()).isEqualTo("7,1 óra lett");
                assertThat(r.getSentence()).isEqualTo("A heti alvásátlagod 7 óra fölött lesz.");
                assertThat(r.getFeedback()).isEqualTo(io.mrkuhne.mezo.api.dto.SzakertokWeeklyHalf.FeedbackEnum.DOWN);
            });
            assertThat(card.getPrediction()).satisfies(p -> {
                assertThat(p.getPredictionId()).isEqualTo(first.getId());
                assertThat(p.getValue()).isEqualTo("> 7");
                assertThat(p.getMetricLabel()).isEqualTo("óra alvás · heti átlag");
                assertThat(p.getBaseline()).isEqualTo("múlt héten 6,9");
                assertThat(p.getNote()).isEqualTo("hétfő reggel kiderül");
                assertThat(p.getHit()).isNull();
            });
            assertThat(card.getMore()).isEqualTo(1);
        });
    }

    @Test
    void testToday_noResultHalf_whenLastWeekLegacyOnly() {
        UUID owner = ownerWithQuietCouncil();
        legacyResolved(owner, WMON.minusDays(7), at(WMON, 6, 15));
        weeklyAt(owner, WMON, "sleep_avg", "gt", "7.00", "6.90", at(WMON, 6, 30));

        assertThat(picked(feed.today(owner, WMON, at(WMON, 7, 0)).getCards())).singleElement().satisfies(card -> {
            assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.WEEKLY);
            assertThat(card.getResult()).isNull();
            assertThat(card.getPrediction()).isNotNull();
            assertThat(card.getMore()).isNull();
        });
    }

    @Test
    void testToday_noWeeklyCard_dayAfter() {
        UUID owner = ownerWithQuietCouncil();
        predictionPopulator.weeklyResolved(owner, WMON.minusDays(7), true, at(WMON, 6, 15));
        weeklyAt(owner, WMON, "sleep_avg", "gt", "7.00", "6.90", at(WMON, 6, 30));

        assertThat(feed.today(owner, WMON.plusDays(1), at(WMON.plusDays(1), 7, 0)).getCards())
                .noneMatch(c -> c.getKind() == SzakertokCard.KindEnum.WEEKLY);
    }

    @Test
    void testToday_repicksAfterGeneration() {
        UUID owner = owner(true);
        claim(owner, dimension(owner), "edzo", "Reggel erősebb.", daysAgo(20));

        // 06:00: no weekly prediction yet — the opinion question is the day's pick
        assertThat(picked(feed.today(owner, WMON, at(WMON, 6, 0)).getCards())).singleElement()
                .satisfies(card -> assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.CONFIRM));
        weeklyAt(owner, WMON, "sleep_avg", "gt", "7.00", "6.90", at(WMON, 6, 30));
        // the next read after the 06:30 generation shows the weekly card instead
        assertThat(picked(feed.today(owner, WMON, at(WMON, 6, 45)).getCards())).singleElement()
                .satisfies(card -> assertThat(card.getKind()).isEqualTo(SzakertokCard.KindEnum.WEEKLY));
    }
}
