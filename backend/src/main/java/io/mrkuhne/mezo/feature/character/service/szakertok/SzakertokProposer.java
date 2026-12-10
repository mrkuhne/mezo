package io.mrkuhne.mezo.feature.character.service.szakertok;

import tools.jackson.databind.ObjectMapper;
import io.mrkuhne.mezo.feature.auth.service.PromptPersona;
import io.mrkuhne.mezo.feature.character.config.SzakertokProperties;
import io.mrkuhne.mezo.feature.character.entity.CharacterClaimEntity;
import io.mrkuhne.mezo.feature.character.repository.CharacterClaimRepository;
import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentEntity;
import io.mrkuhne.mezo.feature.proactive.repository.ExperimentRepository;
import io.mrkuhne.mezo.feature.proactive.service.DailyMetricReader;
import io.mrkuhne.mezo.feature.season.entity.SeasonExperimentEntity;
import io.mrkuhne.mezo.feature.season.repository.SeasonExperimentRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * Lets one expert offer one experiment (Szakértők, mezo-r36n9.362 S2, builder's call 4): at most one LLM call a day,
 * grounded on the owner's ACTIVE opinions, with a strict-JSON answer that CODE validates — the claim exists and
 * belongs to that expert, the measured value is one he has data for (≥ {@code minCoveredDays} of the last 14 days),
 * the direction is up or down. Anything else is discarded with a WARN and nothing is saved. No notification of any kind.
 *
 * <p>Guards (builder's call 11): no council experiment proposed, running or waiting for his decision; no season
 * experiment running; the last council offer was not dismissed within the last 7 days.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = {FeaturesConfiguration.CHARACTER_SWITCH, FeaturesConfiguration.COMPANION_SWITCH,
        FeaturesConfiguration.PROACTIVE_SWITCH}, havingValue = "true")
public class SzakertokProposer {

    /** Prompt prefix the fake dispatches on — MIRRORED as a literal in FakeCompanionLlm (cycle rule). */
    public static final String EXPERIMENT_MARKER = "SZAKERTOK-KISERLET-FELADAT";

    static final int OFFER_QUIET_DAYS = 7;
    static final int TOTAL_DAYS = 14;
    static final int MAX_TITLE = 80;
    static final int MAX_ASK = 60;
    private static final int MAX_OPINIONS = 30;

    private static final LlmCallContext CONTEXT = new LlmCallContext("character", "szakertok-experiment", "expert", null);

    private static final String PROMPT = EXPERIMENT_MARKER + "\n"
            + "Te vagy a profilozó csapat egyik szakértőjének a hangja. Javasolj {{NÉV}} számára EGY 14 napos "
            + "kísérletet, KIZÁRÓLAG az alábbi VÉLEMÉNYEK egyikéből kiindulva. A kísérlet egy kis, konkrét szokás, amit "
            + "minden este meg tud csinálni vagy ki tud hagyni; a hatását egy MÉRHETŐ ÉRTÉK-en nézzük, amit a "
            + "listából kell választanod. Számot vagy adatot kitalálni tilos; gyógyszer adagolására vonatkozó "
            + "változtatást SOHA ne javasolj. A kísérletet az a szakértő javasolja, akié a vélemény (expertKey = a "
            + "vélemény szakértője). Válaszolj KIZÁRÓLAG szigorú JSON-nal: {\"claimId\": \"a vélemény azonosítója\", "
            + "\"expertKey\": \"a vélemény szakértője\", \"title\": \"rövid cím, legfeljebb 80 karakter\", "
            + "\"hypothesis\": \"egy mondat: mit várunk és miért\", \"askText\": \"a napi kérdés ‚…tegnap?' "
            + "alakban, legfeljebb 60 karakter\", \"metricKey\": \"a MÉRHETŐ ÉRTÉKEK egyike\", "
            + "\"expectedDirection\": \"up|down\"}";

    private final ExperimentRepository experiments;
    private final SeasonExperimentRepository seasonExperiments;
    private final CharacterClaimRepository claims;
    private final DailyMetricReader metrics;
    private final CouncilExperimentService council;
    private final SzakertokProperties properties;
    private final CompanionLlm companionLlm;
    private final LlmCallContextHolder llmCallContextHolder;
    private final PromptPersona promptPersona;
    private final ObjectMapper objectMapper;

    record Parsed(String claimId, String expertKey, String title, String hypothesis, String askText,
                  String metricKey, String expectedDirection) {}

    /** The offer saved today, or empty (a guard held, nothing to ground on, or the answer was not valid). */
    public Optional<ExperimentEntity> proposeExperiment(UUID owner, LocalDate today) {
        if (guardHolds(owner, today)) {
            return Optional.empty();
        }
        List<CharacterClaimEntity> opinions = claims.findByCreatedByAndStatusOrderByConfidenceDesc(owner, "ACTIVE")
                .stream()
                .filter(c -> !Boolean.TRUE.equals(c.getSensitive()) && SzakertokCatalog.shown(c.getProposedBy()))
                .limit(MAX_OPINIONS).toList();
        Map<String, Integer> coverage = coverage(owner, today);
        if (opinions.isEmpty() || coverage.isEmpty()) {
            return Optional.empty();
        }
        String answer = llmCallContextHolder.runWith(CONTEXT,
                () -> companionLlm.completeSmart(promptPersona.render(owner, PROMPT), payload(opinions, coverage)));
        Parsed parsed = parse(answer);
        Optional<ExperimentEntity> row = parsed == null ? Optional.empty() : validate(owner, parsed, coverage);
        if (row.isEmpty()) {
            log.warn("Szakértők experiment proposal for {} discarded", owner);
            return Optional.empty();
        }
        return Optional.of(experiments.saveAndFlush(row.get()));
    }

    private boolean guardHolds(UUID owner, LocalDate today) {
        if (council.offer(owner).isPresent() || council.active(owner).isPresent()
                || council.undecidedResult(owner).isPresent()) {
            return true;
        }
        if (!seasonExperiments.findByCreatedByAndStatus(owner, SeasonExperimentEntity.STATUS_RUNNING).isEmpty()) {
            return true;
        }
        Instant quietSince = today.minusDays(OFFER_QUIET_DAYS).atStartOfDay(SzakertokFeedService.ZONE).toInstant();
        return experiments.findByCreatedByAndSourceAndStatusInAndDeletedFalseOrderByGeneratedAtDesc(
                        owner, ExperimentEntity.SOURCE_COUNCIL, List.of(ExperimentEntity.STATUS_DISMISSED)).stream()
                .anyMatch(e -> e.getDecidedAt() != null && e.getDecidedAt().isAfter(quietSince));
    }

    /** Measured values with enough data in the last 14 days, with how many days. */
    private Map<String, Integer> coverage(UUID owner, LocalDate today) {
        Map<String, Integer> out = new LinkedHashMap<>();
        for (String metric : DailyMetricReader.METRICS) {
            int covered = metrics.coveredDays(owner, metric, today.minusDays(14), today.minusDays(1));
            if (covered >= properties.minCoveredDays()) {
                out.put(metric, covered);
            }
        }
        return out;
    }

    private String payload(List<CharacterClaimEntity> opinions, Map<String, Integer> coverage) {
        StringBuilder sb = new StringBuilder("VÉLEMÉNYEK ([claimId] szakértő: szöveg):\n");
        for (CharacterClaimEntity c : opinions) {
            sb.append('[').append(c.getId()).append("] ").append(c.getProposedBy()).append(": ")
                    .append(c.getText().strip().replaceAll("\\s+", " ")).append('\n');
        }
        sb.append("\nMÉRHETŐ ÉRTÉKEK (kulcs, név, ennyi napról van adat az utolsó 14-ből):\n");
        coverage.forEach((metric, days) -> sb.append(metric).append(" (").append(DailyMetricReader.label(metric))
                .append("): ").append(days).append(" nap\n"));
        sb.append("\nIRÁNYOK: up | down");
        return sb.toString();
    }

    private Optional<ExperimentEntity> validate(UUID owner, Parsed p, Map<String, Integer> coverage) {
        UUID claimId;
        try {
            claimId = UUID.fromString(p.claimId());
        } catch (RuntimeException e) {
            return Optional.empty();
        }
        Optional<CharacterClaimEntity> claim = claims.findByIdAndCreatedBy(claimId, owner)
                .filter(c -> "ACTIVE".equals(c.getStatus()) && !Boolean.TRUE.equals(c.getSensitive())
                        && SzakertokCatalog.shown(c.getProposedBy()));
        if (claim.isEmpty() || !claim.get().getProposedBy().equals(p.expertKey())
                || blank(p.title()) || p.title().strip().length() > MAX_TITLE
                || blank(p.hypothesis()) || blank(p.askText()) || p.askText().strip().length() > MAX_ASK
                || !coverage.containsKey(p.metricKey())
                || !("up".equals(p.expectedDirection()) || "down".equals(p.expectedDirection()))) {
            return Optional.empty();
        }
        ExperimentEntity e = new ExperimentEntity();
        e.setCreatedBy(owner);
        e.setSource(ExperimentEntity.SOURCE_COUNCIL);
        e.setStatus(ExperimentEntity.STATUS_PROPOSED);
        e.setExpertKey(p.expertKey());
        e.setSourceClaimId(claimId);
        e.setTitle(p.title().strip());
        e.setHypothesis(p.hypothesis().strip());
        e.setAskText(p.askText().strip());
        e.setMetricKey(p.metricKey());
        e.setExpectedDirection(p.expectedDirection());
        e.setTotalDays(TOTAL_DAYS);
        e.setGeneratedAt(Instant.now().truncatedTo(ChronoUnit.MICROS));
        return Optional.of(e);
    }

    private Parsed parse(String answer) {
        if (answer == null) {
            return null;
        }
        int start = answer.indexOf('{');
        int end = answer.lastIndexOf('}');
        if (start < 0 || end <= start) {
            return null;
        }
        try {
            return objectMapper.readValue(answer.substring(start, end + 1), Parsed.class);
        } catch (Exception e) {
            log.warn("Szakértők experiment answer failed to parse: {}", e.getMessage());
            return null;
        }
    }

    private static boolean blank(String s) {
        return s == null || s.isBlank();
    }
}
