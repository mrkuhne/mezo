package io.mrkuhne.mezo.feature.atlas.interaction.service;

import io.mrkuhne.mezo.api.dto.AtlasBlock;
import io.mrkuhne.mezo.api.dto.AtlasEvidenceRef;
import io.mrkuhne.mezo.api.dto.AtlasInsightPayload;
import io.mrkuhne.mezo.api.dto.AtlasInteraction;
import io.mrkuhne.mezo.api.dto.AtlasInteractionDestination;
import io.mrkuhne.mezo.api.dto.AtlasInteractionOpener;
import io.mrkuhne.mezo.api.dto.AtlasInteractionOrigin;
import io.mrkuhne.mezo.api.dto.AtlasInteractionRequest;
import io.mrkuhne.mezo.feature.atlas.core.block.AtlasBlocks;
import io.mrkuhne.mezo.feature.atlas.core.block.StandardBlockPayloads;
import io.mrkuhne.mezo.feature.atlas.core.evidence.EvidenceRefs;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasBlockComposer;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasDataUseService;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasEventService;
import io.mrkuhne.mezo.feature.atlas.core.service.AtlasLanguage;
import io.mrkuhne.mezo.feature.atlas.interaction.config.InteractionProperties;
import io.mrkuhne.mezo.feature.atlas.interaction.entity.InteractionEntity;
import io.mrkuhne.mezo.feature.atlas.interaction.repository.InteractionRepository;
import io.mrkuhne.mezo.feature.atlas.review.model.Fmt;
import io.mrkuhne.mezo.feature.atlas.review.model.ReviewMetric;
import io.mrkuhne.mezo.feature.chataction.repository.ChatActionRepository;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.PatternRepository;
import io.mrkuhne.mezo.feature.companion.service.MetricKey;
import io.mrkuhne.mezo.feature.companion.service.OwnerToday;
import io.mrkuhne.mezo.feature.habit.repository.HabitChainRepository;
import io.mrkuhne.mezo.feature.people.repository.PersonRepository;
import io.mrkuhne.mezo.feature.proactive.repository.ExperimentRepository;
import io.mrkuhne.mezo.feature.season.repository.SeasonExperimentRepository;
import io.mrkuhne.mezo.feature.train.repository.WorkoutSessionRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import io.mrkuhne.mezo.techcore.persistence.OwnedEntity;
import java.time.Instant;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;

/**
 * Interaction contexts: a tap on a chart, an insight, a workout or a review scene becomes a stored context (what was
 * tapped, the intent, where to go, a suggested first message, the evidence). The next chat turn can pick it up through
 * the marker. No model call; the object is looked up under the owner's id, so a foreign object is simply "not found".
 */
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_INTERACTION_SWITCH, havingValue = "true")
public class InteractionService {

    private static final TypeReference<Map<String, Object>> MAP = new TypeReference<>() { };
    private static final TypeReference<List<Map<String, Object>>> LIST = new TypeReference<>() { };

    private final InteractionRepository repository;
    private final InteractionProperties properties;
    private final OwnerToday ownerToday;
    private final AtlasLanguage language;
    private final ObjectMapper objectMapper;
    private final AtlasBlockComposer composer;
    private final AtlasEventService events;
    private final WorkoutSessionRepository workouts;
    private final HabitChainRepository habits;
    private final PatternRepository patterns;
    private final ExperimentRepository experiments;
    private final SeasonExperimentRepository seasonExperiments;
    private final KnowledgeFactRepository facts;
    private final PersonRepository people;
    private final ChatActionRepository chatActions;
    private final AtlasDataUseService dataUse;

    /** What the tapped object is: a label for the owner and the evidence that identifies it. */
    private record Subject(String label, AtlasEvidenceRef evidence, LocalDate from, LocalDate to) {
    }

