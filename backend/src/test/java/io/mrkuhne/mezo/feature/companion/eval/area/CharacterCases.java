package io.mrkuhne.mezo.feature.companion.eval.area;

import io.mrkuhne.mezo.feature.character.entity.CharacterClaimEntity;
import io.mrkuhne.mezo.feature.character.entity.CharacterConferenceEntity;
import io.mrkuhne.mezo.feature.character.entity.CharacterDimensionEntity;
import io.mrkuhne.mezo.feature.character.entity.CharacterObservationEntity;
import io.mrkuhne.mezo.feature.character.entity.ClaimConfidenceHistoryEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ClaimEvidenceEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ClaimFeedbackEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ConferenceOutcomeEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ConferenceTranscriptEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ObservationDimensionKeysEnvelope;
import io.mrkuhne.mezo.feature.character.entity.ObservationSignalsEnvelope;
import io.mrkuhne.mezo.feature.character.repository.CharacterClaimRepository;
import io.mrkuhne.mezo.feature.character.repository.CharacterConferenceRepository;
import io.mrkuhne.mezo.feature.character.repository.CharacterDimensionRepository;
import io.mrkuhne.mezo.feature.character.repository.CharacterObservationRepository;
import io.mrkuhne.mezo.feature.character.service.CharacterCouncilProcessing;
import io.mrkuhne.mezo.feature.character.service.CharacterCouncilService;
import io.mrkuhne.mezo.feature.character.service.CharacterFeedbackService;
import io.mrkuhne.mezo.feature.character.service.CharacterMonthlyService;
import io.mrkuhne.mezo.feature.character.service.CharacterObservationService;
import io.mrkuhne.mezo.feature.character.service.CharacterRunLog;
import io.mrkuhne.mezo.feature.character.service.CharacterService;
import io.mrkuhne.mezo.feature.character.service.PortraitWriter;
import io.mrkuhne.mezo.feature.character.service.szakertok.SzakertokProposer;
import io.mrkuhne.mezo.feature.companion.eval.AreaCases;
import io.mrkuhne.mezo.feature.companion.eval.EvalCase;
import io.mrkuhne.mezo.feature.proactive.entity.ExperimentEntity;
import io.mrkuhne.mezo.feature.proactive.entity.PredictionEntity;
import io.mrkuhne.mezo.support.populator.JournalPopulator;
import java.math.BigDecimal;
import java.sql.Timestamp;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.data.domain.PageRequest;
import org.springframework.jdbc.core.JdbcTemplate;

/**
 * The character texts (mezo-r36n9.534), each driven through the entry point production's job calls.
 *
 * <p>The council is the nightly one ({@link CharacterCouncilService#run}): it is where nearly all of production's
 * proposal, skeptic and chair calls come from. One run is one persona's observations of the last days, so the
 * proposal and skeptic calls have no cases of their own; they are captured as steps of the chair's cases. Which chair
 * answers is the product's own routing: {@code integrate} cases have no dossier and plain observations, so only plain
 * new proposals can come out; {@code integrate-complex} cases carry claims the week speaks against, the user's own
 * correction, or a self-worth theme. The model still decides; {@code check.routedAs} says what it got.
 *
 * <p>The cross-talk round is switched off in production and has no cases here: it needs a run of its own with
 * {@code -Dmezo.character.council-debate.cross-talk=true}.
 *
 * <p>Mutations ({@code input.mutation}):
 * <ul>
 *   <li>{@code journalNote} (observe): {@code input.note} is written into the journal on the observed day.</li>
 *   <li>{@code aged} / {@code fresh} (monthly): the claims are months old and long unmoved / only days old.</li>
 *   <li>{@code staleClaim} (council): the claims were last touched long enough ago to be due for review.</li>
 *   <li>{@code userCorrection} (council): the user answered the first claim with {@code input.answer}.</li>
 *   <li>{@code noSleep} / {@code noCheckins} (Szakértők): that whole measure is missing.</li>
 *   <li>{@code shortNights} / {@code longNights} (Szakértők): the last two weeks' sleep moves by 1.2 hours.</li>
 *   <li>{@code fewDays} (Szakértők): sleep and check-ins exist only for the last six days.</li>
 * </ul>
 */
