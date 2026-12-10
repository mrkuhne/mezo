package io.mrkuhne.mezo.feature.character.service;

import io.mrkuhne.mezo.feature.character.config.CharacterCouncilProperties;
import io.mrkuhne.mezo.feature.character.entity.CharacterClaimEntity;
import io.mrkuhne.mezo.feature.character.entity.CharacterDimensionEntity;
import io.mrkuhne.mezo.feature.character.repository.CharacterClaimRepository;
import io.mrkuhne.mezo.feature.character.repository.CharacterDimensionRepository;
import java.time.Instant;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * Claim ageing for the nightly council (mezo-r36n9.344). Claims used to live forever: decay only
 * re-ranked them, so the "Szakértők" view kept showing September opinions. Each night a few ACTIVE
 * claims untouched for {@code staleClaimDays} go back to their expert as supplemental evidence; the
 * normal propose → cross-talk → verdict pipeline then keeps, lowers (DOWN), rewrites (REVISE) or
 * retires (RETIRE) them. The owner is not asked. A claim is stamped {@code reviewed_at} once its
 * review is published, so a kept claim waits another full period before it comes back.
 */
@Component
@RequiredArgsConstructor
public class StaleClaimReview {

    private static final String FALLBACK_EXPERT = "drill";
    private static final ZoneId ZONE = ZoneId.of("Europe/Budapest");

    private final CharacterClaimRepository claims;
    private final CharacterDimensionRepository dimensions;
    private final CharacterCouncilProperties properties;

    public List<CharacterClaimEntity> due(UUID owner, Instant now) {
        if (properties.staleClaimsPerNight() == 0) return List.of();
        return claims.findStaleForReview(owner, now.minus(properties.staleClaimDays(), ChronoUnit.DAYS),
                properties.staleClaimsPerNight());
    }

    public List<ExpertEvidence> evidence(UUID owner, List<CharacterClaimEntity> due) {
        if (due.isEmpty()) return List.of();
        Map<UUID, String> dimensionKeys = dimensions.findByCreatedBy(owner).stream()
                .collect(Collectors.toMap(CharacterDimensionEntity::getId, CharacterDimensionEntity::getKey));
        return due.stream().map(claim -> new ExpertEvidence(expertFor(claim, dimensionKeys.get(claim.getDimensionId())),
                List.of(line(claim)), List.of(claim.getId().toString()))).toList();
    }

    @Transactional
    public void markReviewed(UUID owner, Collection<UUID> claimIds, Instant at) {
        if (!claimIds.isEmpty()) claims.markReviewed(owner, claimIds, at);
    }

    /** The expert owning the claim's chapter; else its proposer when that is a team expert; else Drill. */
    static String expertFor(CharacterClaimEntity claim, String dimensionKey) {
        Map<String, String> byDimension = CharacterExpertCatalog.EXPERTS.stream().collect(Collectors.toMap(
                CharacterExpertCatalog.Expert::primaryDimensionKey, CharacterExpertCatalog.Expert::key, (a, b) -> a));
        if (dimensionKey != null && byDimension.containsKey(dimensionKey)) return byDimension.get(dimensionKey);
        boolean teamExpert = CharacterExpertCatalog.EXPERTS.stream()
                .map(CharacterExpertCatalog.Expert::key).anyMatch(k -> k.equals(claim.getProposedBy()));
        return teamExpert ? claim.getProposedBy() : FALLBACK_EXPERT;
    }

    static String line(CharacterClaimEntity claim) {
        String since = claim.getUpdatedAt().atZone(ZONE).toLocalDate().toString();
        return "Felülvizsgálandó régi állítás [" + claim.getId() + "] (bizalom " + claim.getConfidence()
                + ", utolsó változás: " + since + "): " + claim.getText()
                + " — Ez régóta nem kapott friss megerősítést. Eszközzel nézd meg a mostani adatokat. "
                + "Ha elavult vagy már nem igaz (például megszűnt dologról szól), javasolj RETIRE-t; "
                + "ha a friss adat már nem támasztja alá, DOWN-t; ha pontosítani kell, REVISE-t; "
                + "ha a friss adat megerősíti, UP-ot. Ez nem új bizonyíték, hanem felülvizsgálat.";
    }

    static List<UUID> ids(List<CharacterClaimEntity> due) {
        return due.stream().map(CharacterClaimEntity::getId).toList();
    }
}
