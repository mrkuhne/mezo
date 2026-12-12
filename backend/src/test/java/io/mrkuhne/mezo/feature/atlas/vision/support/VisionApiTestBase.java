package io.mrkuhne.mezo.feature.atlas.vision.support;

import static org.assertj.core.api.Assertions.assertThat;

import io.mrkuhne.mezo.api.dto.AtlasImportProposal;
import io.mrkuhne.mezo.api.dto.AtlasImportResult;
import io.mrkuhne.mezo.feature.auth.OwnerProperties;
import io.mrkuhne.mezo.feature.auth.repository.AppUserRepository;
import io.mrkuhne.mezo.support.ApiIntegrationTest;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpEntity;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.util.MultiValueMap;
import org.springframework.test.context.ActiveProfiles;

/** Multipart helpers for the vision HTTP tests; the fake model answers by script or by sentinel. */
@ActiveProfiles("companion-fake")
public abstract class VisionApiTestBase extends ApiIntegrationTest {

    @Autowired private AppUserRepository appUserRepository;
    @Autowired private OwnerProperties ownerProperties;

    protected UUID ownerId() {
        return appUserRepository.findByEmail(ownerProperties.ownerEmail()).orElseThrow().getId();
    }

    protected ResponseEntity<String> upload(HttpHeaders auth, String fileName, String mime, byte[] bytes, String hint, String note) {
        MultiValueMap<String, Object> parts = new LinkedMultiValueMap<>();
        HttpHeaders fileHeaders = new HttpHeaders();
        fileHeaders.setContentType(MediaType.parseMediaType(mime));
        parts.add("file", new HttpEntity<>(photoPart(bytes, fileName), fileHeaders));
        if (hint != null) {
            parts.add("hint", hint);
        }
        if (note != null) {
            parts.add("note", note);
        }
        return multipart("/api/atlas/imports", parts, auth);
    }

    protected ResponseEntity<String> multipart(String path, MultiValueMap<String, Object> parts, HttpHeaders auth) {
        HttpHeaders headers = new HttpHeaders();
        if (auth != null) {
            headers.putAll(auth);
        }
        headers.setContentType(MediaType.MULTIPART_FORM_DATA);
        return rest.exchange(path, HttpMethod.POST, new HttpEntity<>(parts, headers), String.class);
    }

    protected AtlasImportProposal create(String fileName, String mime, byte[] bytes, String hint) {
        ResponseEntity<String> res = upload(ownerAuthHeaders(), fileName, mime, bytes, hint, null);
        assertThat(res.getStatusCode()).withFailMessage(res.getBody()).isEqualTo(HttpStatus.CREATED);
        return read(res.getBody(), AtlasImportProposal.class);
    }

    protected AtlasImportProposal createCsv(String resource) {
        return create(resource, "text/csv", VisionTestFiles.resource(resource), null);
    }

    protected AtlasImportResult confirm(UUID id) {
        return postForBody("/api/atlas/imports/" + id + "/confirm", null, ownerAuthHeaders(), HttpStatus.OK, AtlasImportResult.class);
    }

    protected AtlasImportResult undo(UUID id) {
        return postForBody("/api/atlas/imports/" + id + "/undo", null, ownerAuthHeaders(), HttpStatus.OK, AtlasImportResult.class);
    }

    protected <T> T read(String json, Class<T> type) {
        return objectMapper.readValue(json, type);
    }
}
