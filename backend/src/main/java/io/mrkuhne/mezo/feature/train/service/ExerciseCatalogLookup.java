package io.mrkuhne.mezo.feature.train.service;

import io.mrkuhne.mezo.feature.train.entity.ExerciseSetEntity;
import io.mrkuhne.mezo.feature.train.repository.ExerciseCatalogRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseRepository;
import io.mrkuhne.mezo.feature.train.repository.ExerciseSetRepository;
import java.math.BigDecimal;
import java.text.Normalizer;
import java.util.Collection;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The exercise catalogue as the chat sees it (mezo-r36n9.449): every exercise it may put on a custom workout, a name
 * lookup, and his last working weight per exercise. Read-only.
 */
@Service
@RequiredArgsConstructor
public class ExerciseCatalogLookup {

    /** One catalogue exercise: {@code type} compound|isolation|plyo, {@code equipment} machine|cable|barbell|… */
    public record Entry(UUID id, String name, String muscle, String type, String equipment) {}

    private final ExerciseCatalogRepository catalog;
    private final ExerciseRepository exercises;
    private final ExerciseSetRepository sets;

    /** Every exercise (deleted ones never), by muscle then name. */
    @Transactional(readOnly = true)
    public List<Entry> all() {
        return catalog.findAllByOrderByMuscleAscNameAsc().stream()
            .map(c -> new Entry(c.getId(), c.getName(), c.getMuscle(), c.getType(), c.getEquipment()))
            .toList();
    }

    /** The exercises whose name is {@code name} (case, accents and punctuation ignored); several when it is ambiguous. */
    public static List<Entry> named(List<Entry> all, String name) {
        String key = key(name);
        List<Entry> exact = all.stream().filter(e -> key(e.name()).equals(key)).toList();
        if (!exact.isEmpty() || key.isEmpty()) {
            return exact;
        }
        return all.stream().filter(e -> key(e.name()).contains(key) || key.contains(key(e.name()))).toList();
    }

    /** His last completed working-set weight per catalogue exercise; an exercise he never did with a weight is absent. */
    @Transactional(readOnly = true)
    public Map<UUID, BigDecimal> lastWorkingWeights(UUID owner, Collection<UUID> catalogIds) {
        Set<UUID> wanted = new HashSet<>(catalogIds);
        Map<UUID, UUID> catalogOfRow = new HashMap<>();
        for (ExerciseRepository.ExerciseIdentityRow r : exercises.findIdentityRowsIncludingDeleted(owner)) {
            if (r.getCatalogId() != null && wanted.contains(r.getCatalogId())) {
                catalogOfRow.put(r.getId(), r.getCatalogId());
            }
        }
        Map<UUID, BigDecimal> out = new HashMap<>();
        if (catalogOfRow.isEmpty()) {
            return out;
        }
        // newest completed workout first, so the first weight seen per exercise is the last one he lifted
        for (ExerciseSetEntity s : sets.findCompletedWorkingHistory(owner, List.copyOf(catalogOfRow.keySet()))) {
            if (s.getWeightKg() != null && s.getWeightKg().signum() > 0) {
                out.putIfAbsent(catalogOfRow.get(s.getExerciseId()), s.getWeightKg());
            }
        }
        return out;
    }

    static String key(String name) {
        if (name == null) {
            return "";
        }
        String plain = Normalizer.normalize(name, Normalizer.Form.NFD).replaceAll("\\p{M}", "");
        return plain.toLowerCase(Locale.ROOT).replaceAll("[^a-z0-9]+", " ").trim();
    }
}
