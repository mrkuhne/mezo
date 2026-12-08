package io.mrkuhne.mezo.feature.meal;

import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.contains;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.timeout;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import io.mrkuhne.mezo.feature.meal.entity.MealDraftJobEntity;
import io.mrkuhne.mezo.feature.meal.service.MealDraftJobService;
import io.mrkuhne.mezo.feature.notification.service.ApnsSender;
import io.mrkuhne.mezo.support.AbstractIntegrationTest;
import io.mrkuhne.mezo.support.DatabasePopulator;
import io.mrkuhne.mezo.support.populator.ApnsDevicePopulator;
import java.time.Duration;
import java.time.LocalDate;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;

/** A ready background draft pushes to the owner's phone; a failing push never fails the job (mezo-r36n9.303). */
@ActiveProfiles("companion-fake")
class MealDraftReadyPushIT extends AbstractIntegrationTest {

    private static final String MEAL = """
        [fake-meal:{"slot":"lunch","title":null,"note":null,"items":[
          {"name":"Leves","amount":1,"unit":"adag","kcal":300,"proteinG":10,"carbsG":30,"fatG":10}]}]""";

    @MockitoBean
    private ApnsSender sender;

    @Autowired
    private MealDraftJobService jobs;

    @Autowired
    private DatabasePopulator databasePopulator;

    @Autowired
    private ApnsDevicePopulator devicePopulator;

    @Autowired
    private io.mrkuhne.mezo.feature.notification.repository.ApnsDeviceRepository deviceRepository;

    @Test
    void ready_pushesToDevice_andAThrowingSenderLeavesTheJobReady() throws Exception {
        UUID owner = databasePopulator.populateUser("push-owner@test.local");
        devicePopulator.createDevice(owner, UUID.randomUUID(), "tok-1", "sandbox");
        var rpg = devicePopulator.createDevice(owner, UUID.randomUUID(), "tok-rpg", "sandbox");
        rpg.setBundleId("io.mrkuhne.rpg");
        deviceRepository.save(rpg);
        when(sender.enabled()).thenReturn(true);
        when(sender.send(anyString(), anyString(), anyString(), anyString()))
                .thenThrow(new IllegalStateException("APNs down"));

        MealDraftJobEntity job = jobs.submit(owner, UUID.randomUUID(), LocalDate.now(), "leves " + MEAL, null, null);

        verify(sender, timeout(20_000)).send(eq("tok-1"), eq("sandbox"), anyString(),
                contains("Kész az ebéd naplózása"));
        MealDraftJobEntity done = await().atMost(Duration.ofSeconds(20)).until(() -> jobs.get(owner, job.getId()),
                j -> MealDraftJobEntity.READY.equals(j.getStatus()) || MealDraftJobEntity.FAILED.equals(j.getStatus()));
        assertThat(done.getStatus()).isEqualTo(MealDraftJobEntity.READY);
        verify(sender, never()).send(eq("tok-rpg"), anyString(), anyString(), anyString());
    }
}
