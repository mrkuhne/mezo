package io.mrkuhne.mezo.feature.atlas.view.resolver;

import io.mrkuhne.mezo.api.dto.AtlasChoicePayload;
import io.mrkuhne.mezo.api.dto.AtlasChoicePayloadOptionsInner;
import io.mrkuhne.mezo.api.dto.AtlasInsightPayload;
import io.mrkuhne.mezo.api.dto.AtlasQuestionPayload;
import io.mrkuhne.mezo.api.dto.AtlasRecommendationPayload;
import io.mrkuhne.mezo.api.dto.AtlasUncertainty;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlockResult;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlocks;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasResolveContext;
import io.mrkuhne.mezo.feature.atlas.core.block.StandardBlockPayloads;
import io.mrkuhne.mezo.feature.atlas.core.text.AtlasTextGuard;
import io.mrkuhne.mezo.feature.atlas.view.metric.ViewFormat;
import io.mrkuhne.mezo.feature.atlas.view.service.ViewToolkit;
import io.mrkuhne.mezo.feature.atlas.view.text.NumberCheck;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * The text kinds ({@code insight}, {@code recommendation}, {@code question}, {@code choice}): the model's wording.
 * A text may carry a number only when a data block of the same view shows it; it may not hold markup, dose or
 * diagnosis wording, and a statement about an association may not sound like a cause.
 */
@Component
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_VIEW_SWITCH, havingValue = "true")
public class TextResolver extends ScopedResolver {

    /** Kinds that only a chat answer may add (the stand-alone endpoint serves data kinds only). */
    public static final Set<String> KINDS = Set.of("insight", "recommendation", "question", "choice");

    public TextResolver(ViewToolkit kit) {
        super(kit);
    }

    @Override
    public Set<String> kinds() {
        return KINDS;
    }

