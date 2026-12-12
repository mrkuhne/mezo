package io.mrkuhne.mezo.feature.atlas.twin.service.source;

import io.mrkuhne.mezo.api.dto.AtlasTwinEvidenceItem;
import io.mrkuhne.mezo.api.dto.CompanionPreferencesRequest;
import io.mrkuhne.mezo.api.dto.CompanionPreferencesResponse;
import io.mrkuhne.mezo.feature.atlas.twin.TwinAction;
import io.mrkuhne.mezo.feature.atlas.twin.TwinCategory;
import io.mrkuhne.mezo.feature.atlas.twin.TwinContext;
import io.mrkuhne.mezo.feature.atlas.twin.TwinDetailParts;
import io.mrkuhne.mezo.feature.atlas.twin.TwinItem;
import io.mrkuhne.mezo.feature.atlas.twin.TwinNodes;
import io.mrkuhne.mezo.feature.atlas.twin.TwinSource;
import io.mrkuhne.mezo.feature.companion.entity.CompanionPreferencesEntity;
import io.mrkuhne.mezo.feature.companion.repository.CompanionPreferencesRepository;
import io.mrkuhne.mezo.feature.companion.service.CompanionPreferencesService;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/**
 * What the owner wrote in his own settings: the "about me" text, his instructions and the tone. Editing goes through
 * {@link CompanionPreferencesService}; deleting clears the text (or resets the tone to its default).
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_TWIN_SWITCH, FeaturesConfiguration.COMPANION_SWITCH}, havingValue = "true")
public class PreferenceSource implements TwinSource {

    public static final String STORE = "companion_preferences";
    static final String ABOUT_ME = "about_me";
    static final String INSTRUCTIONS = "custom_instructions";
    static final String PERSONALITY = "personality";

    private final CompanionPreferencesRepository repository;
    private final CompanionPreferencesService service;

    @Override
    public String kind() {
        return "preference";
    }

    @Override
    public List<TwinItem> items(TwinContext ctx) {
        List<TwinItem> out = new ArrayList<>();
        Optional<CompanionPreferencesEntity> row = repository.findByCreatedByAndDeletedFalse(ctx.owner());
        if (row.isEmpty()) {
            return out;
        }
        CompanionPreferencesEntity e = row.get();
        if (!e.getAboutMe().isBlank()) {
            out.add(node(ctx, e, ABOUT_ME, e.getAboutMe(), ctx.t("Amit magadról írtál a beállításokban", "What you wrote about yourself in the settings")));
        }
        if (!e.getCustomInstructions().isBlank()) {
            out.add(node(ctx, e, INSTRUCTIONS, e.getCustomInstructions(), ctx.t("A saját utasításaid", "Your own instructions")));
        }
        if (!"default".equals(e.getPersonality())) {
            out.add(node(ctx, e, PERSONALITY, ctx.t("Beszédstílus: ", "Tone: ") + e.getPersonality(),
                ctx.t("A választott hangnem a beállításokban", "The tone you chose in the settings")));
        }
        return out;
    }

    private TwinItem node(TwinContext ctx, CompanionPreferencesEntity e, String name, String label, String detail) {
        return TwinNodes.node(kind(), name, TwinCategory.PREFERENCE, label, STORE).detail(detail)
            .provenance(TwinNodes.provenance("preference", STORE + ":" + name, e.getCreatedAt(), null, null, "confirmed", null))
            .actions(TwinAction.CORRECT, TwinAction.DELETE).build();
    }

    @Override
    public Optional<TwinItem> act(TwinContext ctx, TwinItem item, TwinAction action, String text) {
        String name = item.node().getId().substring(kind().length() + 1);
        CompanionPreferencesResponse cur = service.get(ctx.owner());
        String about = cur.getAboutMe();
        String instructions = cur.getCustomInstructions();
        CompanionPreferencesRequest.PersonalityEnum personality = CompanionPreferencesRequest.PersonalityEnum.fromValue(cur.getPersonality().getValue());
        boolean delete = action == TwinAction.DELETE;
        if (!delete && action != TwinAction.CORRECT) {
            throw TwinSource.unsupported();
        }
        String value = delete ? "" : text == null ? "" : text.strip();
        if (!delete && (value.isEmpty() || value.length() > 4000)) {
            throw new SystemRuntimeErrorException(SystemMessage.error("ATLAS_TWIN_TEXT_INVALID").build(), HttpStatus.BAD_REQUEST);
        }
        switch (name) {
            case ABOUT_ME -> about = value;
            case INSTRUCTIONS -> instructions = value;
            case PERSONALITY -> personality = delete ? CompanionPreferencesRequest.PersonalityEnum.DEFAULT : tone(value);
            default -> throw TwinSource.notFound();
        }
        service.update(ctx.owner(), CompanionPreferencesRequest.builder().aboutMe(about).customInstructions(instructions)
            .useLearnedProfile(cur.getUseLearnedProfile()).personality(personality).stepsOpen(cur.getStepsOpen())
            .followUps(cur.getFollowUps()).build());
        return item(ctx, name);
    }

    private static CompanionPreferencesRequest.PersonalityEnum tone(String value) {
        for (CompanionPreferencesRequest.PersonalityEnum p : CompanionPreferencesRequest.PersonalityEnum.values()) {
            if (p.getValue().equals(value)) {
                return p;
            }
        }
        throw new SystemRuntimeErrorException(SystemMessage.error("ATLAS_TWIN_TEXT_INVALID").build(), HttpStatus.BAD_REQUEST);
    }

    @Override
    public TwinDetailParts detail(TwinContext ctx, TwinItem item) {
        AtlasTwinEvidenceItem own = AtlasTwinEvidenceItem.builder().id(item.node().getId()).kind("text")
            .label(ctx.t("Te írtad be a beállításokban", "You entered this in the settings")).build();
        return new TwinDetailParts(List.of(own), null, List.of(), List.of());
    }
}
