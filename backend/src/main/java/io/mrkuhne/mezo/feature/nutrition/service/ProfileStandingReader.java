package io.mrkuhne.mezo.feature.nutrition.service;

import io.mrkuhne.mezo.feature.biometrics.profile.entity.BiometricProfileEntity;
import io.mrkuhne.mezo.feature.biometrics.profile.repository.BiometricProfileRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import io.mrkuhne.mezo.feature.nutrition.repository.SensitivityProfileRepository;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Who he is and what he must not eat, for {@link StandingType#PROFILE} (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class ProfileStandingReader implements StandingReader {

    private final BiometricProfileRepository profiles;
    private final SensitivityProfileRepository sensitivities;

    @Override
    public StandingType type() {
        return StandingType.PROFILE;
    }

    @Override
    @Transactional(readOnly = true)
    public List<StandingFact> read(UUID user, LocalDate asOf) {
        List<StandingFact> facts = new ArrayList<>();
        profiles.findByCreatedByAndDeletedFalse(user)
            .ifPresent(p -> facts.add(StandingFact.of(StandingType.PROFILE, p.getId(), body(p, asOf))));
        sensitivities.findByCreatedByAndDeletedFalse(user).ifPresent(p -> p.getItems().forEach(s ->
            facts.add(new StandingFact(StandingType.PROFILE, p.getId(),
                "ételérzékenység: " + s.key() + " (" + level(s.level()) + ")", s.note()))));
        return facts;
    }

    private static String body(BiometricProfileEntity p, LocalDate asOf) {
        List<String> parts = new ArrayList<>();
        if (p.getHeightCm() != null) {
            parts.add(HuText.num(p.getHeightCm()) + " cm");
        }
        if (p.getBirthDate() != null) {
            parts.add(ChronoUnit.YEARS.between(p.getBirthDate(), asOf) + " év");
        }
        parts.add("M".equals(p.getSex()) ? "férfi" : "nő");
        return String.join(", ", parts);
    }

    private static String level(SensitivityLevel level) {
        return switch (level) {
            case ALLERGY -> "allergia";
            case INTOLERANCE -> "intolerancia";
            case AVOID -> "kerülöm";
        };
    }
}
