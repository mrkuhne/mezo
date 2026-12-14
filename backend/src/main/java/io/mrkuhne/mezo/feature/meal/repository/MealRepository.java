package io.mrkuhne.mezo.feature.meal.repository;

import java.time.Instant;
import io.mrkuhne.mezo.feature.meal.entity.MealEntity;
import io.mrkuhne.mezo.techcore.persistence.OwnedRepository;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/**
 * meal HAS a date (logged_at / meal_date), so this extends the date-ordered {@link OwnedRepository}
 * family (UNLIKE {@code RecipeRepository}, which extends {@code JpaRepository} directly because a
 * recipe has no date). Callers use the owner+day finder; {@code findAllOwned} is unused here.
 *
 * <p>{@code findAllOwned} is OVERRIDDEN: the inherited JPQL orders by an {@code e.date} field that
 * {@code MealEntity} does not have (it carries {@code mealDate} / {@code loggedAt} instead). Spring
 * Boot 4 / Hibernate 7 validate repository queries EAGERLY at context startup, so the inherited
 * {@code order by e.date} would fail bean creation even though nothing calls it — the override gives
 * the family contract a {@code MealEntity}-valid query (ordered by day, then logged instant).
 */
public interface MealRepository extends OwnedRepository<MealEntity> {

    @Override
    @Query("select e from MealEntity e where e.createdBy = :createdBy and e.deleted = false "
        + "order by e.mealDate asc, e.loggedAt asc")
    List<MealEntity> findAllOwned(@Param("createdBy") UUID createdBy);

    List<MealEntity> findByCreatedByAndMealDateAndDeletedFalseOrderByLoggedAtAsc(
        UUID createdBy, LocalDate mealDate);

    Optional<MealEntity> findByIdAndCreatedByAndDeletedFalse(UUID id, UUID createdBy);

    /**
     * Photo ids of EVERY meal of the owner, soft-deleted ones included (native: the entity's
     * soft-delete restriction would hide them) - the bulk "delete all my photos" is the privacy wipe
     * and must not depend on which paths soft-delete a meal.
     */
    @Query(value = "select photo_id from meal where created_by = :owner and photo_id is not null", nativeQuery = true)
    List<UUID> findAllPhotoIds(@Param("owner") UUID owner);

    /** Clears the photo pointer on every meal of the owner, soft-deleted included. */
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query(value = "update meal set photo_id = null where created_by = :owner and photo_id is not null", nativeQuery = true)
    int clearAllPhotoIds(@Param("owner") UUID owner);

    /** Weekly review {@code stale} probe (mezo-p2tr): the most recently CREATED meal inside the
     *  week — compared against the review's {@code generatedAt}, not its own {@code mealDate}. */
    Optional<MealEntity> findFirstByCreatedByAndDeletedFalseAndMealDateBetweenOrderByCreatedAtDesc(
            UUID createdBy, LocalDate from, LocalDate to);

    /** mezo-r36n9.468: the latest day with a meal inside a window (Boop's „last logged” food line). */
    Optional<MealEntity> findFirstByCreatedByAndDeletedFalseAndMealDateBetweenOrderByMealDateDescCreatedAtDesc(
            UUID createdBy, LocalDate from, LocalDate to);

    /** The user's most recent meal row by when it was LOGGED (not by the day it belongs to). */
    Optional<MealEntity> findFirstByCreatedByAndDeletedFalseOrderByLoggedAtDesc(UUID createdBy);

    /** The deterministic scores (mezo-yta) of the SCORED meals in a closed day window — the Fuel
     *  week's "AI-atlag" (mezo-d20.7.2). Projects the scalar instead of the aggregate: no item
     *  walk, and pre-scoring / unscored rows are filtered out in SQL so an empty list genuinely
     *  means "nothing to average" (the endpoint then returns null, not 0). */
    @Query("select e.score from MealEntity e where e.createdBy = :createdBy and e.deleted = false "
        + "and e.mealDate between :from and :to and e.score is not null")
    List<BigDecimal> findScoresBetween(@Param("createdBy") UUID createdBy,
        @Param("from") LocalDate from, @Param("to") LocalDate to);

    /**
     * Meals with their item lines in {@code [from, to]}, one query, no N+1 (Karakter round 2 —
     * the character read layer needs every day's macro/NOVA aggregate over an 8-week window).
     * {@code distinct} is required because the fetch join multiplies the meal row per item.
     */
    @Query("select distinct m from MealEntity m left join fetch m.items "
        + "where m.createdBy = :createdBy and m.deleted = false "
        + "and m.mealDate between :from and :to order by m.mealDate asc, m.loggedAt asc")
    List<MealEntity> findWithItemsBetween(@Param("createdBy") UUID createdBy,
                                          @Param("from") LocalDate from,
                                          @Param("to") LocalDate to);

