package io.mrkuhne.mezo.feature.meal.repository;

import io.mrkuhne.mezo.feature.meal.entity.KajaGoalOverrideEntity;
import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface KajaGoalOverrideRepository extends JpaRepository<KajaGoalOverrideEntity, UUID> {

    List<KajaGoalOverrideEntity> findByCreatedBy(UUID createdBy);

    /** Last write wins in one statement: two first writes at the same moment end in one row, never a key error. */
    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query(value = """
        insert into kaja_goal_override (created_by, goal_key, value)
        values (:createdBy, :key, :value)
        on conflict (created_by, goal_key) do update set value = excluded.value, updated_at = now()
        """, nativeQuery = true)
    void upsert(@Param("createdBy") UUID createdBy, @Param("key") String key, @Param("value") BigDecimal value);

    /**
     * The dose texts of the day's creatine intakes (owner add-on 2026-12-07: „napi 20g kreatin”) — supplement intakes
     * whose catalog item is named Kreatin/Creatine; the intake's own dose, else the pantry item's.
     */
    @Query(value = """
        select coalesce(s.dose, p.dose) from supplement_intake s
        join pantry_item p on p.id = s.pantry_item_id
        join pantry_catalog c on c.id = p.catalog_id
        where s.created_by = :createdBy and s.taken_date = :date and s.is_deleted = false
          and (c.name ilike '%kreatin%' or c.name ilike '%creatin%')
        """, nativeQuery = true)
    List<String> creatineDoses(@Param("createdBy") UUID createdBy, @Param("date") java.time.LocalDate date);

    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query(value = "delete from kaja_goal_override where created_by = :createdBy and goal_key = :key", nativeQuery = true)
    void reset(@Param("createdBy") UUID createdBy, @Param("key") String key);
}
