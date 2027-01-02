package io.mrkuhne.mezo.feature.fuel.service;

import io.mrkuhne.mezo.feature.fuel.entity.SupplementIntakeEntity;
import io.mrkuhne.mezo.feature.fuel.repository.SupplementIntakeRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.Measure;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.lifelog.service.OwnerClock;
import io.mrkuhne.mezo.feature.pantry.entity.PantryItemEntity;
import io.mrkuhne.mezo.feature.pantry.repository.PantryItemRepository;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The supplements taken on a day as facts (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class SupplementFactReader implements FactReader {

    private final SupplementIntakeRepository intakes;
    private final PantryItemRepository pantryItems;
    private final OwnerClock ownerClock;

    @Override
    public FactType type() {
        return FactType.SUPPLEMENT;
    }

    @Override
    @Transactional(readOnly = true)
    public List<LifeFact> read(UUID user, LocalDate from, LocalDate to) {
        List<SupplementIntakeEntity> rows =
            intakes.findByCreatedByAndTakenDateBetweenAndDeletedFalseOrderByTakenDateAscTakenAtAsc(user, from, to);
        Map<UUID, String> names = rows.isEmpty() ? Map.of()
            : pantryItems.findAllWithCatalogByIdIn(rows.stream().map(SupplementIntakeEntity::getPantryItemId)
                    .collect(Collectors.toSet())).stream()
                .collect(Collectors.toMap(PantryItemEntity::getId, p -> p.getCatalog().getName()));
        return rows.stream().map(r -> LifeFact.of(FactType.SUPPLEMENT, r.getId(), r.getTakenDate())
            .at(ownerClock.timeOf(r.getTakenAt()))
            .headline("Étrend-kiegészítő: " + names.getOrDefault(r.getPantryItemId(), "törölt készítmény")
                + (r.getDose() == null || r.getDose().isBlank() ? "" : ", " + r.getDose().strip()))
            .note(r.getNote())
            .measure(Measure.COUNT, 1)
            .recordedAt(r.getCreatedAt())
            .build()).toList();
    }
}
