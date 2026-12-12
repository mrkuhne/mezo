package io.mrkuhne.mezo.feature.atlas.vision.controller;

import io.mrkuhne.mezo.api.controller.AtlasImportApi;
import io.mrkuhne.mezo.api.dto.AtlasImportFieldPatch;
import io.mrkuhne.mezo.api.dto.AtlasImportList;
import io.mrkuhne.mezo.api.dto.AtlasImportProposal;
import io.mrkuhne.mezo.api.dto.AtlasImportResult;
import io.mrkuhne.mezo.feature.atlas.vision.service.ImportProposalService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

/** /api/atlas/imports (mezo-r36n9.420, W6) — mappings come from the generated {@link AtlasImportApi}. */
@RestController
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_IMPORT_SWITCH, havingValue = "true")
public class AtlasImportController implements AtlasImportApi {

    private final ImportProposalService service;
    private final CurrentUserId currentUserId;

    @Override
    public AtlasImportProposal createAtlasImport(MultipartFile file, String hint, String note) {
        return service.create(currentUserId.get(), file, hint, note);
    }

    @Override
    public AtlasImportList listAtlasImports(String status) {
        return AtlasImportList.builder().proposals(new ArrayList<>(service.list(currentUserId.get(), status))).build();
    }

    @Override
    public AtlasImportProposal getAtlasImport(UUID id) {
        return service.get(currentUserId.get(), id);
    }

    @Override
    public AtlasImportProposal correctAtlasImportFields(UUID id, List<AtlasImportFieldPatch> patches) {
        return service.correct(currentUserId.get(), id, patches);
    }

    @Override
    public AtlasImportResult confirmAtlasImport(UUID id) {
        return service.confirm(currentUserId.get(), id);
    }

    @Override
    public AtlasImportResult undoAtlasImport(UUID id) {
        return service.undo(currentUserId.get(), id);
    }

    @Override
    public AtlasImportProposal discardAtlasImport(UUID id) {
        return service.discard(currentUserId.get(), id);
    }
}
