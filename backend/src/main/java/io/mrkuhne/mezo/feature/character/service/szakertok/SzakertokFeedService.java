package io.mrkuhne.mezo.feature.character.service.szakertok;

import io.mrkuhne.mezo.api.dto.SzakertokCard;
import io.mrkuhne.mezo.api.dto.SzakertokOpinion;
import io.mrkuhne.mezo.api.dto.SzakertokPage;
import io.mrkuhne.mezo.api.dto.SzakertokToday;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.character.entity.CharacterClaimEntity;
import io.mrkuhne.mezo.feature.character.entity.CharacterSzakertokDayEntity;
import io.mrkuhne.mezo.feature.character.repository.CharacterClaimRepository;
import io.mrkuhne.mezo.feature.character.repository.CharacterSzakertokDayRepository;
import io.mrkuhne.mezo.feature.character.service.szakertok.SzakertokCardPicker.Candidates;
import io.mrkuhne.mezo.feature.character.service.szakertok.SzakertokCardPicker.Pick;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;

/**
 * The feed behind the Ma „Szakértők” row and the „Boop szakértői” page (mezo-r36n9.362). S1 fills the „Így van?”
 * question (an expert opinion, kind CONFIRM) and the quiet fallback (RECORD); the experiment and prediction kinds
 * arrive in later slices through the same pick.
 *
 * <p>The day's pick is stored ({@code character_szakertok_day}) so it stays put across refetches: answering the opinion
 * must not make the next-oldest opinion appear in its place. Deliberately NOT {@code @Transactional}: the unique
 * (owner, day) row can race between two fetches, and the loser re-reads instead of poisoning a transaction.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.CHARACTER_SWITCH, havingValue = "true")
public class SzakertokFeedService {

    public static final ZoneId ZONE = ZoneId.of("Europe/Budapest");
    /** An answered opinion is not asked again for this long. */
    static final int REASK_GAP_DAYS = 60;
    private static final int PAGE_OPINIONS = 20;
    /** The expert key of cards no single expert owns (the quiet fallback) — the client draws Boop's own sky for it. */
    private static final String BOOP = "boop";

    private final AppUserRepository users;
    private final CharacterClaimRepository claims;
    private final CharacterSzakertokDayRepository days;

    public SzakertokToday today(UUID owner) {
        return today(owner, LocalDate.now(ZONE));
    }

    SzakertokToday today(UUID owner, LocalDate day) {
        List<CharacterClaimEntity> active = shownOpinions(owner);
        if (!available(owner)) {
            return SzakertokToday.builder().available(false).day(day).cards(List.of()).build();
        }
        Optional<CharacterSzakertokDayEntity> row = days.findByCreatedByAndDay(owner, day);
        if (row.isEmpty()) {
            row = pickAndStore(owner, day);
        }
        SzakertokCard card = row.flatMap(r -> toCard(owner, r, day)).orElseGet(() -> recordCard(active.size()));
        return SzakertokToday.builder().available(true).day(day).cards(List.of(card)).build();
    }

    public SzakertokPage page(UUID owner) {
        boolean available = available(owner);
        List<CharacterClaimEntity> opinions = available ? shownOpinions(owner) : List.of();
        return SzakertokPage.builder()
                .available(available)
                .experts(SzakertokCatalog.SHOWN)
                .opinionCount(opinions.size())
                .closed(List.of())
                .records(List.of())
                .opinions(opinions.stream().limit(PAGE_OPINIONS).map(c -> SzakertokOpinion.builder()
                        .claimId(c.getId()).expertKey(c.getProposedBy()).text(c.getText()).build()).toList())
                .build();
    }

    /** Premium account and the council has produced at least one opinion. */
    private boolean available(UUID owner) {
        boolean premium = users.findById(owner).map(u -> u.isPremium()).orElse(false);
        return premium && !claims.findByCreatedByAndStatusOrderByConfidenceDesc(owner, "ACTIVE").isEmpty();
    }

    /** ACTIVE, not sensitive, by one of the shown experts — the opinions the owner may see, most confident first. */
    private List<CharacterClaimEntity> shownOpinions(UUID owner) {
        return claims.findByCreatedByAndStatusOrderByConfidenceDesc(owner, "ACTIVE").stream()
                .filter(c -> !Boolean.TRUE.equals(c.getSensitive()) && SzakertokCatalog.shown(c.getProposedBy()))
                .toList();
    }

    private Optional<CharacterSzakertokDayEntity> pickAndStore(UUID owner, LocalDate day) {
        Optional<CharacterClaimEntity> confirm = claims.findAskable(owner,
                Instant.now().minus(REASK_GAP_DAYS, ChronoUnit.DAYS), SzakertokCatalog.SHOWN, 1).stream().findFirst();
        Optional<Pick> pick = SzakertokCardPicker.pick(new Candidates(
                Optional.empty(), Optional.empty(), Optional.empty(), Optional.empty(), confirm));
        if (pick.isEmpty()) {
            return Optional.empty();
        }
        CharacterSzakertokDayEntity row = new CharacterSzakertokDayEntity();
        row.setCreatedBy(owner);
        row.setDay(day);
        row.setKind(pick.get().kind());
        row.setRefId(pick.get().refId());
        row.setExpertKey(pick.get().expertKey());
        try {
            return Optional.of(days.saveAndFlush(row));
        } catch (DataIntegrityViolationException raced) {
            return days.findByCreatedByAndDay(owner, day);
        }
    }

    private Optional<SzakertokCard> toCard(UUID owner, CharacterSzakertokDayEntity row, LocalDate day) {
        if (!SzakertokCardPicker.CONFIRM.equals(row.getKind()) || row.getRefId() == null) {
            return Optional.empty();
        }
        return claims.findByIdAndCreatedBy(row.getRefId(), owner).map(claim -> SzakertokCard.builder()
                .kind(SzakertokCard.KindEnum.CONFIRM)
                .expertKey(claim.getProposedBy())
                .claimId(claim.getId())
                .title("Boop · " + SzakertokCatalog.yours(claim.getProposedBy()) + " szerint")
                .body(claim.getText())
                .answered(claim.getAnsweredAt() != null
                        && claim.getAnsweredAt().atZone(ZONE).toLocalDate().equals(day))
                .build());
    }

    private SzakertokCard recordCard(int opinionCount) {
        return SzakertokCard.builder()
                .kind(SzakertokCard.KindEnum.RECORD)
                .expertKey(BOOP)
                .answered(false)
                .title("Hét szakértő figyel rád")
                .body(opinionCount + " véleményük van rólad")
                .build();
    }
}
