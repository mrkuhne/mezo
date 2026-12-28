package io.mrkuhne.mezo.feature.auth.service;

import io.mrkuhne.mezo.feature.auth.entity.AppUserEntity;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.techcore.credit.AiCreditGate;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import java.util.function.Consumer;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The per-user cron fan-out (S6, mezo-qw37.6, spec L1). Replaces {@code appUserRepository.findAll()}
 * in every {@code @Scheduled} job: only ACTIVE + onboarded accounts, each body executed under
 * {@link LlmActorContext#runAs} so {@code llm_log_history.created_by} names the user the job ran for,
 * and one failing user never aborts the run (the jobs keep their own finer-grained try/catch).
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class UserFanOut {

    private final AppUserRepository appUserRepository;
    private final AiCreditGate creditGate;

    @Transactional(readOnly = true)
    public List<AppUserEntity> activeUsers() {
        return appUserRepository.findByStatusAndOnboardedAtIsNotNull(AppUserEntity.UserStatus.ACTIVE);
    }

    /** Whether the crons serve this account; an event-born job asks it for its one user. */
    @Transactional(readOnly = true)
    public boolean isActive(UUID userId) {
        return appUserRepository.existsByIdAndStatusAndOnboardedAtIsNotNull(userId, AppUserEntity.UserStatus.ACTIVE);
    }

    public void forEachActiveUser(String jobName, Consumer<AppUserEntity> body) {
        fanOut(jobName, activeUsers(), body);
    }

    /**
     * Like {@link #forEachActiveUser} but only over the accounts whose tier runs this background AI
     * feature on {@code day} (mezo-r36n9.458 spec §4.4 — replaces the premium flag): e.g. the council
     * on Plus's Wednesday and Sunday, every day on Pro, on Free only on a day bought with credit.
     * With gating off every active account runs (D6: everyone is Pro until selling is live).
     */
    public void forEachUserAllowed(String jobName, CreditFeature feature, LocalDate day,
            Consumer<AppUserEntity> body) {
        fanOut(jobName, activeUsers().stream()
                .filter(u -> creditGate.allowsBackground(u.getId(), feature, day)).toList(), body);
    }

    private void fanOut(String jobName, List<AppUserEntity> users, Consumer<AppUserEntity> body) {
        for (AppUserEntity user : users) {
            try {
                LlmActorContext.runAs(user.getId(), () -> body.accept(user));
            } catch (Throwable e) {
                // Throwable, not Exception/RuntimeException: Consumer.accept() cannot DECLARE a
                // checked exception, but a sneaky-throw (@SneakyThrows, Unsafe, a generic
                // rethrow) can still make one escape the body — and it must not abort the fan-out
                // either. See UserFanOutIT's sneaky-throw test.
                log.warn("{} failed for user {} — the fan-out continues", jobName, user.getId(), e);
            }
        }
        log.debug("{} fanned out over {} active user(s)", jobName, users.size());
    }
}
