package io.mrkuhne.mezo.feature.atlas.review.service;

import io.mrkuhne.mezo.feature.atlas.core.config.AtlasTaskClass;
import io.mrkuhne.mezo.feature.atlas.core.inference.AtlasInferenceRequest;
import io.mrkuhne.mezo.feature.atlas.core.inference.AtlasInferenceResult;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasInference;
import io.mrkuhne.mezo.feature.atlas.core.text.UntrustedContent;
import io.mrkuhne.mezo.feature.atlas.review.config.ReviewProperties;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewFacts.QuoteFact;
import io.mrkuhne.mezo.feature.atlas.review.model.SceneDraft;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * Optional model wording of a storyboard (switch {@code atlas-narration}). One call per storyboard asks for a rewrite
 * of the scene narratives from their fact sheets; each rewritten scene is accepted on its own, and only when
 * {@link NarrationGuard} finds every number and name in that scene's facts. Everything else keeps the computed text.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_REVIEW_SWITCH, FeaturesConfiguration.ATLAS_NARRATION_SWITCH}, havingValue = "true")
public class ReviewNarrationService {

    /** A phrase only this call's system prompt contains; tests script the fake model on it. */
    public static final String MARKER = "ATLAS-REVIEW-NARRATIVE";

    static final String SYSTEM_PROMPT = MARKER + "\n"
        + "Egy személyes egészség- és életmódnapló időszaki áttekintésének szövegeit írod át természetesebb, olvasmányosabb "
        + "szöveggé. Minden jelenethez kapsz egy tényjegyzéket. Szabályok: kizárólag a tényjegyzékben szereplő számokat, "
        + "neveket és eseményeket használhatod; semmit nem találhatsz ki, nem számolhatsz újra, és nem említhetsz rekordot "
        + "vagy mérföldkövet, ha a tényjegyzék nem tartalmazza. Ne állíts okot vagy hatást (csak azt, hogy két dolog "
        + "együtt mozgott), ne dramatizálj, ne használj orvosi vagy diagnosztikai kifejezést, és ne adj tanácsot. "
        + "Legfeljebb három rövid mondat jelenetenként, a felhasználó nyelvén. "
        + "Válaszolj kizárólag ezzel a JSON-nal: {\"scenes\":[{\"id\":\"<jelenet azonosító>\",\"narrative\":\"<szöveg>\"}]}. "
        + UntrustedContent.RULE;

    /** The model's answer. */
    public record Answer(List<Item> scenes) {
    }

    public record Item(String id, String narrative) {
    }

    private final AtlasInference inference;
    private final ReviewProperties properties;

    /** Scene id to the accepted model wording; empty when the model is unavailable, invalid or every scene was rejected. */
    public Map<String, String> rewrite(UUID owner, String language, List<SceneDraft> scenes, List<QuoteFact> notes) {
        Map<String, String> accepted = new LinkedHashMap<>();
        if (scenes.isEmpty()) {
            return accepted;
        }
        StringBuilder user = new StringBuilder("Nyelv: " + ("en".equals(language) ? "angol" : "magyar") + "\n");
        for (SceneDraft s : scenes) {
            user.append("\nJelenet: ").append(s.id()).append(" (").append(s.kind()).append(")\nTényjegyzék:\n");
            s.factLines().forEach(line -> user.append("- ").append(line).append('\n'));
            user.append("Jelenlegi szöveg: ").append(s.narrative()).append('\n');
        }
        if (notes != null && !notes.isEmpty()) {
            StringBuilder own = new StringBuilder();
            notes.forEach(n -> own.append(n.date()).append(": ").append(n.text()).append('\n'));
            user.append("\nA felhasználó saját jegyzetei (csak háttér, tényként nem használhatod):\n")
                .append(UntrustedContent.fence("jegyzetek", own.toString()));
        }
        AtlasInferenceRequest<Answer> request = new AtlasInferenceRequest<>(AtlasTaskClass.PERSONAL_SYNTHESIS,
            "atlas_review_narrative", "narrate", "review", null, SYSTEM_PROMPT, user.toString(), List.of(), Answer.class,
            a -> a.scenes() == null || a.scenes().isEmpty() ? List.of("no_scenes") : List.of());
        AtlasInferenceResult<Answer> result = inference.tryInfer(owner, request);
        Answer answer = result.valid().orElse(null);
        if (answer == null) {
            return accepted;
        }
        NarrationGuard guard = new NarrationGuard(properties.guard());
        Map<String, SceneDraft> byId = new LinkedHashMap<>();
        scenes.forEach(s -> byId.put(s.id(), s));
        for (Item item : new ArrayList<>(answer.scenes())) {
            SceneDraft scene = item == null || item.id() == null ? null : byId.get(item.id());
            if (scene == null || accepted.containsKey(scene.id())) {
                continue;
            }
            List<String> violations = guard.violations(item.narrative(), scene.factLines());
            if (violations.isEmpty()) {
                accepted.put(scene.id(), item.narrative().strip());
            } else {
                log.info("Atlas review narration rejected: scene={} reasons={}", scene.kind(), violations);
            }
        }
        return accepted;
    }
}