    @Override
    protected AtlasBlockResult doResolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context) {
        String lang = lang(context);
        return switch (request.kind()) {
            case "insight" -> insight(request, lang);
            case "recommendation" -> recommendation(request, lang);
            case "question" -> question(request, lang);
            default -> choice(request, lang);
        };
    }

    private AtlasBlockResult insight(AtlasBlockRequest request, String lang) {
        String text = request.text("text").orElse(null);
        String refusal = check(List.of(text == null ? "" : text), 600, true, kit.scope().statistical()
            || "statistical".equals(request.text("basis").orElse("")), true, lang);
        if (text == null) {
            refusal = ViewFormat.pick(lang, "Hiányzik a szöveg.", "The text is missing.");
        }
        if (refusal != null) {
            return AtlasBlockResult.refused(refusal);
        }
        boolean statistical = kit.scope().statistical() || "statistical".equals(request.text("basis").orElse(""));
        String basis = statistical ? "statistical"
            : "measured".equals(request.text("basis").orElse("")) && !kit.scope().digests().isEmpty() ? "measured" : "model_text";
        List<String> reasons = new ArrayList<>(List.of("model_text"));
        if (statistical) {
            reasons.add("confounded");
        }
        AtlasUncertainty uncertainty = AtlasUncertainty.builder().level("moderate").reasons(reasons).build();
        return AtlasBlockResult.of(AtlasBlocks.of(StandardBlockPayloads.INSIGHT, null, text,
            AtlasInsightPayload.builder().text(text).basis(basis).build(), List.of(), uncertainty), List.of(), null);
    }

    private AtlasBlockResult recommendation(AtlasBlockRequest request, String lang) {
        String text = request.text("text").orElse(null);
        if (text == null) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "Hiányzik a szöveg.", "The text is missing."));
        }
        String reason = request.text("reason").orElse(null);
        String caution = request.text("caution").orElse(null);
        List<String> parts = new ArrayList<>(List.of(text));
        if (reason != null) {
            parts.add(reason);
        }
        if (caution != null) {
            parts.add(caution);
        }
        String refusal = check(parts, 600, false, kit.scope().statistical(), true, lang);
        if (refusal != null) {
            return AtlasBlockResult.refused(refusal);
        }
        String plain = text + (reason == null ? "" : " " + reason) + (caution == null ? "" : " " + caution);
        return AtlasBlockResult.of(AtlasBlocks.of(StandardBlockPayloads.RECOMMENDATION, null, plain,
            AtlasRecommendationPayload.builder().text(text).reason(reason).caution(caution).build()), List.of(), null);
    }

    private AtlasBlockResult question(AtlasBlockRequest request, String lang) {
        String text = request.text("text").orElse(null);
        if (text == null) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "Hiányzik a szöveg.", "The text is missing."));
        }
        String refusal = check(List.of(text), 300, false, false, true, lang);
        if (refusal != null) {
            return AtlasBlockResult.refused(refusal);
        }
        String kind = "yes_no".equals(request.text("answerKind").orElse("")) ? "yes_no" : "free_text";
        return AtlasBlockResult.of(AtlasBlocks.of(StandardBlockPayloads.QUESTION, null, text,
            AtlasQuestionPayload.builder().text(text).answerKind(kind).build()), List.of(), null);
    }

    private AtlasBlockResult choice(AtlasBlockRequest request, String lang) {
        String text = request.text("text").orElse(null);
        Object raw = request.params().get("options");
        List<AtlasChoicePayloadOptionsInner> options = new ArrayList<>();
        if (raw instanceof Iterable<?> items) {
            int i = 1;
            for (Object item : items) {
                String label = null;
                String message = null;
                if (item instanceof String s && !s.isBlank()) {
                    label = s.strip();
                    message = label;
                } else if (item instanceof Map<?, ?> m) {
                    label = str(m.get("label"));
                    message = str(m.get("message"));
                    label = label == null ? message : label;
                    message = message == null ? label : message;
                }
                if (label != null && options.size() < 6) {
                    options.add(AtlasChoicePayloadOptionsInner.builder().id("o" + i++).label(clip(label, 80)).message(clip(message, 300)).build());
                }
            }
        }
        if (text == null || options.size() < 2) {
            return AtlasBlockResult.refused(ViewFormat.pick(lang, "A választáshoz szöveg és legalább két lehetőség kell.",
                "A choice needs a text and at least two options."));
        }
        List<String> parts = new ArrayList<>(List.of(text));
        options.forEach(o -> {
            parts.add(o.getLabel());
            parts.add(o.getMessage());
        });
        String refusal = check(parts, 300, false, false, true, lang);
        if (refusal != null) {
            return AtlasBlockResult.refused(refusal);
        }
        return AtlasBlockResult.of(AtlasBlocks.of(StandardBlockPayloads.CHOICE, null,
            text + " " + String.join(" / ", options.stream().map(AtlasChoicePayloadOptionsInner::getLabel).toList()),
            AtlasChoicePayload.builder().text(text).options(options).build()), List.of(), null);
    }

    /** The first reason the texts cannot be shown, or null when they can. */
    private String check(List<String> texts, int max, boolean causalAlways, boolean causalWhenStatistical, boolean numbers, String lang) {
        for (String t : texts) {
            if (t == null) {
                continue;
            }
            List<String> violations = AtlasTextGuard.violations(t, max);
            if (!violations.isEmpty()) {
                return ViewFormat.pick(lang, "A szöveg nem megengedett formát tartalmaz (" + violations.getFirst() + ").",
                    "The text has a form that is not allowed (" + violations.getFirst() + ").");
            }
            String lower = t.toLowerCase(Locale.ROOT);
            var terms = kit.props().terms();
            if (any(lower, terms.medication())) {
                return ViewFormat.pick(lang, "Gyógyszerről vagy adagolásról nem írhatsz tanácsot.", "No advice about medication or dosage may be written.");
            }
            if (any(lower, terms.diagnosis())) {
                return ViewFormat.pick(lang, "Diagnózist nem mondhatsz ki.", "No diagnosis may be stated.");
            }
            if ((causalAlways || causalWhenStatistical) && any(lower, terms.causal())) {
                return ViewFormat.pick(lang, "Az összefüggés nem ok-okozat: használd az „együtt jár” megfogalmazást.",
                    "An association is not a cause: use wording like \"goes with\".");
            }
        }
        if (numbers) {
            List<String> missing = NumberCheck.unsourced(String.join(" ", texts), kit.scope().digests());
            if (!missing.isEmpty()) {
                return ViewFormat.pick(lang,
                    "Szám forrás nélkül: " + String.join(", ", missing) + ". Csak a megjelenített adatblokkokban szereplő számot idézheted.",
                    "Number without a source: " + String.join(", ", missing) + ". Only quote numbers that a shown data block contains.");
            }
        }
        return null;
    }

    private static boolean any(String lower, List<String> terms) {
        return terms.stream().anyMatch(t -> !t.isBlank() && lower.contains(t.toLowerCase(Locale.ROOT)));
    }

    private static String str(Object o) {
        return o instanceof String s && !s.isBlank() ? s.strip() : null;
    }

    private static String clip(String s, int max) {
        return s.length() <= max ? s : s.substring(0, max);
    }
}
