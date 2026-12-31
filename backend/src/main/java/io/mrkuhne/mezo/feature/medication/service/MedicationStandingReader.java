package io.mrkuhne.mezo.feature.medication.service;

import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import io.mrkuhne.mezo.feature.medication.entity.MedicationEntity;
import io.mrkuhne.mezo.feature.medication.repository.MedicationRepository;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The medication in use and where its cycle stands, for {@link StandingType#MEDICATION} (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class MedicationStandingReader implements StandingReader {

    private final MedicationRepository medications;
    private final MedicationCycleService cycles;

    @Override
    public StandingType type() {
        return StandingType.MEDICATION;
    }

    @Override
    @Transactional(readOnly = true)
    public List<StandingFact> read(UUID user, LocalDate asOf) {
        return medications.findFirstByCreatedByAndActiveTrueAndDeletedFalse(user)
            .map(m -> List.of(StandingFact.of(StandingType.MEDICATION, m.getId(), headline(user, m, asOf))))
            .orElse(List.of());
    }

    private String headline(UUID user, MedicationEntity m, LocalDate asOf) {
        var cycle = cycles.derive(user, m, asOf);
        String dose = m.getDefaultDose() == null ? ""
            : ", " + HuText.num(m.getDefaultDose()) + (m.getDoseUnit() == null ? "" : " " + m.getDoseUnit());
        return m.getName() + dose + (cycle.cycleDay() == 0 ? ", még nincs rögzített adag"
            : ", a ciklus " + cycle.cycleDay() + ". napja (" + cycle.phaseLabel() + ")");
    }
}
