package io.mrkuhne.mezo.feature.character.service;

import io.mrkuhne.mezo.feature.character.entity.CharacterClaimEntity;
import io.mrkuhne.mezo.feature.character.repository.CharacterClaimRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.Certainty;
import io.mrkuhne.mezo.feature.lifelog.fact.FindingType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFinding;
import io.mrkuhne.mezo.feature.lifelog.port.FindingReader;
import io.mrkuhne.mezo.feature.lifelog.service.OwnerClock;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * What the experts hold of him (mezo-r36n9.585, spec §5.3), the surest first. What he turned down is retired, and a
 * sensitive one is never quoted outside the experts' own pages.
 */
@Service
@RequiredArgsConstructor
public class ClaimFindingReader implements FindingReader {

    private static final String ACTIVE = "ACTIVE";

    private final CharacterClaimRepository claims;
    private final OwnerClock ownerClock;

    @Override
    public FindingType type() {
        return FindingType.CLAIM;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFinding> read(UUID user, LocalDate from, LocalDate to) {
        return claims.findByCreatedByAndStatusOrderByConfidenceDesc(user, ACTIVE).stream()
            .filter(claim -> !Boolean.TRUE.equals(claim.getSensitive()))
            .filter(claim -> !since(claim).isAfter(to) && !ownerClock.dayOf(claim.getUpdatedAt()).isBefore(from))
            .filter(claim -> claim.getValidTo() == null || !claim.getValidTo().isBefore(to))
            .map(claim -> LifeFinding.of(FindingType.CLAIM, claim.getId(), claim.getText(), "szakértők", since(claim),
                null, claim.getConfidence().compareTo(CharacterConfidenceWords.LIKELY_THRESHOLD) >= 0
                    ? Certainty.LIKELY : Certainty.OPEN))
            .toList();
    }

    private LocalDate since(CharacterClaimEntity claim) {
        return claim.getObservedFrom() == null ? ownerClock.dayOf(claim.getCreatedAt()) : claim.getObservedFrom();
    }
}
