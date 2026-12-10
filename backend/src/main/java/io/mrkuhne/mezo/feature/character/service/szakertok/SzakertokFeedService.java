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
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentEntity;
import io.mrkuhne.mezo.feature.proactive.service.DailyMetricReader;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;

/**
 * The feed behind the Ma „Szakértők” row and the „Boop szakértői” page (mezo-r36n9.362). S1 filled the „Így van?”
 * question (an expert opinion, kind CONFIRM) and the quiet fallback (RECORD); S2 adds the running experiment's tick
 * (always first), the finished experiment's result and the experiment offer; the prediction kinds arrive with S3
 * through the same pick.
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
    private static final int PAGE_CLOSED = 10;
    /** The expert key of cards no single expert owns (the quiet fallback) — the client draws Boop's own sky for it. */
    private static final String BOOP = "boop";

    private final AppUserRepository users;
    private final CharacterClaimRepository claims;
    private final CharacterSzakertokDayRepository days;
    /** Absent when the companion or proactive switch is off — then there are no experiments, only opinions. */
    private final ObjectProvider<CouncilExperimentService> experimentService;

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
        List<SzakertokCard> cards = new ArrayList<>();
        experiments().flatMap(c -> tickCard(owner, c, day)).ifPresent(cards::add);
        row.flatMap(r -> toCard(owner, r, day)).ifPresent(cards::add);
        if (cards.isEmpty()) {
            cards.add(recordCard(active.size()));
        }
        return SzakertokToday.builder().available(true).day(day).cards(cards).build();
    }

    public SzakertokPage page(UUID owner) {
        boolean available = available(owner);
        List<CharacterClaimEntity> opinions = available ? shownOpinions(owner) : List.of();
        return SzakertokPage.builder()
                .available(available)
                .experts(SzakertokCatalog.SHOWN)
                .opinionCount(opinions.size())
                .running(experiments().flatMap(c -> c.active(owner).map(e -> c.toDto(e, LocalDate.now(ZONE)))).orElse(null))
                .closed(experiments().map(c -> c.closed(owner, PAGE_CLOSED).stream()
                        .map(e -> c.toDto(e, LocalDate.now(ZONE))).toList()).orElse(List.of()))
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
                experiments().flatMap(c -> c.undecidedResult(owner)).map(ExperimentEntity::getId),
                Optional.empty(),
                experiments().flatMap(c -> c.offer(owner)).map(ExperimentEntity::getId),
                Optional.empty(), confirm));
        if (pick.isEmpty()) {
            return Optional.empty();
        }
        CharacterSzakertokDayEntity row = new CharacterSzakertokDayEntity();
        row.setCreatedBy(owner);
        row.setDay(day);
        row.setKind(pick.get().kind());
        row.setRefId(pick.get().refId());
        row.setExpertKey(pick.get().expertKey() != null ? pick.get().expertKey()
                : experiments().flatMap(c -> c.owned(owner, pick.get().refId())).map(ExperimentEntity::getExpertKey)
                        .orElse(null));
        try {
            return Optional.of(days.saveAndFlush(row));
        } catch (DataIntegrityViolationException raced) {
            return days.findByCreatedByAndDay(owner, day);
        }
    }

    private Optional<SzakertokCard> toCard(UUID owner, CharacterSzakertokDayEntity row, LocalDate day) {
        if (row.getRefId() == null) {
            return Optional.empty();
        }
        return switch (row.getKind()) {
            case SzakertokCardPicker.CONFIRM -> confirmCard(owner, row, day);
            case SzakertokCardPicker.EXPERIMENT_RESULT -> experiments().flatMap(c -> c.owned(owner, row.getRefId())
                    .map(e -> resultCard(e)));
            case SzakertokCardPicker.EXPERIMENT_OFFER -> experiments().flatMap(c -> c.owned(owner, row.getRefId())
                    .map(e -> offerCard(e)));
            default -> Optional.empty();   // the prediction kinds arrive with S3
        };
    }

    private Optional<SzakertokCard> confirmCard(UUID owner, CharacterSzakertokDayEntity row, LocalDate day) {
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

    /** The running experiment's tick: yesterday evening's Igen / Nem, plus the missing-measurement row when needed. */
    private Optional<SzakertokCard> tickCard(UUID owner, CouncilExperimentService c, LocalDate day) {
        return c.active(owner).filter(e -> c.tickMorning(e, day)).map(e -> {
            var dto = c.toDto(e, day);
            return SzakertokCard.builder()
                    .kind(SzakertokCard.KindEnum.TICK)
                    .expertKey(e.getExpertKey())
                    .experimentId(e.getId())
                    .title(e.getTitle())
                    .body(e.getAskText())
                    .metricLabel(dto.getMetricLabel())
                    .days(dto.getDays().stream().map(d -> SzakertokCard.DaysEnum.fromValue(d.getValue())).toList())
                    .dayIndex(dto.getDayIndex())
                    .totalDays(dto.getTotalDays())
                    .answered(c.answeredDay(e, day.minusDays(1)))
                    .ask(c.missingMeasurement(owner, e, day).orElse(null))
                    .build();
        });
    }

    /** The finished experiment waiting for Megtartom / Elengedem: „7,4 vs 6,6” and one sentence. */
    private SzakertokCard resultCard(ExperimentEntity e) {
        boolean insufficient = ExperimentResultRule.INSUFFICIENT.equals(e.getVerdict());
        return SzakertokCard.builder()
                .kind(SzakertokCard.KindEnum.EXPERIMENT_RESULT)
                .expertKey(e.getExpertKey())
                .experimentId(e.getId())
                .title(e.getTitle())
                .body(e.getOutcome())
                .metricLabel(DailyMetricReader.label(e.getMetricKey()))
                .value(insufficient ? null
                        : CouncilExperimentService.hu(e.getYesMean()) + " vs " + CouncilExperimentService.hu(e.getNoMean()))
                .verdict(e.getVerdict())
                .canExtend(insufficient && !e.isExtended() && e.getDecision() == null)
                .totalDays(e.getTotalDays())
                .answered(e.getDecision() != null || !ExperimentEntity.STATUS_COMPLETED.equals(e.getStatus()))
                .build();
    }

    /** An expert offers a 14-day experiment: Belevágok / Most nem. */
    private SzakertokCard offerCard(ExperimentEntity e) {
        return SzakertokCard.builder()
                .kind(SzakertokCard.KindEnum.EXPERIMENT_OFFER)
                .expertKey(e.getExpertKey())
                .experimentId(e.getId())
                .title(e.getTitle())
                .body(e.getHypothesis())
                .metricLabel(DailyMetricReader.label(e.getMetricKey()))
                .totalDays(e.getTotalDays())
                .answered(!ExperimentEntity.STATUS_PROPOSED.equals(e.getStatus()))
                .build();
    }

    private Optional<CouncilExperimentService> experiments() {
        return Optional.ofNullable(experimentService.getIfAvailable());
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
