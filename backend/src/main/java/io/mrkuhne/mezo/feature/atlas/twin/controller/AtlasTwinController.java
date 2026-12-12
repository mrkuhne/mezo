package io.mrkuhne.mezo.feature.atlas.twin.controller;

import io.mrkuhne.mezo.api.controller.AtlasTwinApi;
import io.mrkuhne.mezo.api.dto.AtlasTwin;
import io.mrkuhne.mezo.api.dto.AtlasTwinCorrectRequest;
import io.mrkuhne.mezo.api.dto.AtlasTwinDataUse;
import io.mrkuhne.mezo.api.dto.AtlasTwinDataUseUpdate;
import io.mrkuhne.mezo.api.dto.AtlasTwinNode;
import io.mrkuhne.mezo.api.dto.AtlasTwinNodeDetail;
import io.mrkuhne.mezo.api.dto.AtlasTwinRejectRequest;
import io.mrkuhne.mezo.feature.atlas.twin.TwinAction;
import io.mrkuhne.mezo.feature.atlas.twin.service.TwinAssembler;
import io.mrkuhne.mezo.feature.atlas.twin.service.TwinDataUseService;
import io.mrkuhne.mezo.feature.atlas.twin.service.TwinNodeService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.CurrentUserId;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.RestController;

/** /api/atlas/twin/** (mezo-r36n9.420) — mappings and validation come from the generated {@link AtlasTwinApi}. */
@RestController
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_TWIN_SWITCH, FeaturesConfiguration.COMPANION_SWITCH}, havingValue = "true")
public class AtlasTwinController implements AtlasTwinApi {

    private final TwinAssembler assembler;
    private final TwinNodeService nodes;
    private final TwinDataUseService dataUse;
    private final CurrentUserId currentUserId;

    @Override
    public AtlasTwin listAtlasTwin(String category, String q, Integer limit, Integer offset) {
        return assembler.assemble(currentUserId.get(), category, q, limit, offset);
    }

    @Override
    public AtlasTwinNodeDetail getAtlasTwinNode(String kind, String id) {
        return nodes.detail(currentUserId.get(), kind, id);
    }

    @Override
    public AtlasTwinNode confirmAtlasTwinNode(String kind, String id) {
        return nodes.act(currentUserId.get(), kind, id, TwinAction.CONFIRM, null);
    }

    @Override
    public AtlasTwinNode rejectAtlasTwinNode(String kind, String id, AtlasTwinRejectRequest request) {
        TwinNodeService.validReason(request == null ? null : request.getReason());
        return nodes.act(currentUserId.get(), kind, id, TwinAction.REJECT, null);
    }

    @Override
    public AtlasTwinNode correctAtlasTwinNode(String kind, String id, AtlasTwinCorrectRequest request) {
        return nodes.act(currentUserId.get(), kind, id, TwinAction.CORRECT, request.getText());
    }

    @Override
    public void deleteAtlasTwinNode(String kind, String id) {
        nodes.act(currentUserId.get(), kind, id, TwinAction.DELETE, null);
    }

    @Override
    public AtlasTwinDataUse getAtlasTwinDataUse() {
        return dataUse.get(currentUserId.get());
    }

    @Override
    public AtlasTwinDataUse putAtlasTwinDataUse(AtlasTwinDataUseUpdate update) {
        return dataUse.put(currentUserId.get(), update);
    }
}