    @Transactional
    public AtlasInteraction create(UUID owner, AtlasInteractionRequest request) {
        AtlasInteractionOrigin origin = request.getOrigin();
        String lang = language.of(owner);
        Fmt fmt = new Fmt(lang);
        Subject subject = subject(owner, origin, fmt);
        String intent = request.getIntent();

        AtlasInteractionDestination destination = destination(origin, intent);
        AtlasInteractionOpener opener = opener(origin, intent, subject, fmt);

        InteractionEntity row = new InteractionEntity();
        row.setCreatedBy(owner);
        row.setOrigin(objectMapper.convertValue(origin, MAP));
        row.setIntent(intent);
        row.setDestination(objectMapper.convertValue(destination, MAP));
        row.setOpener(objectMapper.convertValue(opener, MAP));
        row.setContextRefs(objectMapper.convertValue(List.of(subject.evidence()), LIST));
        row.setExpiresAt(ownerToday.now().plusSeconds(properties.ttlMinutes() * 60L));
        return toDto(repository.save(row));
    }

    @Transactional(readOnly = true)
    public AtlasInteraction get(UUID owner, UUID id) {
        return toDto(live(owner, id).orElseThrow(() -> new SystemRuntimeErrorException(
            SystemMessage.error("ATLAS_INTERACTION_NOT_FOUND").build(), HttpStatus.NOT_FOUND)));
    }

    /** The interaction when it exists for this owner and has not expired; otherwise empty. */
    @Transactional(readOnly = true)
    public Optional<InteractionEntity> live(UUID owner, UUID id) {
        return repository.findByIdAndCreatedByAndExpiresAtGreaterThanAndDeletedFalse(id, owner, ownerToday.now());
    }

    private AtlasInteraction toDto(InteractionEntity row) {
        return AtlasInteraction.builder().interactionId(row.getId())
            .origin(objectMapper.convertValue(row.getOrigin(), AtlasInteractionOrigin.class))
            .intent(row.getIntent())
            .destination(objectMapper.convertValue(row.getDestination(), AtlasInteractionDestination.class))
            .opener(objectMapper.convertValue(row.getOpener(), AtlasInteractionOpener.class))
            .contextRefs(row.getContextRefs().stream().map(m -> objectMapper.convertValue(m, AtlasEvidenceRef.class)).toList())
            .expiresAt(OffsetDateTime.ofInstant(row.getExpiresAt(), ZoneOffset.UTC)).build();
    }

    // ---- what was tapped -------------------------------------------------------------------------------------------------