    /** Karakter round-3 logging-latency read: only the two timestamps are needed, so no item
     *  join fetch (unlike {@link #findWithItemsBetween}). */
    List<MealEntity> findByCreatedByAndDeletedFalseAndMealDateBetweenOrderByMealDateAsc(
            UUID createdBy, LocalDate from, LocalDate to);

    /**
     * Single-day {@link #findWithItemsBetween} sibling — DEDICATED to
     * {@code FuelDayService#dayContext} (mezo-jcpt.19), which walks every meal's item list on
     * every {@code applyScore} call (create/update/rescore, i.e. the write path). Without this,
     * that walk is an N+1: one query for the day's meals plus one lazy-load per meal for its
     * items. Deliberately NOT a change to {@link #findByCreatedByAndMealDateAndDeletedFalseOrderByLoggedAtAsc}
     * itself — that finder is shared with {@code getDay} and the coach's {@code loadDay}, and a
     * collection fetch join changes result CARDINALITY (one row per item) unless paired with
     * {@code distinct}, which those callers do not expect. {@code distinct} dedups the meal rows
     * the fetch join multiplies; the {@code order by} still lands correctly because Hibernate
     * orders by the driving entity's columns in the generated SQL, not by the deduped Java list.
     */
    @Query("select distinct m from MealEntity m left join fetch m.items "
        + "where m.createdBy = :createdBy and m.deleted = false and m.mealDate = :mealDate "
        + "order by m.loggedAt asc")
    List<MealEntity> findWithItemsByCreatedByAndMealDateAndDeletedFalseOrderByLoggedAtAsc(
        @Param("createdBy") UUID createdBy, @Param("mealDate") LocalDate mealDate);

    /**
     * A mezo-jcpt.2 backfill munkalistája: azok az étkezések, amelyek tárolt envelope-ja a
     * {@code version}-nél KORÁBBI formula-generációból való. Natív, mert a predikátum a jsonb
     * oszlopon BELÜLRE néz: a pre-jcpt.1 envelope-okban a {@code formulaVersion} kulcs egyáltalán
     * nincs jelen, tehát a „hiányzó kulcs" és az „alacsonyabb szám" ugyanaz az eset
     * ({@code coalesce(…, 0)}).
     *
     * <p>Szándékosan CROSS-USER — ebben a repositoryban minden más finder {@code …AndCreatedBy…},
     * de egy adatjavítás nem user-scope-os (multi-user óta, mezo-qw37.1, több tulajdonos is lehet).
     */
    @Query(value = """
            select * from meal
             where is_deleted = false
               and breakdown is not null
               and coalesce((breakdown ->> 'formulaVersion')::int, 0) < :version
             order by created_by, meal_date, logged_at
            """, nativeQuery = true)
    List<MealEntity> findStaleEnvelopes(@Param("version") int version);

    /**
     * Drops the formula stamp from the named envelopes so {@link #findStaleEnvelopes} picks them up
     * on this same boot (mezo-mxmh). The stamp answers "was this scored by the current formula?",
     * and after a backfill rewrites a scoring INPUT the honest answer is no, even though the formula
     * itself did not change — the stored numbers were computed from data that has since been
     * corrected. Removing the key (rather than writing 0) reuses the exact
     * {@code coalesce(…, 0) < :version} predicate the pre-stamp generation already relies on.
     */
    @Modifying
    @Query(value = """
        update meal set breakdown = breakdown - 'formulaVersion'
         where id in (:ids) and breakdown is not null
        """, nativeQuery = true)
    int invalidateEnvelopeStamp(@Param("ids") List<UUID> ids);

    Optional<MealEntity> findByCreatedByAndClientRefAndDeletedFalse(UUID createdBy, UUID clientRef);

    /**
     * Race-safe claim for a Boop retry (same shape as B3's journal insert): writes only the header, and a
     * concurrent insert of the same {@code clientRef} makes this one wait and then do nothing (no unique
     * violation, so the caller's transaction is never aborted). Returns 1 when this call created the row; the
     * caller reads it back, and fills the items and score only when it was the creator.
     */
    @Modifying(flushAutomatically = true)
    @Query(value = """
        insert into meal (created_by, logged_at, meal_date, slot, title, client_ref)
        values (:createdBy, :loggedAt, :mealDate, :slot, :title, :clientRef)
        on conflict (created_by, client_ref) where client_ref is not null and is_deleted = false do nothing
        """, nativeQuery = true)
    int insertIfClientRefAbsent(@Param("createdBy") UUID createdBy, @Param("loggedAt") Instant loggedAt,
                                @Param("mealDate") LocalDate mealDate, @Param("slot") String slot,
                                @Param("title") String title, @Param("clientRef") UUID clientRef);

    /** Takes a soft delete back; its photo's bytes are gone, so the meal no longer points to one (mezo-r36n9.417). */
    @Modifying(flushAutomatically = true)
    @Query(value = "update meal set is_deleted = false, photo_id = null where id = :id and created_by = :owner and is_deleted = true",
        nativeQuery = true)
    int restore(@Param("id") UUID id, @Param("owner") UUID owner);
}
