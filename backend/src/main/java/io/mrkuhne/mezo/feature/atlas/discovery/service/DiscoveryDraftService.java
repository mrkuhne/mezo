package io.mrkuhne.mezo.feature.atlas.discovery.service;

import io.mrkuhne.mezo.api.dto.AtlasExperimentDraft;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasLanguage;
import io.mrkuhne.mezo.feature.atlas.experiment.MetricLabels;
import io.mrkuhne.mezo.feature.atlas.experiment.service.ExperimentDraftService;
import io.mrkuhne.mezo.feature.companion.service.MetricDomain;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Turns a discovery into an experiment draft from a safe, fixed template per domain of the first variable (sleep, training,
 * food, body, mind). The template asks for a small, reversible, ordinary-life change; it still goes through the same
 * safety screen as every draft. A discovery whose first variable has no safe template (for example a fixed measurement)
 * is a 409: nothing is invented.
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.ATLAS_DISCOVERY_SWITCH, FeaturesConfiguration.COMPANION_SWITCH},
    havingValue = "true")
public class DiscoveryDraftService {

    private final DiscoveryService discoveries;
    private final ObjectProvider<ExperimentDraftService> drafts;
    private final AtlasLanguage language;

    @Transactional(readOnly = true)
    public AtlasExperimentDraft draft(UUID owner, UUID id) {
        DiscoveryService.Built built = discoveries.get(owner, id, false);
        ExperimentDraftService draftService = drafts.getIfAvailable();
        if (draftService == null) { // the experiment switch is off: no draft can be offered, same answer as no safe template
            throw new SystemRuntimeErrorException(SystemMessage.error("ATLAS_DISCOVERY_NO_TEMPLATE").build(), HttpStatus.CONFLICT);
        }
        DiscoveryStatsService.Fit fit = built.fit();
        String lang = language.of(owner);
        boolean en = "en".equals(lang);
        MetricDomain domain = fit.x().domain();
        String protocol = switch (domain) {
            case SLEEP -> en ? "Go to bed at the same time every night for the period, about 30 minutes earlier than usual. Nothing else changes."
                : "Az időszak alatt minden este ugyanabban az időben fekszel le, nagyjából 30 perccel korábban a szokottnál. Más nem változik.";
            case TRAIN -> en ? "Keep your usual training but add one easy 20-minute walk on rest days. Nothing else changes."
                : "A megszokott edzésed marad, a pihenőnapokon pedig beiktatsz egy könnyű, 20 perces sétát. Más nem változik.";
            case FUEL -> en ? "Eat your usual amount but spread it over a steady schedule: meals at about the same times every day. Nothing else changes."
                : "Annyit eszel, amennyit szoktál, de állandó rendben: nagyjából minden nap ugyanabban az időben. Más nem változik.";
            case BODY -> en ? "Take a short, relaxed 10-minute walk after your main meal each day. Nothing else changes."
                : "A főétkezés után minden nap teszel egy rövid, nyugodt 10 perces sétát. Más nem változik.";
            case MIND -> en ? "Spend 5 quiet minutes each evening winding down without a screen. Nothing else changes."
                : "Minden este 5 csendes percet töltesz a lefekvés előtti lecsendesedéssel, képernyő nélkül. Más nem változik.";
            default -> null;
        };
        if (protocol == null || MetricLabels.parse(fit.x().wireKey()).isEmpty()) {
            throw new SystemRuntimeErrorException(SystemMessage.error("ATLAS_DISCOVERY_NO_TEMPLATE").build(), HttpStatus.CONFLICT);
        }
        String xLabel = MetricLabels.of(fit.x(), lang);
        String yLabel = MetricLabels.of(fit.y(), lang);
        String direction = "negative".equals(fit.direction()) ? "down" : "up";
        String hypothesis = en
            ? "If " + xLabel + " goes up, " + yLabel + " may go " + direction + " (so far an association, not a proven cause)."
            : "Ha nő a(z) " + xLabel + ", a(z) " + yLabel + " " + ("up".equals(direction) ? "nőhet" : "csökkenhet")
                + " (eddig csak együttjárás, nem bizonyított ok).";
        var spec = new ExperimentDraftService.DraftSpec(
            cut(en ? "Trying: " + xLabel + " and " + yLabel : "Kipróbálom: " + xLabel + " és " + yLabel, 120),
            cut(hypothesis, 400), null, protocol,
            List.of(new ExperimentDraftService.MetricInput(fit.y().wireKey(), true)),
            direction, 14, 14, id, false);
        return draftService.prepare(owner, spec).draft();
    }

    private static String cut(String s, int max) {
        return s.length() <= max ? s : s.substring(0, max - 1) + "…";
    }
}