    private Subject subject(UUID owner, AtlasInteractionOrigin o, Fmt fmt) {
        LocalDate today = ownerToday.today();
        UUID id = o.getObjectId();
        return switch (o.getObjectKind()) {
            case "metric" -> {
                MetricKey key = metricKey(o.getMetric());
                LocalDate to = o.getTo() != null ? o.getTo() : today;
                LocalDate from = o.getFrom() != null ? o.getFrom() : to.minusDays(properties.defaultDays() - 1L);
                orderCheck(from, to);
                String label = metricLabel(key, fmt);
                yield new Subject(label, EvidenceRefs.metric(key, from, to, label), from, to);
            }
            case "day" -> {
                LocalDate day = o.getFrom();
                if (day == null || day.isAfter(today)) {
                    throw invalid("from");
                }
                yield new Subject(fmt.day(day), EvidenceRefs.review("custom", day, day, fmt.day(day)), day, day);
            }
            case "review_scene" -> {
                if (o.getFrom() == null || o.getTo() == null || o.getSceneId() == null || o.getSceneId().isBlank()) {
                    throw invalid("from");
                }
                orderCheck(o.getFrom(), o.getTo());
                String kind = o.getReviewKind() == null ? "custom" : o.getReviewKind();
                String label = o.getSceneId().replace('_', ' ') + " (" + fmt.range(o.getFrom(), o.getTo(), today.getYear()) + ")";
                yield new Subject(label, EvidenceRefs.review(kind, o.getFrom(), o.getTo(), label), o.getFrom(), o.getTo());
            }
            case "workout" -> {
                requireDomain(owner, "training");
                var w = owned(owner, id, workouts::findById);
                String label = w.getDayLabel() == null || w.getDayLabel().isBlank() ? fmt.t("edzés", "workout") : w.getDayLabel();
                yield new Subject(label, EvidenceRefs.measurement("workout", id, label), w.getDate(), w.getDate());
            }
            case "habit" -> {
                requireDomain(owner, "habits");
                var h = owned(owner, id, habits::findById);
                yield new Subject(h.getTitle(), EvidenceRefs.measurement("habit", id, h.getTitle()), null, null);
            }
            case "discovery" -> {
                var p = owned(owner, id, patterns::findById);
                yield new Subject(p.getTitle(), EvidenceRefs.pattern(id, p.getTitle()), null, null);
            }
            case "experiment" -> {
                String title = experiments.findById(id == null ? new UUID(0, 0) : id).filter(e -> owner.equals(e.getCreatedBy()) && !e.isDeleted())
                    .map(e -> e.getTitle())
                    .or(() -> seasonExperiments.findById(id == null ? new UUID(0, 0) : id).filter(e -> owner.equals(e.getCreatedBy()) && !e.isDeleted())
                        .map(e -> e.getTitle()))
                    .orElseThrow(InteractionService::objectNotFound);
                yield new Subject(title, EvidenceRefs.experiment(id, title), null, null);
            }
            case "twin_node" -> twinNode(owner, id);
            case "import" -> {
                boolean known = id != null && events.recent(owner, Set.of(AtlasEventService.IMPORT_CONFIRMED), Instant.EPOCH, ownerToday.now().plusSeconds(86400))
                    .stream().anyMatch(e -> id.equals(e.getObjectId()));
                if (!known) {
                    throw objectNotFound();
                }
                String label = fmt.t("importált adat", "imported data");
                yield new Subject(label, EvidenceRefs.importRef(id, label), null, null);
            }
            case "action_plan" -> {
                owned(owner, id, chatActions::findById);
                String label = fmt.t("javasolt terv", "proposed plan");
                yield new Subject(label, EvidenceRefs.action(id, label), null, null);
            }
            default -> throw invalid("origin.objectKind");
        };
    }

    private Subject twinNode(UUID owner, UUID id) {
        if (id == null) {
            throw objectNotFound();
        }
        var fact = facts.findByIdAndCreatedByAndDeletedFalse(id, owner);
        if (fact.isPresent()) {
            requireDomain(owner, "memory");
            String label = trim(fact.get().getFactText());
            return new Subject(label, EvidenceRefs.fact(id, label), null, null);
        }
        var person = people.findByIdAndCreatedByAndDeletedFalse(id, owner);
        if (person.isPresent()) {
            requireDomain(owner, "people");
            return new Subject(person.get().getName(), EvidenceRefs.person(id, person.get().getName()), null, null);
        }
        var pattern = patterns.findByIdAndCreatedByAndDeletedFalse(id, owner);
        if (pattern.isPresent()) {
            return new Subject(pattern.get().getTitle(), EvidenceRefs.pattern(id, pattern.get().getTitle()), null, null);
        }
        throw objectNotFound();
    }

    /** An object of a data domain the owner switched off is treated exactly like a missing one. */
    private void requireDomain(UUID owner, String domain) {
        if (!dataUse.allowed(owner, domain)) {
            throw objectNotFound();
        }
    }

    private <T extends OwnedEntity> T owned(UUID owner, UUID id, Function<UUID, Optional<T>> finder) {
        if (id == null) {
            throw objectNotFound();
        }
        return finder.apply(id).filter(e -> e.getCreatedBy().equals(owner) && !e.isDeleted()).orElseThrow(InteractionService::objectNotFound);
    }

    // ---- destination and opener -------------------------------------------------------------------------------------------

    private AtlasInteractionDestination destination(AtlasInteractionOrigin o, String intent) {
        String kind = switch (o.getObjectKind()) {
            case "discovery" -> "discuss".equals(intent) || "explain_source".equals(intent) ? "discovery" : "chat";
            case "experiment" -> "explain_source".equals(intent) || "analyze".equals(intent) ? "experiment" : "chat";
            case "review_scene" -> "explain_source".equals(intent) ? "review" : "chat";
            case "twin_node" -> "explain_source".equals(intent) ? "twin_node" : "chat";
            case "metric", "day", "workout", "habit" -> "analyze".equals(intent) || "compare".equals(intent) ? "view" : "chat";
            default -> "chat";
        };
        boolean withId = Set.of("discovery", "experiment", "twin_node").contains(kind);
        return AtlasInteractionDestination.builder().kind(kind).objectId(withId ? o.getObjectId() : null).build();
    }