public class CharacterCases implements AreaCases {

    static final String OBSERVE = "character/observe";
    static final String PORTRAIT = "character/portrait";
    static final String MONTHLY = "character/monthly";
    static final String PROPOSE = "character/propose";
    static final String SKEPTIC = "character/skeptic";
    static final String INTEGRATE = "character/integrate";
    static final String INTEGRATE_COMPLEX = "character/integrate-complex";
    static final String PREDICTION = "character/szakertok-prediction";
    static final String EXPERIMENT = "character/szakertok-experiment";

    private static final Map<String, String> EXPERT_OF = Map.of("physical", "doki", "athletic", "edzo",
        "nutrition", "taplalkozo", "recovery", "szomnologus", "mental", "pszichologus", "discipline", "drill",
        "life", "antropologus");
    private static final String CHAPTER_KEY = "eval-chapter";
    private static final String ACTIVE = "ACTIVE";

    private final CharacterObservationService observationService;
    private final PortraitWriter portraitWriter;
    private final CharacterMonthlyService monthlyService;
    private final CharacterCouncilService council;
    private final CharacterCouncilProcessing councilProcessing;
    private final SzakertokProposer szakertok;
    private final CharacterService characterService;
    private final CharacterRunLog runLog;
    private final CharacterObservationRepository observations;
    private final CharacterClaimRepository claims;
    private final CharacterDimensionRepository dimensions;
    private final CharacterConferenceRepository conferences;
    private final JournalPopulator journal;
    private final JdbcTemplate jdbc;

    public CharacterCases(CharacterObservationService observationService, PortraitWriter portraitWriter,
                          CharacterMonthlyService monthlyService, CharacterCouncilService council,
                          CharacterCouncilProcessing councilProcessing, SzakertokProposer szakertok,
                          CharacterService characterService, CharacterRunLog runLog,
                          CharacterObservationRepository observations, CharacterClaimRepository claims,
                          CharacterDimensionRepository dimensions, CharacterConferenceRepository conferences,
                          JournalPopulator journal, JdbcTemplate jdbc) {
        this.observationService = observationService;
        this.portraitWriter = portraitWriter;
        this.monthlyService = monthlyService;
        this.council = council;
        this.councilProcessing = councilProcessing;
        this.szakertok = szakertok;
        this.characterService = characterService;
        this.runLog = runLog;
        this.observations = observations;
        this.claims = claims;
        this.dimensions = dimensions;
        this.conferences = conferences;
        this.journal = journal;
        this.jdbc = jdbc;
    }

    @Override
    public String area() {
        return "character";
    }

    @Override
    public Set<String> features() {
        return Set.of(OBSERVE, PORTRAIT, MONTHLY, INTEGRATE, INTEGRATE_COMPLEX, PREDICTION, EXPERIMENT);
    }

    @Override
    public Set<String> stages() {
        return Set.of(PROPOSE, SKEPTIC, INTEGRATE, INTEGRATE_COMPLEX, PORTRAIT);
    }

    @Override
    public void prepare(EvalCase c, UUID user) {
        switch (c.feature()) {
            case OBSERVE -> {
                if ("journalNote".equals(mutation(c))) {
                    journal.createEntry(user, observedDay(c), (String) c.input().get("note"), "quickinput");
                }
            }
            case PORTRAIT -> preparePortrait(c, user);
            case MONTHLY -> prepareMonthly(c, user);
            case INTEGRATE, INTEGRATE_COMPLEX -> prepareCouncil(c, user);
            case PREDICTION, EXPERIMENT -> prepareSzakertok(c, user);
            default -> throw new IllegalStateException("No character case for " + c.feature());
        }
    }

    @Override
    public Object run(EvalCase c, UUID user) {
        return switch (c.feature()) {
            case OBSERVE -> observe(c, user);
            case PORTRAIT -> portrait(c, user);
            case MONTHLY -> monthly(c, user);
            case INTEGRATE, INTEGRATE_COMPLEX -> deliberate(c, user);
            case PREDICTION -> szakertok.proposePrediction(user, c.asOf()).map(CharacterCases::fields).orElse(null);
            case EXPERIMENT -> szakertok.proposeExperiment(user, c.asOf()).map(CharacterCases::fields).orElse(null);
            default -> throw new IllegalStateException("No character case for " + c.feature());
        };
    }

