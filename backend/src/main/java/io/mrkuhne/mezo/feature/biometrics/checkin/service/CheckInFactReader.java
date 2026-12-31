package io.mrkuhne.mezo.feature.biometrics.checkin.service;

import io.mrkuhne.mezo.feature.biometrics.checkin.entity.CheckInEntity;
import io.mrkuhne.mezo.feature.biometrics.checkin.entity.CheckInSnapshotEntity;
import io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInRepository;
import io.mrkuhne.mezo.feature.biometrics.checkin.repository.CheckInSnapshotRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.time.LocalDate;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The check-ins of a day as facts (mezo-r36n9.585): the answers in {@link CheckInText}'s wording, the own words apart. */
@Service
@RequiredArgsConstructor
public class CheckInFactReader implements FactReader {

    private final CheckInRepository checkIns;
    private final CheckInSnapshotRepository snapshots;

    @Override
    public FactType type() {
        return FactType.CHECK_IN;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        List<CheckInEntity> rows = checkIns.findByCreatedByAndDeletedFalseAndDateBetween(user, from, to).stream()
            .filter(c -> !CheckInText.render(c).isBlank() || c.getNote() != null && !c.getNote().isBlank())
            .sorted(Comparator.comparing(CheckInEntity::getDate).thenComparing(CheckInEntity::getSlotTime)).toList();
        Map<UUID, CheckInSnapshotEntity> watch = rows.isEmpty() ? Map.of()
            : snapshots.findByCheckInIdIn(rows.stream().map(CheckInEntity::getId).toList()).stream()
                .collect(Collectors.toMap(CheckInSnapshotEntity::getCheckInId, Function.identity(), (a, b) -> a));
        return rows.stream().map(c -> fact(c, watch.get(c.getId()))).toList();
    }

    private static LifeFact fact(CheckInEntity c, CheckInSnapshotEntity watch) {
        String answers = CheckInText.render(c);
        String measured = CheckInText.snapshotLine(watch);
        return LifeFact.of(FactType.CHECK_IN, c.getId(), c.getDate())
            .at(HuText.clock(c.getSlotTime()))
            .headline(answers.isBlank() ? "Bejelentkezés" : "Bejelentkezés: " + answers)
            .detail(measured.isBlank() ? "" : "az óra ekkor: " + measured)
            .note(c.getNote())
            .measure(Measure.ENERGY, c.getEnergy()).measure(Measure.MOOD, c.getMood())
            .measure(Measure.STRESS, c.getStress()).measure(Measure.BODY, c.getBody())
            .measure(Measure.MENTAL, c.getMental()).measure(Measure.RESTED, c.getRested())
            .measure(Measure.SORENESS, c.getSoreness())
            .measure(Measure.PAIN, Boolean.FALSE.equals(c.getPain()) ? Integer.valueOf(0) : c.getPainIntensity())
            .measure(Measure.MOTIVATION, c.getMotivation()).measure(Measure.HUNGER, c.getHunger())
            .measure(Measure.CRAVING, c.getCraving()).measure(Measure.DIGESTION, c.getDigestion())
            .measure(Measure.CONNECTION, c.getConnection()).measure(Measure.DAY_RATING, c.getDayRating())
            .recordedAt(c.getCreatedAt())
            .build();
    }
}