    private AtlasInteractionOpener opener(AtlasInteractionOrigin o, String intent, Subject s, Fmt fmt) {
        String period = s.from() == null ? "" : s.from().equals(s.to())
            ? fmt.day(s.from()) : fmt.range(s.from(), s.to(), ownerToday.today().getYear());
        String about = period.isEmpty() ? s.label() : s.label() + " (" + period + ")";
        String message = switch (intent) {
            case "analyze" -> fmt.t("Elemezd részletesen: " + about + ". Csak összefüggést mondj, okot ne.", "Analyse in detail: " + about + ". Name associations only, not causes.");
            case "compare" -> fmt.t("Hasonlítsd össze az előző hasonló időszakkal: " + about + ".", "Compare with the previous similar period: " + about + ".");
            case "explain_source" -> fmt.t("Mutasd meg, milyen adatokból jön ez: " + about + ".", "Show me which data this comes from: " + about + ".");
            case "celebrate" -> fmt.t("Örülj velem: " + about + ".", "Celebrate with me: " + about + ".");
            case "plan_next" -> fmt.t("Mi legyen a következő lépés ezután: " + about + "?", "What should come next after: " + about + "?");
            default -> fmt.t("Beszéljük meg: " + about + ".", "Let us talk about: " + about + ".");
        };
        String title = switch (intent) {
            case "analyze" -> fmt.t("Elemzés: ", "Analysis: ");
            case "compare" -> fmt.t("Összehasonlítás: ", "Comparison: ");
            case "explain_source" -> fmt.t("Honnan jön: ", "Where it comes from: ");
            case "celebrate" -> fmt.t("Ünnepeljük: ", "Celebrate: ");
            case "plan_next" -> fmt.t("Mi következik: ", "What is next: ");
            default -> fmt.t("Beszéljük meg: ", "Talk about: ");
        } + s.label();
        List<AtlasEvidenceRef> evidence = List.of(s.evidence());
        AtlasBlock block = AtlasBlocks.of(StandardBlockPayloads.INSIGHT, cut(title, 120), cut(message, 300),
            AtlasInsightPayload.builder().text(cut(message, 600)).basis("measured").build(), evidence, null);
        return AtlasInteractionOpener.builder().title(cut(title, 120)).suggestedMessage(cut(message, 400))
            .view(composer.wrap(List.of(block), evidence)).build();
    }

    // ---- helpers ---------------------------------------------------------------------------------------------------------------

    private static MetricKey metricKey(String raw) {
        try {
            return MetricKey.valueOf(raw == null ? "" : raw);
        } catch (IllegalArgumentException e) {
            throw objectNotFound();
        }
    }

    private static String metricLabel(MetricKey key, Fmt fmt) {
        for (ReviewMetric m : ReviewMetric.values()) {
            if (m.key() == key) {
                return m.label(fmt.language());
            }
        }
        return key.name().toLowerCase().replace('_', ' ');
    }

    private static void orderCheck(LocalDate from, LocalDate to) {
        if (to.isBefore(from)) {
            throw invalid("to");
        }
    }

    private static String trim(String text) {
        return cut(text == null ? "" : text, 80);
    }

    private static String cut(String text, int max) {
        return text.length() <= max ? text : text.substring(0, max - 1).strip() + "…";
    }

    static SystemRuntimeErrorException objectNotFound() {
        return new SystemRuntimeErrorException(SystemMessage.error("ATLAS_INTERACTION_OBJECT_NOT_FOUND").build(), HttpStatus.NOT_FOUND);
    }

    private static SystemRuntimeErrorException invalid(String field) {
        return new SystemRuntimeErrorException(SystemMessage.field("VALIDATION_INVALID_VALUE", field).build(), HttpStatus.BAD_REQUEST);
    }
}
