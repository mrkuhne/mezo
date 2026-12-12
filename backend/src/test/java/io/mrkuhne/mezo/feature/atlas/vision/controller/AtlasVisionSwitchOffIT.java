package io.mrkuhne.mezo.feature.atlas.vision.controller;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.feature.atlas.vision.support.VisionApiTestBase;
import io.mrkuhne.mezo.feature.atlas.vision.support.VisionTestFiles;
import io.mrkuhne.mezo.feature.atlas.vision.service.ImportProposalService;
import io.mrkuhne.mezo.feature.atlas.vision.service.MovementAnalysisService;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.ApplicationContext;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.ResponseEntity;
import org.springframework.test.context.TestPropertySource;
import org.springframework.util.LinkedMultiValueMap;

/** Both vision switches off (their default): the endpoints and beans are absent. */
@TestPropertySource(properties = {"mezo.feature.atlas-import.enabled=false", "mezo.feature.atlas-movement.enabled=false"})
class AtlasVisionSwitchOffIT extends VisionApiTestBase {

    @Autowired private ApplicationContext context;

    @Test
    void testEndpoints_shouldBeAbsent_whenTheSwitchesAreOff() {
        HttpHeaders auth = ownerAuthHeaders();

        ResponseEntity<String> upload = upload(auth, "w.csv", "text/csv", VisionTestFiles.resource("weight-en.csv"), null, null);
        ResponseEntity<String> list = exchangeForResponse(HttpMethod.GET, "/api/atlas/imports", null, auth);
        ResponseEntity<String> one = exchangeForResponse(HttpMethod.GET, "/api/atlas/imports/" + UUID.randomUUID(), null, auth);
        ResponseEntity<String> movement = multipart("/api/atlas/movement-analyses", new LinkedMultiValueMap<>(), auth);

        for (ResponseEntity<String> res : new ResponseEntity[] {upload, list, one, movement}) {
            assertThat(res.getStatusCode().value()).isIn(404, 405);
        }
        assertThat(context.getBeansOfType(ImportProposalService.class)).isEmpty();
        assertThat(context.getBeansOfType(MovementAnalysisService.class)).isEmpty();
    }
}
