package io.mrkuhne.mezo.feature.proactive.service;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import io.mrkuhne.mezo.feature.auth.entity.AppUserEntity;
import io.mrkuhne.mezo.feature.auth.service.UserFanOut;
import io.mrkuhne.mezo.techcore.credit.AiCreditGate;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import java.util.UUID;
import java.util.function.Consumer;
import org.junit.jupiter.api.Test;

/** mezo-r36n9.458 spec §4.4: Free gets the short weekly review on the cheap model; a paid tier the full one. */
class WeeklyReviewJobTierTest {

    private final UserFanOut fanOut = mock(UserFanOut.class);
    private final WeeklyReviewGenerator generator = mock(WeeklyReviewGenerator.class);
    private final AiCreditGate gate = mock(AiCreditGate.class);
    private final WeeklyReviewJob job = new WeeklyReviewJob(fanOut, generator, gate);

    private void fanOutTo(AppUserEntity... users) {
        doAnswer(inv -> {
            Consumer<AppUserEntity> body = inv.getArgument(1);
            for (AppUserEntity u : users) body.accept(u);
            return null;
        }).when(fanOut).forEachActiveUser(anyString(), any());
    }

    private static AppUserEntity user() {
        AppUserEntity u = new AppUserEntity();
        u.setId(UUID.randomUUID());
        return u;
    }

    @Test
    void freeGetsTheShortVariantPaidTheFull() {
        AppUserEntity free = user();
        AppUserEntity plus = user();
        fanOutTo(free, plus);
        when(gate.allowsBackground(eq(free.getId()), eq(CreditFeature.WEEKLY_REVIEW), any())).thenReturn(false);
        when(gate.allowsBackground(eq(plus.getId()), eq(CreditFeature.WEEKLY_REVIEW), any())).thenReturn(true);
        job.run();
        verify(generator).generate(eq(free.getId()), any(), eq(true));
        verify(generator).generate(eq(plus.getId()), any(), eq(false));
    }
}
