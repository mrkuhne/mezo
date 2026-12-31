package io.mrkuhne.mezo.feature.medication.service;

import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.lifelog.service.OwnerClock;
import io.mrkuhne.mezo.feature.medication.entity.MedicationDoseEntity;
import io.mrkuhne.mezo.feature.medication.entity.MedicationEntity;
import io.mrkuhne.mezo.feature.medication.repository.MedicationDoseRepository;
import io.mrkuhne.mezo.feature.medication.repository.MedicationRepository;
import io.mrkuhne.mezo.techcore.text.HuText;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The medication doses of a day as facts (mezo-r36n9.585); the cycle day is a standing fact. */
@Service
@RequiredArgsConstructor
public class MedicationFactReader implements FactReader {

    private final MedicationDoseRepository doses;
    private final MedicationRepository medications;
    private final OwnerClock ownerClock;

    @Override
    public FactType type() {
        return FactType.MEDICATION;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        List<MedicationDoseEntity> rows =
            doses.findByCreatedByAndAdministeredDateBetweenAndDeletedFalseOrderByAdministeredDateAscAdministeredAtAsc(
                user, from, to);
        Map<UUID, MedicationEntity> byId = rows.isEmpty() ? Map.of()
            : medications.findAllById(rows.stream().map(MedicationDoseEntity::getMedicationId)
                .collect(Collectors.toSet())).stream()
                .collect(Collectors.toMap(MedicationEntity::getId, Function.identity()));
        return rows.stream().map(r -> fact(r, byId.get(r.getMedicationId()))).toList();
    }

    private LifeFact fact(MedicationDoseEntity dose, MedicationEntity medication) {
        String unit = medication == null || medication.getDoseUnit() == null ? "" : " " + medication.getDoseUnit();
        return LifeFact.of(FactType.MEDICATION, dose.getId(), dose.getAdministeredDate())
            .at(ownerClock.timeOf(dose.getAdministeredAt()))
            .headline("Gyógyszer: " + (medication == null ? "" : medication.getName() + ", ")
                + (dose.getDose() == null ? "" : HuText.num(dose.getDose()) + unit + " ") + "beadva")
            .note(dose.getNote())
            .measure(Measure.DOSE, dose.getDose())
            .recordedAt(dose.getCreatedAt())
            .build();
    }
}
