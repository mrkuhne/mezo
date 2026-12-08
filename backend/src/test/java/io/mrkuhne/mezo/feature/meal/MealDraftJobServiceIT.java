package io.mrkuhne.mezo.feature.meal;

import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;

import io.mrkuhne.mezo.feature.meal.entity.MealDraftJobEntity;
import io.mrkuhne.mezo.feature.meal.repository.MealDraftJobRepository;
import io.mrkuhne.mezo.feature.meal.service.MealDraftJobRetentionJob;
import io.mrkuhne.mezo.feature.meal.service.MealDraftJobService;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import java.time.Duration;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

/** Background AI meal drafts (mezo-r36n9.303 Task 7) against the scripted {@code FakeCompanionLlm}. */
@ActiveProfiles("companion-fake")
class MealDraftJobServiceIT extends AbstractIntegrationTest {

    private static final String MEAL = """
        [fake-meal:{"slot":"breakfast","title":null,"note":null,"items":[
          {"name":"Latte","amount":1,"unit":"db","kcal":120,"proteinG":6,"carbsG":10,"fatG":6}]}]""";

    @Autowired
    private MealDraftJobService service;

    @Autowired
    private MealDraftJobRepository repository;

    @Autowired
    private MealDraftJobRetentionJob retention;

    @Autowired
    private DatabasePopulator databasePopulator;

    @Autowired
    private JdbcTemplate jdbc;

    private MealDraftJobEntity awaitFinished(UUID owner, UUID id) {
        return await().atMost(Duration.ofSeconds(20)).until(() -> service.get(owner, id),
                job -> MealDraftJobEntity.READY.equals(job.getStatus()) || MealDraftJobEntity.FAILED.equals(job.getStatus()));
    }

    @Test
    void submit_twiceSameClientRef_oneJob() {
        UUID owner = databasePopulator.populateUser("job-owner@test.local");
        UUID ref = UUID.randomUUID();

        MealDraftJobEntity first = service.submit(owner, ref, LocalDate.now(), "latte " + MEAL, null, null);
        MealDraftJobEntity again = service.submit(owner, ref, LocalDate.now(), "latte " + MEAL, null, null);

        assertThat(again.getId()).isEqualTo(first.getId());
        assertThat(repository.findAll().stream().filter(j -> j.getCreatedBy().equals(owner))).hasSize(1);
    }

    @Test
    void worker_ready_storesDraft() {
        UUID owner = databasePopulator.populateUser("job-owner@test.local");
        MealDraftJobEntity job = service.submit(owner, UUID.randomUUID(), LocalDate.now(), "latte " + MEAL, null, null);

        MealDraftJobEntity done = awaitFinished(owner, job.getId());

        assertThat(done.getStatus()).isEqualTo(MealDraftJobEntity.READY);
        assertThat(done.getFinishedAt()).isNotNull();
        var draft = service.draftOf(done);
        assertThat(draft.getSlot()).isEqualTo("breakfast");
        assertThat(draft.getItems()).hasSize(1);
        assertThat(service.listReady(owner)).extracting(MealDraftJobEntity::getId).containsExactly(job.getId());
    }

    @Test
    void worker_llmDown_failedWithCode() {
        UUID owner = databasePopulator.populateUser("job-owner@test.local");
        MealDraftJobEntity job = service.submit(owner, UUID.randomUUID(), LocalDate.now(), "latte [fake-fail]", null,
                null);

        MealDraftJobEntity done = awaitFinished(owner, job.getId());

        assertThat(done.getStatus()).isEqualTo(MealDraftJobEntity.FAILED);
        assertThat(done.getErrorCode()).isNotBlank();
        assertThat(done.getDraft()).isNull();
        assertThat(service.listReady(owner)).isEmpty();
    }

    @Test
    void consume_hidesFromReady() {
        UUID owner = databasePopulator.populateUser("job-owner@test.local");
        MealDraftJobEntity job = service.submit(owner, UUID.randomUUID(), LocalDate.now(), "latte " + MEAL, null, null);
        awaitFinished(owner, job.getId());

        service.consume(owner, job.getId());

        assertThat(service.listReady(owner)).isEmpty();
        assertThat(service.get(owner, job.getId()).getStatus()).isEqualTo(MealDraftJobEntity.CONSUMED);
    }

    @Test
    void retention_drops8DayOld() {
        UUID owner = databasePopulator.populateUser("job-owner@test.local");
        MealDraftJobEntity old = service.submit(owner, UUID.randomUUID(), LocalDate.now(), "latte " + MEAL, null, null);
        MealDraftJobEntity fresh = service.submit(owner, UUID.randomUUID(), LocalDate.now(), "latte " + MEAL, null,
                null);
        awaitFinished(owner, old.getId());
        awaitFinished(owner, fresh.getId());
        jdbc.update("update meal_draft_job set created_at = now() - interval '8 days' where id = ?", old.getId());

        retention.purge();

        assertThat(repository.findById(old.getId())).isEmpty();
        assertThat(repository.findById(fresh.getId())).isPresent();
    }

    @Test
    void submit_failedJob_runsAgainOnRetry_sameJob() {
        UUID owner = databasePopulator.populateUser("job-owner@test.local");
        UUID ref = UUID.randomUUID();
        MealDraftJobEntity failed = service.submit(owner, ref, LocalDate.now(), "latte [fake-fail]", null, null);
        assertThat(awaitFinished(owner, failed.getId()).getStatus()).isEqualTo(MealDraftJobEntity.FAILED);

        MealDraftJobEntity again = service.submit(owner, ref, LocalDate.now(), "latte " + MEAL, null, null);

        assertThat(again.getId()).isEqualTo(failed.getId());
        MealDraftJobEntity done = awaitFinished(owner, again.getId());
        assertThat(done.getStatus()).isEqualTo(MealDraftJobEntity.READY);
        assertThat(done.getErrorCode()).isNull();
    }

    @Test
    void claim_isAtomic_secondWorkerSkips() {
        UUID owner = databasePopulator.populateUser("job-owner@test.local");
        MealDraftJobEntity job = service.submit(owner, UUID.randomUUID(), LocalDate.now(), "latte " + MEAL, null, null);
        awaitFinished(owner, job.getId());
        jdbc.update("update meal_draft_job set status = 'pending' where id = ?", job.getId());

        int first = new org.springframework.transaction.support.TransactionTemplate(txManager)
                .execute(s -> repository.claim(job.getId(), java.time.Instant.now()));
        int second = new org.springframework.transaction.support.TransactionTemplate(txManager)
                .execute(s -> repository.claim(job.getId(), java.time.Instant.now()));

        assertThat(first).isEqualTo(1);
        assertThat(second).isZero();
    }

    @Autowired
    private org.springframework.transaction.PlatformTransactionManager txManager;
}
