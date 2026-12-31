package io.mrkuhne.mezo.feature.proactive.repository;

import io.mrkuhne.mezo.feature.proactive.entity.WeeklySuggestionEntity;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface WeeklySuggestionRepository extends JpaRepository<WeeklySuggestionEntity, UUID> {

    /** Everyone's, for the texts that are kept up to date. */
    List<WeeklySuggestionEntity> findByWeekStartGreaterThanEqual(LocalDate from);


    Optional<WeeklySuggestionEntity> findByCreatedByAndWeekStart(UUID createdBy, LocalDate weekStart);
}
