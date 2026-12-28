package io.mrkuhne.mezo.feature.proactive.service;

import io.mrkuhne.mezo.feature.biometrics.sleep.repository.SleepLogRepository;
import io.mrkuhne.mezo.feature.proactive.config.ProactiveProperties;
import io.mrkuhne.mezo.feature.proactive.entity.CompanionMessageEntity;
import io.mrkuhne.mezo.feature.proactive.repository.CompanionMessageRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.credit.AiCreditGate;
import io.mrkuhne.mezo.techcore.credit.CreditFeature;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * Makes the one daily message that is due at a moment and is not there yet (mezo-r36n9.574): morning once the night's
 * sleep arrived (at {@code morning-latest} without it), midday and evening inside their windows. Past a window the message
 * is left out, never made up late.
 *
 * <p>Deliberately not {@code @Transactional}: the try is claimed and committed before the model is called, so the job, the
 * listener and a second server can never pay twice for the same message, and a crash still counts as a try.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(
        name = {FeaturesConfiguration.COMPANION_SWITCH, FeaturesConfiguration.PROACTIVE_SWITCH},
        havingValue = "true")
public class DailyMessageMaker {

    private final CompanionMessageRepository messages;
    private final CompanionMessageGenerator generator;
    private final SleepLogRepository sleeps;
    private final ProactiveProperties properties;
    private final AiCreditGate creditGate;

    /** Never throws: a failed message is logged and gets its one make-up on a later call. */
    public void makeDue(UUID userId, LocalDateTime now) {
        LocalDate day = now.toLocalDate();
        String kind = null;
        try {
            kind = due(userId, day, now.toLocalTime());
            if (kind == null || messages.findByCreatedByAndMessageDateAndKind(userId, day, kind).isPresent()
                    || !creditGate.allowsBackground(userId, CreditFeature.BASE_AI, day)
                    || !generator.hasSomethingToSay(userId, day) || !claim(userId, day, kind, now)) {
                return;
            }
            var made = CompanionMessageEntity.KIND_MORNING.equals(kind)
                ? generator.generateMorning(userId, day) : generator.generateWindow(userId, day, kind);
            log.info("Daily message {} for user {} on {}: {}", kind, userId, day, made == null ? "none" : "made");
        } catch (RuntimeException e) {
            log.warn("Daily message {} failed for user {} on {}", kind, userId, day, e);
        }
    }

    private String due(UUID userId, LocalDate day, LocalTime at) {
        var feed = properties.feed();
        if (within(at, feed.middayFrom(), feed.middayUntil())) {
            return CompanionMessageEntity.KIND_MIDDAY;
        }
        if (within(at, feed.eveningFrom(), feed.eveningUntil())) {
            return CompanionMessageEntity.KIND_EVENING;
        }
        return within(at, feed.morningFrom(), feed.middayFrom())
            && (!at.isBefore(feed.morningLatest()) || nightArrived(userId, day))
            ? CompanionMessageEntity.KIND_MORNING : null;
    }

    private boolean nightArrived(UUID userId, LocalDate day) {
        return sleeps.findFirstByCreatedByAndDeletedFalseOrderByDateDesc(userId)
            .filter(night -> !night.getDate().isBefore(day)).isPresent();
    }

    private boolean claim(UUID userId, LocalDate day, String kind, LocalDateTime now) {
        Instant at = now.atZone(ZoneId.systemDefault()).toInstant();
        return messages.claimAttempt(userId, day, kind, at,
            at.minus(Duration.ofMinutes(properties.feed().retryMinutes())), properties.feed().maxAttempts()) == 1;
    }

    private static boolean within(LocalTime at, LocalTime from, LocalTime until) {
        return !at.isBefore(from) && at.isBefore(until);
    }
}
