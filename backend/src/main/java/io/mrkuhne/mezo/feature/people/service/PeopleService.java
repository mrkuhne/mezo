package io.mrkuhne.mezo.feature.people.service;

import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import io.mrkuhne.mezo.api.dto.PersonFactResponse;
import io.mrkuhne.mezo.api.dto.CreatePersonRequest;
import io.mrkuhne.mezo.api.dto.LogMentionRequest;
import io.mrkuhne.mezo.api.dto.MentionResponse;
import io.mrkuhne.mezo.api.dto.PeopleResponse;
import io.mrkuhne.mezo.api.dto.PersonDecisionRequest;
import io.mrkuhne.mezo.api.dto.PersonGraphEdge;
import io.mrkuhne.mezo.api.dto.PersonResponse;
import io.mrkuhne.mezo.api.dto.UpdatePersonRequest;
import io.mrkuhne.mezo.feature.people.PeopleMezoNoteSource;
import io.mrkuhne.mezo.feature.people.PersonGraphEdgeSource;
import io.mrkuhne.mezo.feature.people.entity.MentionEntity;
import io.mrkuhne.mezo.feature.people.entity.PersonEntity;
import io.mrkuhne.mezo.feature.people.mapper.PeopleMapper;
import io.mrkuhne.mezo.feature.people.repository.MentionRepository;
import io.mrkuhne.mezo.feature.people.repository.MentionSignal;
import io.mrkuhne.mezo.feature.people.repository.PersonRepository;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.function.Predicate;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class PeopleService {

    /** Bootstrap feed cap — the view renders at most 8 rows; 50 leaves filter headroom. */
    private static final int MENTION_FEED_LIMIT = 50;
    private static final Duration WEEK = Duration.ofDays(7);
    private static final String STATUS_ACTIVE = "active";

    private final PersonRepository personRepository;
    private final MentionRepository mentionRepository;
    private final PeopleMapper mapper;
    private final ApplicationEventPublisher eventPublisher;
    // ObjectProvider: kikapcsolt gráfnál nincs implementáció, és a személy-lista attól még teljes.
    private final ObjectProvider<PersonGraphEdgeSource> graphEdgeSource;
    private final PersonAffectTrendCalculator affectTrendCalculator;
    // ObjectProvider: kikapcsolt companion/proaktív mellett nincs implementáció — a determinisztikus
    // tartalék akkor is igaz mondatot mutat.
    private final ObjectProvider<PeopleMezoNoteSource> mezoNoteSource;
    // ObjectProvider: a PersonFactService a PEOPLE_SWITCH-en ül; kikapcsolva a bootstrap üres
    // facts-listákkal megy tovább (S3).
    private final ObjectProvider<PersonFactService> personFactService;

    /**
     * One-call bootstrap (the knowledge pattern): persons with mention-derived stats computed
     * from live rows (count / rolling-7d / last ts), ordered mention-count desc then name asc
     * (the mock's "active circle" ordering); plus the recent-mention feed (ts desc, capped).
     * Single-user data volumes — in-memory aggregation over one owned scan is fine.
     */
    public PeopleResponse getBootstrap(UUID userId) {
        List<PersonEntity> persons = personRepository.findAllByCreatedByAndDeletedFalseOrderByNameAsc(userId);
        List<MentionEntity> mentions = mentionRepository.findAllByCreatedByAndDeletedFalseOrderByTsDesc(userId);

        Map<UUID, String> nameById = persons.stream()
            .collect(Collectors.toMap(PersonEntity::getId, PersonEntity::getName));
        Map<UUID, List<MentionEntity>> byPerson = mentions.stream()
            .collect(Collectors.groupingBy(MentionEntity::getPersonId));
        // A weekStats/affect-ív bemenete csak a négy jel-mező — a már betöltött entitásokat
        // képezzük le egyszer, NE fusson hozzá új lekérdezés (mezo-cc6x).
        Map<UUID, List<MentionSignal>> signalsByPerson = mentions.stream()
            .collect(Collectors.groupingBy(MentionEntity::getPersonId,
                Collectors.mapping(PeopleService::toSignal, Collectors.toList())));
        Instant weekAgo = Instant.now().minus(WEEK);
        Map<UUID, List<PersonGraphEdgeSource.Edge>> edgesByPerson = graphEdgeSource
            .getIfAvailable(() -> u -> Map.of())
            .edgesByPerson(userId);
        PersonFactService factService = personFactService.getIfAvailable();

        List<PersonResponse> personResponses = persons.stream()
            .map(p -> {
                List<MentionEntity> own = byPerson.getOrDefault(p.getId(), List.of());
                List<MentionSignal> ownSignals = signalsByPerson.getOrDefault(p.getId(), List.of());
                WeekStats stats = weekStats(ownSignals, weekAgo, LocalDate.now());
                PersonResponse response = mapper.toPersonResponse(p, own.size(), stats.mentionsThisWeek(),
                    stats.lastMentionAt());
                response.setGraphEdges(edgesByPerson.getOrDefault(p.getId(), List.of()).stream()
                    .map(e -> new PersonGraphEdge(e.nodeKind(), e.title(), e.relationHu(), e.strength()))
                    .toList());
                response.setFacts(factService == null ? List.of()
                    : factService.byPerson(userId, p.getId()).stream().map(mapper::toFactResponse).toList());
                response.setLetGoFacts(letGo(factService, userId, p.getId()));
                response.setAffectTrend(stats.trend().readings());
                response.setAffectTrendStart(stats.trend().startWeek());
                response.setDirection(PersonResponse.DirectionEnum.fromValue(stats.trend().direction()));
                response.setDirectionReason(stats.trend().reason());
                return response;
            })
            .sorted(Comparator.comparingInt(PersonResponse::getMentionCount).reversed()
                .thenComparing(PersonResponse::getName))
            .toList();

        List<MentionResponse> mentionResponses = mentions.stream()
            .filter(m -> nameById.containsKey(m.getPersonId())) // törölt személy sora nem szivárog
            .limit(MENTION_FEED_LIMIT)
            .map(m -> mapper.toMentionResponse(m, nameById.get(m.getPersonId())))
            .toList();

        String mezoNote = mezoNoteSource
            .getIfAvailable(() -> (u, d) -> Optional.empty())
            .todaysNote(userId, LocalDate.now())
            .orElseGet(() -> derivedMezoNote(personResponses));
        return new PeopleResponse(personResponses, mentionResponses, mezoNote);
    }

    /** A bootstrap és a chat-kontextus KÖZÖS heti számítása — a két hely sosem térhet el. */
    private record WeekStats(int mentionsThisWeek, Instant lastMentionAt, PersonAffectTrend trend) {}

    private WeekStats weekStats(List<MentionSignal> ownTsDesc, Instant weekAgo, LocalDate today) {
        int thisWeek = (int) ownTsDesc.stream().filter(m -> !m.ts().isBefore(weekAgo)).count();
        Instant lastAt = ownTsDesc.isEmpty() ? null : ownTsDesc.getFirst().ts(); // list is ts-desc
        return new WeekStats(thisWeek, lastAt, affectTrendCalculator.calculate(ownTsDesc, today));
    }

    private static MentionSignal toSignal(MentionEntity m) {
        return new MentionSignal(m.getPersonId(), m.getTs(), m.getTone(), m.getIntensity());
    }

    /**
     * A companion chat kontextus-pillanatképének people-oldali olvasója (mezo-x6oa): CSAK aktív
     * személyek (jelölt és archivált soha — a proaktív felületek ugyanígy), utolsó említés szerint
     * csökkenő, a sosem említettek a végén név szerint. Nincs limit — a cap a fogyasztó
     * (companion, {@code snapshot.people-max-persons}) döntése. A heti szám és az irány a
     * {@link #getBootstrap} képlete ({@link #weekStats}), tehát a chat és az Emberek hub sosem
     * mond mást ugyanarról a személyről. Csak olvas.
     */
    /** S3: a chat-kontextusba kerülő tények fajta-címkéi és a személyenkénti sapka. */
    private static final Map<String, String> FACT_KIND_LABELS_HU = Map.of(
        "preference", "kedveli/nem szereti",
        "relationship_state", "kapcsolat most",
        "shared_activity", "közös",
        "important_date", "fontos dátum",
        "sensitivity", "érzékeny");
    private static final int FACTS_PER_PERSON_CAP = 3;

    @Transactional(readOnly = true)
    public List<PersonChatContext> chatContext(UUID userId, LocalDate today) {
        return chatContext(userId, today, p -> true);
    }

    /**
     * S8 (mezo-d6ivw.12): the same rows for the persons a message names. Deliberately NOT
     * {@code @Transactional} (fix round 1): the chat turn's people recall calls it inside the
     * turn's transaction and must stay fail-open — a throwing participating transactional method
     * would mark the turn rollback-only past the caller's catch. Reads join the caller's transaction.
     */
    public List<PersonChatContext> chatContextFor(UUID userId, LocalDate today, Collection<UUID> personIds) {
        if (personIds.isEmpty()) {
            return List.of();
        }
        Set<UUID> wanted = Set.copyOf(personIds);
        return chatContext(userId, today, p -> wanted.contains(p.getId()));
    }

    private List<PersonChatContext> chatContext(UUID userId, LocalDate today, Predicate<PersonEntity> include) {
        List<PersonEntity> persons = personRepository.findAllByCreatedByAndDeletedFalseOrderByNameAsc(userId)
            .stream().filter(include).toList();
        if (persons.isEmpty()) {
            return List.of();
        }
        Map<UUID, List<MentionSignal>> byPerson = mentionRepository.findSignals(userId).stream()
            .collect(Collectors.groupingBy(MentionSignal::personId));
        List<UUID> activeIds = persons.stream()
            .filter(p -> STATUS_ACTIVE.equals(p.getStatus()))
            .map(PersonEntity::getId)
            .toList();
        // S3: aktív + bekapcsolt tények egy körben, személyre csoportosítva (fajta-címkével,
        // sapkázva) — kikapcsolt PEOPLE_SWITCH mellett a bean hiányzik, a lista üres marad.
        PersonFactService factService = personFactService.getIfAvailable();
        Map<UUID, List<String>> factsByPerson = factService == null ? Map.of()
            : factService.promptFacts(userId, activeIds).stream()
                .collect(Collectors.groupingBy(
                    f -> f.getPersonId(),
                    Collectors.mapping(
                        f -> FACT_KIND_LABELS_HU.getOrDefault(f.getKind(), f.getKind())
                            + ": " + f.getFactText(),
                        Collectors.toList())));
        Instant weekAgo = Instant.now().minus(WEEK);
        return persons.stream()
            .filter(p -> STATUS_ACTIVE.equals(p.getStatus()))
            .map(p -> {
                WeekStats stats = weekStats(byPerson.getOrDefault(p.getId(), List.of()), weekAgo, today);
                List<String> facts = factsByPerson.getOrDefault(p.getId(), List.of());
                return new PersonChatContext(p.getName(), p.getRelationshipHu(), stats.mentionsThisWeek(),
                    stats.lastMentionAt(), stats.trend().direction(), stats.trend().reason(),
                    facts.size() > FACTS_PER_PERSON_CAP ? facts.subList(0, FACTS_PER_PERSON_CAP) : facts);
            })
            .sorted(Comparator.comparing(PersonChatContext::lastMentionAt,
                    Comparator.nullsLast(Comparator.reverseOrder()))
                .thenComparing(PersonChatContext::name))
            .toList();
    }

    /**
     * Determinisztikus tartalék a Mezo-sávhoz, amikor ma nincs generált {@code people}
     * companion-üzenet: nincs új lekérdezés, minden szükséges adat (név, heti említésszám,
     * irány, indoklás) már a {@code personResponses}-en van (Task 1). Prioritási sorrend, az
     * első találat nyer; holtversenynél név szerinti ábécé dönt, hogy a mondat két betöltés
     * között ne ugráljon.
     */
    private String derivedMezoNote(List<PersonResponse> personResponses) {
        Optional<PersonResponse> turnedDown = personResponses.stream()
            .filter(p -> p.getStatus() == PersonResponse.StatusEnum.ACTIVE)
            .filter(p -> p.getDirection() == PersonResponse.DirectionEnum.DOWN)
            .min(Comparator.comparing(PersonResponse::getName));
        if (turnedDown.isPresent()) {
            PersonResponse p = turnedDown.get();
            return p.getName() + " hangulata lefelé fordult — " + p.getDirectionReason() + ".";
        }

        Optional<PersonResponse> unmentioned = personResponses.stream()
            .filter(p -> p.getStatus() == PersonResponse.StatusEnum.ACTIVE)
            .filter(p -> p.getMentionsThisWeek() == null || p.getMentionsThisWeek() == 0)
            .min(Comparator.comparing(PersonResponse::getName));
        if (unmentioned.isPresent()) {
            return unmentioned.get().getName() + " nem került szóba ezen a héten.";
        }

        Optional<PersonResponse> mostMentioned = personResponses.stream()
            .filter(p -> p.getStatus() == PersonResponse.StatusEnum.ACTIVE)
            .filter(p -> p.getMentionsThisWeek() != null && p.getMentionsThisWeek() > 0)
            .max(Comparator.comparingInt(PersonResponse::getMentionsThisWeek)
                .thenComparing(Comparator.comparing(PersonResponse::getName).reversed()));
        if (mostMentioned.isPresent()) {
            return mostMentioned.get().getName() + " volt a leggyakoribb neved ezen a héten.";
        }

        return "Még nincs elég említés a heti képhez.";
    }

    /** v1 chip write path: server stamps ts=now, source=chip, flagged=false (see MentionEntity). */
    @Transactional
    public MentionResponse logMention(UUID userId, UUID personId, LogMentionRequest req) {
        PersonEntity person = requireOwnedPerson(userId, personId);
        MentionEntity m = new MentionEntity();
        m.setCreatedBy(userId); // server-side from principal, never from client
        m.setPersonId(person.getId());
        m.setTs(Instant.now());
        m.setSource("chip");
        m.setExcerpt(req.getText() == null ? "" : req.getText());
        m.setTone(req.getTone());
        m.setContextLabel(req.getContextLabel() == null ? null : req.getContextLabel().getValue());
        m.setFlagged(false);
        return mapper.toMentionResponse(mentionRepository.save(m), person.getName());
    }

    /** Ownership gate: missing and foreign rows are indistinguishable (404). */
    private PersonEntity requireOwnedPerson(UUID userId, UUID personId) {
        return personRepository.findByIdAndCreatedByAndDeletedFalse(personId, userId)
            .orElseThrow(() -> new SystemRuntimeErrorException(
                SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
    }

    @Transactional
    public PersonResponse createPerson(UUID userId, CreatePersonRequest req) {
        PersonEntity p = new PersonEntity();
        p.setCreatedBy(userId);
        applyEditableFields(p, req.getName(), req.getAliases(), req.getRelationship().getValue(),
            req.getRelationshipHu(),
            req.getAffectBaseline() == null ? "neutral" : req.getAffectBaseline().getValue(),
            req.getContactCadenceLabel(), req.getNotes());
        PersonEntity saved = personRepository.save(p);
        eventPublisher.publishEvent(new PersonSavedEvent(userId, saved.getId()));
        PersonResponse response = mapper.toPersonResponse(saved, 0, 0, null);
        response.setGraphEdges(List.of());
        response.setFacts(List.of());
        response.setAffectTrend(List.of());
        response.setDirection(PersonResponse.DirectionEnum.FLAT);
        return response;
    }

    @Transactional
    public PersonResponse updatePerson(UUID userId, UUID personId, UpdatePersonRequest req) {
        PersonEntity p = requireOwnedPerson(userId, personId);
        applyEditableFields(p, req.getName(), req.getAliases(), req.getRelationship().getValue(),
            req.getRelationshipHu(),
            req.getAffectBaseline() == null ? p.getAffectBaseline() : req.getAffectBaseline().getValue(),
            req.getContactCadenceLabel(), req.getNotes());
        PersonEntity saved = personRepository.save(p);
        eventPublisher.publishEvent(new PersonSavedEvent(userId, personId));
        // Személyre szűkített PROJEKCIÓ (mezo-9x3g): a DB szűr, és csak a négy jel-mező jön át —
        // a korábbi „teljes történet entitásként, aztán memóriában szűrünk" alak egy READ-WRITE
        // tranzakcióban minden behúzott sort dirty-checkelt volna a flush-nál.
        List<MentionSignal> own = mentionRepository.findSignalsByPerson(userId, personId);
        Instant weekAgo = Instant.now().minus(WEEK);
        int thisWeek = (int) own.stream().filter(m -> !m.ts().isBefore(weekAgo)).count();
        PersonResponse response = mapper.toPersonResponse(saved, own.size(), thisWeek,
            own.isEmpty() ? null : own.getFirst().ts());
        response.setGraphEdges(List.of());
        response.setFacts(List.of());
        response.setAffectTrend(List.of());
        response.setDirection(PersonResponse.DirectionEnum.FLAT);
        return response;
    }

    @Transactional
    public void deletePerson(UUID userId, UUID personId) {
        personRepository.delete(requireOwnedPerson(userId, personId)); // @SQLDelete → soft
        eventPublisher.publishEvent(new PersonDeletedEvent(userId, personId));
    }

    /** ✕ visszavonás: bármely saját mention soft-deletálható; a személy-scope a 404-hez kell. */
    @Transactional
    public void deleteMention(UUID userId, UUID personId, UUID mentionId) {
        MentionEntity m = mentionRepository.findByIdAndCreatedByAndDeletedFalse(mentionId, userId)
            .filter(x -> x.getPersonId().equals(personId))
            .orElseThrow(() -> new SystemRuntimeErrorException(
                SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
        mentionRepository.delete(m); // @SQLDelete → soft
    }

    /** S4 jelölt-döntés: accept aktivál, reject soft-delete-tel elvet — a soft-deleted candidate
     *  sor az extraktor reject-listája (a nevet nem javasolja újra). Egy döntés per jelölt. */
    @Transactional
    public PersonResponse decidePerson(UUID userId, UUID personId, PersonDecisionRequest req) {
        PersonEntity p = requireOwnedPerson(userId, personId);
        if (!"candidate".equals(p.getStatus())) {
            throw new SystemRuntimeErrorException(
                SystemMessage.error("PEOPLE_CANDIDATE_ALREADY_DECIDED").build());
        }
        if ("reject".equals(req.getDecision())) {
            PersonResponse snapshot = mapper.toPersonResponse(p, 0, 0, null);
            snapshot.setGraphEdges(List.of());
            snapshot.setFacts(List.of());
            snapshot.setAffectTrend(List.of());
            snapshot.setDirection(PersonResponse.DirectionEnum.FLAT);
            personRepository.delete(p);   // @SQLDelete → soft; a sor marad reject-listának
            eventPublisher.publishEvent(new PersonDeletedEvent(userId, personId));
            return snapshot;
        }
        p.setStatus(STATUS_ACTIVE);
        PersonResponse response = mapper.toPersonResponse(personRepository.save(p), 0, 0, null);
        response.setGraphEdges(List.of());
        response.setFacts(List.of());
        response.setAffectTrend(List.of());
        response.setDirection(PersonResponse.DirectionEnum.FLAT);
        eventPublisher.publishEvent(new PersonSavedEvent(userId, personId));
        return response;
    }

    /** A legacy/seed narratív mezők (knownFacts/ties/affectTrend) read-only-k — nincs írójuk,
     *  szándékosan érintetlenek; az élő tények az S3-as person_fact táblában élnek. */
    private void applyEditableFields(PersonEntity p, String name, List<String> aliases,
        String relationship, String relationshipHu, String affectBaseline,
        String contactCadenceLabel, String notes) {
        String strippedName = name.strip();
        if (strippedName.isEmpty()) {
            throw new SystemRuntimeErrorException(
                SystemMessage.field("VALIDATION_INVALID_VALUE", "name").build(), HttpStatus.BAD_REQUEST);
        }
        p.setName(strippedName);
        p.setInitial(p.getName().substring(0, 1).toUpperCase());
        p.setAliases(aliases == null ? new ArrayList<>() : new ArrayList<>(aliases));
        p.setRelationship(relationship);
        p.setRelationshipHu(relationshipHu);
        p.setAffectBaseline(affectBaseline);
        p.setContactCadenceLabel(contactCadenceLabel);
        p.setNotes(notes);
    }

    /** mezo-r36n9.485.52: what Atlas let go about the person; null (absent on the wire) when there is none. */
    private List<PersonFactResponse> letGo(PersonFactService facts, UUID userId, UUID personId) {
        List<PersonFactEntity> rows = facts == null ? List.of() : facts.letGoOf(userId, personId);
        return rows.isEmpty() ? null : rows.stream().map(f -> {
            PersonFactResponse r = mapper.toFactResponse(f);
            r.setReplacedByText(facts.replacedByText(f).orElse(null));
            return r;
        }).toList();
    }
}
