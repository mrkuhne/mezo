package io.mrkuhne.mezo.feature.atlas.discovery;

import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.feature.companion.entity.PatternEntity;
import io.mrkuhne.mezo.feature.companion.entity.TestPlanEnvelope;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import io.mrkuhne.mezo.support.populator.DailyMetricPopulator;
import io.mrkuhne.mezo.support.populator.PatternPopulator;
import java.time.LocalDate;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;

/** Shared synthetic-data helpers of the W4 ITs. Every value is invented. */
public abstract class AtlasW4Support extends ApiIntegrationTest {

    @Autowired protected AppUserRepository appUserRepository;
    @Autowired protected OwnerProperties ownerProperties;
    @Autowired protected DailyMetricPopulator dailyMetrics;
    @Autowired protected PatternPopulator patterns;
    @Autowired protected OwnerToday ownerToday;

    protected UUID ownerId() {
        return appUserRepository.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
    }

    protected LocalDate yesterday() {
        return ownerToday.today().minusDays(1);
    }

    /** {@code days} days ending yesterday: steps rise by 300 a day, the resting pulse falls (a strong negative association). */
    protected void seedStrongPair(UUID owner, int days) {
        for (int i = 0; i < days; i++) {
            int steps = 5000 + i * 300 + ((i * 7) % 5) * 50;
            int hr = (int) Math.round(70 - i * 0.3 + ((i * 3) % 4) * 0.4);
            dailyMetrics.createDay(owner, yesterday().minusDays(days - 1L - i), steps, hr);
        }
    }

    /** 14 days of steps against a resting pulse with no real pattern (r about 0.2 over 14 days: a chance-level pair). */
    protected void seedChancePair(UUID owner) {
        int[] hr = {5, 3, 6, 2, 7, 4, 6, 3, 5, 8, 2, 6, 4, 7};
        for (int i = 0; i < 14; i++) {
            dailyMetrics.createDay(owner, yesterday().minusDays(13L - i), 6000 + i * 100, 60 + hr[i]);
        }
    }

    protected PatternEntity stepsToHr(UUID owner, String status, int window, int minN) {
        return patterns.reflection(owner, new TestPlanEnvelope("steps", "resting-hr", 0, "negative", minN, 3, window), status);
    }
}
