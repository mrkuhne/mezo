package io.mrkuhne.mezo.feature.meal.service;

import io.mrkuhne.mezo.feature.meal.repository.MealDraftJobRepository;
import java.time.Duration;
import java.time.Instant;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/** Background meal drafts are kept for 7 days, then purged — they are a hand-off, not a record (mezo-r36n9.303). */
@Slf4j
@Component
@RequiredArgsConstructor
public class MealDraftJobRetentionJob {

    static final Duration KEEP = Duration.ofDays(7);

    private final MealDraftJobRepository repository;

    @Scheduled(cron = "${mezo.meal.draft-job-retention-cron:0 40 3 * * *}", zone = "Europe/Budapest")
    @Transactional
    public void purge() {
        int dropped = repository.deleteCreatedBefore(Instant.now().minus(KEEP));
        if (dropped > 0) {
            log.info("Meal draft jobs: purged {} older than {}", dropped, KEEP);
        }
    }
}
