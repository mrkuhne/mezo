package io.mrkuhne.mezo.feature.lifelog.repository;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.entity.AiOutputState;
import io.mrkuhne.mezo.feature.lifelog.entity.AiOutputStateEntity;
import io.mrkuhne.mezo.feature.lifelog.entity.WrittenText;
import java.time.Instant;
import java.time.LocalDate;
import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.transaction.annotation.Transactional;

/** Every write is one statement on one row, so a change that arrives meanwhile is never overwritten. */
public interface AiOutputStateRepository extends JpaRepository<AiOutputStateEntity, UUID> {

    String ROW = "select new io.mrkuhne.mezo.feature.lifelog.entity.AiOutputState(s.id, s.createdBy, s.aiFeature,"
        + " s.periodStart, s.fingerprint, s.form, s.changedAt, s.triedOn, s.tries, s.failures,"
        + " s.writtenAt) from AiOutputStateEntity s";

    /** {@code features} are the known ones: a row of a feature that no longer exists is never read. */
    @Query(ROW + " where s.aiFeature in :features and s.periodStart >= :since")
    List<AiOutputState> since(Collection<AiFeature> features, LocalDate since);

    @Query(ROW + " where s.createdBy = :owner and s.aiFeature in :features and s.periodStart >= :since")
    List<AiOutputState> ofOwner(UUID owner, Collection<AiFeature> features, LocalDate since);

    @Query("select new io.mrkuhne.mezo.feature.lifelog.entity.WrittenText(s.aiFeature, s.periodStart, s.writtenAt)"
        + " from AiOutputStateEntity s where s.createdBy = :owner and s.aiFeature in :features"
        + " and s.periodStart between :from and :to order by s.aiFeature, s.periodStart")
    List<WrittenText> writtenTexts(UUID owner, Collection<AiFeature> features, LocalDate from, LocalDate to);

    @Query(ROW + " where s.aiFeature in :features and s.changedAt <= :before order by s.periodStart desc, s.aiFeature")
    List<AiOutputState> changedBefore(Collection<AiFeature> features, Instant before);

    /** Has nobody written the text since its row was read? */
    @Query("select count(s) > 0 from AiOutputStateEntity s where s.id = :id and s.writtenAt = :writtenAt"
        + " and coalesce(s.fingerprint, '') = coalesce(:fingerprint, '')")
    boolean asItWas(UUID id, String fingerprint, Instant writtenAt);

    @Query("select coalesce(sum(s.tries), 0) from AiOutputStateEntity s where s.createdBy = :owner and s.triedOn = :day")
    int triesOn(UUID owner, LocalDate day);

    @Modifying
    @Transactional
    @Query("update AiOutputStateEntity s set s.changedAt = :at where s.id in :ids")
    void markChanged(Collection<UUID> ids, Instant at);

    /**
     * What the text was just written from. A mark stays: the change may be newer than the facts the text was given, and
     * looking again costs no AI call. The first text of a period is always looked at once more: a log that came while
     * the model was writing had no row to mark. So is one without a fingerprint.
     */
    @Modifying
    @Transactional
    @Query(value = """
        insert into ai_output_state (created_by, ai_feature, period_start, fingerprint, form, changed_at)
        values (:owner, :feature, :periodStart, cast(:fingerprint as varchar), :form, now())
        on conflict on constraint uq_ai_output_state_text do update
           set fingerprint = excluded.fingerprint, form = excluded.form, written_at = now(), failures = 0,
               changed_at = case when excluded.fingerprint is null then now() else ai_output_state.changed_at end
        """, nativeQuery = true)
    void written(UUID owner, String feature, LocalDate periodStart, String fingerprint, String form);

    /** Signs a text nobody noted, or one signed in an older form; a row that is waiting to be looked at is left. */
    @Modifying
    @Transactional
    @Query(value = """
        insert into ai_output_state (created_by, ai_feature, period_start, fingerprint, form)
        values (:owner, :feature, :periodStart, :fingerprint, :form)
        on conflict on constraint uq_ai_output_state_text do update
           set fingerprint = excluded.fingerprint, form = excluded.form
         where ai_output_state.changed_at is null and ai_output_state.form <> excluded.form
        """, nativeQuery = true)
    void stock(UUID owner, String feature, LocalDate periodStart, String fingerprint, String form);

    /** Looked at. A change that came after {@code seen} keeps its mark. */
    @Modifying
    @Transactional
    @Query("update AiOutputStateEntity s set s.changedAt = null where s.id = :id and s.changedAt = :seen")
    void settle(UUID id, Instant seen);

    @Modifying
    @Transactional
    @Query("update AiOutputStateEntity s set s.tries = case when s.triedOn = :day then s.tries + 1 else 1 end,"
        + " s.triedOn = :day where s.id = :id")
    void countTry(UUID id, LocalDate day);

    /** The next try waits as long as after a change. */
    @Modifying
    @Transactional
    @Query("update AiOutputStateEntity s set s.failures = s.failures + 1, s.changedAt = :at where s.id = :id")
    void countFailure(UUID id, Instant at);
}
