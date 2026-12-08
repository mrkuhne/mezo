package io.mrkuhne.mezo.feature.notification.service;

import io.mrkuhne.mezo.feature.meal.service.MealDraftReady;
import io.mrkuhne.mezo.feature.notification.entity.ApnsDeviceEntity;
import io.mrkuhne.mezo.feature.notification.repository.ApnsDeviceRepository;
import java.time.Instant;
import java.util.Map;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.ObjectMapper;

/**
 * Tells the owner's phones that a background meal draft is ready (mezo-r36n9.303 Task 9). A push failure never
 * touches the job — the app also finds ready drafts when it comes back. A token APNs calls dead is invalidated.
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class MealDraftReadyPushAdapter {

    /** Only the Boop app shows meal drafts; other apps on the same account (the RPG app) never get this push. */
    static final String BOOP_BUNDLE = "io.mrkuhne.boop";

    static final Map<String, String> SLOT_HU = Map.of(
            "breakfast", "reggeli", "lunch", "ebéd", "dinner", "vacsora", "snack", "nasi");

    private final ApnsSender sender;
    private final ApnsDeviceRepository devices;
    private final ObjectMapper objectMapper;

    @EventListener
    @Transactional
    public void onReady(MealDraftReady ready) {
        if (!sender.enabled()) {
            return;
        }
        String payload = objectMapper.writeValueAsString(Map.of(
                "aps", Map.of("alert", Map.of("title", title(ready.slot()), "body", body(ready)), "sound", "default"),
                "jobId", ready.jobId().toString()));
        for (ApnsDeviceEntity device : devices.findByCreatedByAndInvalidatedAtIsNull(ready.owner())) {
            if (!BOOP_BUNDLE.equals(device.getBundleId())) {
                continue;
            }
            try {
                ApnsSender.Result result = sender.send(device.getToken(), device.getEnvironment(),
                        device.getBundleId(), payload);
                if (result.deviceGone()) {
                    device.setInvalidatedAt(Instant.now());
                } else if (!result.ok()) {
                    log.warn("APNs refused the draft-ready push for device {}: {} {}", device.getDeviceId(),
                            result.status(), result.reason());
                }
            } catch (Exception e) {
                log.warn("APNs draft-ready push failed for device {}", device.getDeviceId(), e);
            }
        }
    }

    /** „Kész a(z) <slot> naplózása” — the article follows the slot word's first sound. */
    static String title(String slot) {
        String word = SLOT_HU.getOrDefault(slot, "étel");
        String article = "aáeéiíoóöőuúüű".indexOf(word.charAt(0)) >= 0 ? "az" : "a";
        return "Kész " + article + " " + word + " naplózása";
    }

    static String body(MealDraftReady ready) {
        return ready.items() + " tétel, " + ready.kcal() + " kcal. Megnézed?";
    }
}