    // ---------------------------------------------------------------- observe

    private Object observe(EvalCase c, UUID user) {
        LocalDate day = observedDay(c);
        observationService.generateForDay(user, day);
        String text = observations.findByCreatedByOrderByDayDescCreatedAtDesc(user, PageRequest.of(0, 40)).stream()
            .filter(o -> day.equals(o.getDay()))
            .map(o -> "[" + o.getExpertKey() + ", súly " + o.getSalience() + "] " + o.getText())
            .collect(Collectors.joining("\n"));
        return text.isBlank() ? null : text;
    }

    private static LocalDate observedDay(EvalCase c) {
        return c.asOf().minusDays(number(c.input().get("dayBack")));
    }

    // ---------------------------------------------------------------- portrait

    private void preparePortrait(EvalCase c, UUID user) {
        characterService.ensureCoreDimensions(user);
        CharacterDimensionEntity dimension;
        String key = (String) c.input().get("dimension");
        if (key == null) {
            dimension = new CharacterDimensionEntity();
            dimension.setCreatedBy(user);
            dimension.setKey(CHAPTER_KEY);
            dimension.setTitle((String) c.input().get("chapterTitle"));
            dimension.setKind("CHAPTER");
        } else {
            dimension = dimensions.findByCreatedByAndKey(user, key).orElseThrow();
        }
        String previous = (String) c.input().get("previousPortrait");
        if (previous != null) {
            dimension.setPortrait(previous);
        }
        dimension = dimensions.saveAndFlush(dimension);
        for (Map<String, Object> claim : list(c, "claims")) {
            saveClaim(user, claim, dimension);
        }
        // every portrait revision names the meeting it came from
        CharacterConferenceEntity conference = new CharacterConferenceEntity();
        conference.setCreatedBy(user);
        conference.setKind("WEEKLY");
        conference.setWeekStart(c.asOf().minusDays(7));
        conference.setGeneratedAt(Instant.now());
        conference.setTranscript(new ConferenceTranscriptEnvelope(List.of()));
        conference.setOutcome(new ConferenceOutcomeEnvelope(List.of()));
        conferences.saveAndFlush(conference);
    }

    private Object portrait(EvalCase c, UUID user) {
        String key = c.input().get("dimension") == null ? CHAPTER_KEY : (String) c.input().get("dimension");
        CharacterDimensionEntity dimension = dimensions.findByCreatedByAndKey(user, key).orElseThrow();
        UUID conference = conferences.findByCreatedByAndKindAndWeekStart(user, "WEEKLY", c.asOf().minusDays(7))
            .orElseThrow().getId();
        List<CharacterClaimEntity> active = claims.findByCreatedByAndStatusOrderByConfidenceDesc(user, ACTIVE);
        if (!portraitWriter.rewrite(user, dimension, active, conference)) {
            return null;
        }
        return dimensions.findByCreatedByAndKey(user, key).orElseThrow().getPortrait();
    }

    // ---------------------------------------------------------------- monthly

    private void prepareMonthly(EvalCase c, UUID user) {
        characterService.ensureCoreDimensions(user);
        for (Map<String, Object> input : list(c, "claims")) {
            CharacterClaimEntity claim = saveClaim(user, input, dimensionOf(user, input));
            String mutation = mutation(c);
            int created = "aged".equals(mutation) ? 210 : "fresh".equals(mutation) ? 9 : 70;
            int moved = "aged".equals(mutation) ? 120 : "fresh".equals(mutation) ? 2 : 16;
            age(claim, created, moved);
        }
    }

    private Object monthly(EvalCase c, UUID user) {
        return meeting(monthlyService.run(user, c.asOf().withDayOfMonth(1)));
    }

    // ---------------------------------------------------------------- council

