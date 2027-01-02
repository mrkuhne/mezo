package io.mrkuhne.mezo.feature.fuel.service;

import io.mrkuhne.mezo.feature.fuel.entity.ProtocolEntity;
import io.mrkuhne.mezo.feature.fuel.entity.ProtocolItemEntity;
import io.mrkuhne.mezo.feature.fuel.repository.ProtocolItemRepository;
import io.mrkuhne.mezo.feature.fuel.repository.ProtocolRepository;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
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

/** What he takes and when, one line per product, for {@link StandingType#PROTOCOL} (mezo-r36n9.585). */
@Service
@RequiredArgsConstructor
public class ProtocolStandingReader implements StandingReader {

    private static final String ACTIVE = "active";
    private static final String SKIP = "skip";
    private static final Map<String, String> WHEN = Map.of("wake", "ébredéskor", "breakfast", "reggelinél",
        "pre_workout", "edzés előtt", "post_workout", "edzés után", "lunch", "ebédnél", "dinner", "vacsoránál",
        "evening", "este", "bedtime", "lefekvéskor");

    private final ProtocolRepository protocols;
    private final ProtocolItemRepository items;
    private final PantryItemRepository pantryItems;

    @Override
    public StandingType type() {
        return StandingType.PROTOCOL;
    }

    @Override
    @Transactional(readOnly = true)
    public List<StandingFact> read(UUID user, LocalDate asOf) {
        List<ProtocolItemEntity> rows = protocols.findByCreatedByAndStatusAndDeletedFalse(user, ACTIVE)
            .map(ProtocolEntity::getId).map(items::findByProtocolIdAndDeletedFalseOrderByItemOrderAsc)
            .orElse(List.of());
        if (rows.isEmpty()) {
            return List.of();
        }
        Map<UUID, String> names = pantryItems.findAllWithCatalogByIdIn(rows.stream()
                .map(ProtocolItemEntity::getPantryItemId).collect(Collectors.toSet())).stream()
            .collect(Collectors.toMap(PantryItemEntity::getId, p -> p.getCatalog().getName()));
        return rows.stream().map(r -> StandingFact.of(StandingType.PROTOCOL, r.getId(),
            line(names.getOrDefault(r.getPantryItemId(), "törölt készítmény"), r))).toList();
    }

    private static String line(String name, ProtocolItemEntity r) {
        StringBuilder b = new StringBuilder(name);
        if (r.getDose() != null && !r.getDose().isBlank()) {
            b.append(", ").append(r.getDose().strip());
        }
        if (WHEN.containsKey(String.valueOf(r.getSlotKey()))) {
            b.append(", ").append(WHEN.get(r.getSlotKey()));
        }
        String rest = r.getRestDayFallback();
        if (SKIP.equals(rest)) {
            b.append(" (pihenőnapon kimarad)");
        } else if (rest != null && WHEN.containsKey(rest)) {
            b.append(" (pihenőnapon ").append(WHEN.get(rest)).append(')');
        }
        return b.toString();
    }
}
