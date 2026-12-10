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
        assertThat(today.getCards()).singleElement().satisfies(card -> {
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

        assertThat(today.getCards()).singleElement()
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
        assertThat(after.getCards()).singleElement().satisfies(card -> {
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
        assertThat(today.getCards()).singleElement().satisfies(card -> {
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
}