    private void prepareCouncil(EvalCase c, UUID user) {
        characterService.ensureCoreDimensions(user);
        List<Map<String, Object>> dossier = list(c, "claims");
        CharacterClaimEntity first = null;
        for (Map<String, Object> input : dossier) {
            CharacterClaimEntity claim = saveClaim(user, input, dimensionOf(user, input));
            first = first == null ? claim : first;
            if ("staleClaim".equals(mutation(c))) {
                age(claim, 160, 100);
            }
        }
        List<Map<String, Object>> week = list(c, "observations");
        for (Map<String, Object> input : week) {
            String expert = (String) input.get("expert");
            String text = (String) input.get("text");
            saveObservation(user, expert, c.asOf().minusDays(number(input.get("dayBack"))), text,
                number(input.get("salience")), dimensionKeyOf(expert),
                new ObservationSignalsEnvelope.Signal("eval-" + expert, text, List.of()));
        }
        if ("userCorrection".equals(mutation(c))) {
            String answer = (String) c.input().get("answer");
            saveObservation(user, CharacterFeedbackService.USER_EXPERT_KEY, c.asOf().minusDays(1), answer, 4,
                (String) dossier.getFirst().get("dimension"), new ObservationSignalsEnvelope.Signal(
                    CharacterFeedbackService.SIGNAL_KEY, answer, List.of(first.getId().toString())));
        }
        // the nightly council only meets after a successful observation run of the day before
        runLog.record(user, "NIGHTLY", c.asOf().minusDays(1), week.size(), week.size(), List.of(),
            week.stream().map(o -> (String) o.get("expert")).distinct().toList(), null);
    }

    private Object deliberate(EvalCase c, UUID user) {
        council.run(user, c.asOf());
        String status = councilProcessing.status(user, c.asOf()).getStatus().getValue();
        if ("FAILED".equals(status)) {
            throw new IllegalStateException("The council failed: the model's answer was not usable");
        }
        CharacterConferenceEntity meeting = conferences
            .findByCreatedByAndKindAndWeekStart(user, "DAILY", c.asOf()).orElse(null);
        Map<String, Object> check = new LinkedHashMap<>();
        check.put("council", status);
        if (meeting != null && meeting.getDeliberation() != null) {
            boolean complex = meeting.getDeliberation().threads().stream().flatMap(t -> t.items().stream())
                .anyMatch(i -> i.sensitive() || !"NEW".equals(i.kind()));
            check.put("routedAs", complex ? INTEGRATE_COMPLEX : INTEGRATE);
        }
        return new AreaCases.Result(meeting(meeting), check, null, null);
    }

    private static String meeting(CharacterConferenceEntity conference) {
        if (conference == null) {
            return null;
        }
        String text = conference.getTranscript().turns().stream()
            .map(t -> t.persona() + ": " + t.text()).collect(Collectors.joining("\n"));
        return text.isBlank() ? null : text;
    }

    // ---------------------------------------------------------------- Szakértők

    private void prepareSzakertok(EvalCase c, UUID user) {
        characterService.ensureCoreDimensions(user);
        for (Map<String, Object> input : list(c, "claims")) {
            saveClaim(user, input, dimensionOf(user, input));
        }
        LocalDate today = c.asOf();
        String mutation = mutation(c);
        if (mutation == null) {
            return;
        }
        switch (mutation) {
            case "noSleep" -> jdbc.update("update sleep_log set is_deleted = true where created_by = ?", user);
            case "noCheckins" -> jdbc.update("update check_in set is_deleted = true where created_by = ?", user);
            case "shortNights" -> moveSleep(user, today, new BigDecimal("-1.2"));
            case "longNights" -> moveSleep(user, today, new BigDecimal("1.2"));
            case "fewDays" -> {
                jdbc.update("update sleep_log set is_deleted = true where created_by = ? and date < ?",
                    user, today.minusDays(6));
                jdbc.update("update check_in set is_deleted = true where created_by = ? and date < ?",
                    user, today.minusDays(6));
            }
            default -> throw new IllegalStateException("Unknown mutation " + mutation + " in " + c.id());
        }
    }

    private void moveSleep(UUID user, LocalDate today, BigDecimal hours) {
        jdbc.update("update sleep_log set duration_h = duration_h + ? where created_by = ? and date >= ?",
            hours, user, today.minusDays(14));
    }

    private static Map<String, Object> fields(PredictionEntity p) {
        Map<String, Object> fields = new LinkedHashMap<>();
        fields.put("expertKey", p.getExpertKey());
        fields.put("sentence", p.getTitle());
        fields.put("metricKey", p.getMetricKey());
        fields.put("targetOp", p.getTargetOp());
        fields.put("targetValue", p.getTargetValue());
        fields.put("day", String.valueOf(p.getValidTo()));
        if (p.getConditionMetric() != null) {
            fields.put("condition", p.getConditionMetric() + " " + p.getConditionOp() + " " + p.getConditionValue());
        }
        return fields;
    }

    private static Map<String, Object> fields(ExperimentEntity e) {
        Map<String, Object> fields = new LinkedHashMap<>();
        fields.put("expertKey", e.getExpertKey());
        fields.put("title", e.getTitle());
        fields.put("hypothesis", e.getHypothesis());
        fields.put("askText", e.getAskText());
        fields.put("metricKey", e.getMetricKey());
        fields.put("expectedDirection", e.getExpectedDirection());
        return fields;
    }

    // ---------------------------------------------------------------- rows

    private CharacterDimensionEntity dimensionOf(UUID user, Map<String, Object> claim) {
        return dimensions.findByCreatedByAndKey(user, (String) claim.get("dimension")).orElseThrow();
    }

    private static String dimensionKeyOf(String expert) {
        return EXPERT_OF.entrySet().stream().filter(e -> e.getValue().equals(expert)).map(Map.Entry::getKey)
            .findFirst().orElseThrow(() -> new IllegalStateException("Unknown expert " + expert));
    }

    private CharacterClaimEntity saveClaim(UUID user, Map<String, Object> input, CharacterDimensionEntity dimension) {
        CharacterClaimEntity claim = new CharacterClaimEntity();
        claim.setCreatedBy(user);
        claim.setDimensionId(dimension.getId());
        claim.setText((String) input.get("text"));
        claim.setConfidence(new BigDecimal(String.valueOf(input.get("confidence"))));
        claim.setStatus(ACTIVE);
        claim.setProposedBy(EXPERT_OF.getOrDefault((String) input.get("dimension"), "drill"));
        claim.setSensitive((Boolean) input.get("sensitive"));
        claim.setEvidence(new ClaimEvidenceEnvelope(List.of()));
        claim.setUserFeedback(new ClaimFeedbackEnvelope(List.of()));
        claim.setConfidenceHistory(new ClaimConfidenceHistoryEnvelope(List.of()));
        return claims.saveAndFlush(claim);
    }

    /** {@code created_at} is not updatable through JPA, so both clocks of an old claim are set in SQL. */
    private void age(CharacterClaimEntity claim, int createdDaysAgo, int movedDaysAgo) {
        Instant now = Instant.now();
        jdbc.update("update character_claim set created_at = ?, updated_at = ? where id = ?",
            Timestamp.from(now.minus(Duration.ofDays(createdDaysAgo))),
            Timestamp.from(now.minus(Duration.ofDays(movedDaysAgo))), claim.getId());
    }

    private void saveObservation(UUID user, String expert, LocalDate day, String text, int salience,
                                 String dimensionKey, ObservationSignalsEnvelope.Signal signal) {
        CharacterObservationEntity observation = new CharacterObservationEntity();
        observation.setCreatedBy(user);
        observation.setExpertKey(expert);
        observation.setDay(day);
        observation.setText(text);
        observation.setSalience((short) salience);
        observation.setDimensionKeys(new ObservationDimensionKeysEnvelope(List.of(dimensionKey)));
        observation.setSignals(new ObservationSignalsEnvelope(List.of(signal)));
        observations.saveAndFlush(observation);
    }

    private static String mutation(EvalCase c) {
        return (String) c.input().get("mutation");
    }

    private static int number(Object value) {
        return ((Number) value).intValue();
    }

    /** A case without that list (an integrate case has no dossier) reads as empty. */
    @SuppressWarnings("unchecked")
    private static List<Map<String, Object>> list(EvalCase c, String name) {
        return (List<Map<String, Object>>) c.input().getOrDefault(name, List.of());
    }
}
