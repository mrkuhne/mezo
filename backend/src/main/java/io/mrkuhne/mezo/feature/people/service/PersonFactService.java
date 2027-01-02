package io.mrkuhne.mezo.feature.people.service;

import io.mrkuhne.mezo.feature.people.config.PeopleProperties;
import io.mrkuhne.mezo.feature.people.entity.PersonEntity;
import io.mrkuhne.mezo.feature.people.entity.PersonFactEntity;
import io.mrkuhne.mezo.feature.people.repository.PersonFactRepository;
import io.mrkuhne.mezo.feature.people.repository.PersonRepository;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * S3 (mezo-d6ivw.3): a person_fact írókapu — a companion-oldali kinyerők KIZÁRÓLAG ezen a
 * people-tulajdonú szervizen át írnak (ArchUnit-irány: companion → people, sosem fordítva).
 *
 * <p>Szabályok (owner-döntések, 2026-09-26, spec S3 delta):
 * <ul>
 *   <li>Dedupe + tartós vétó: egy személy NEM törölt sorainak normalizált szövege ellen — egy
 *       visszavont (inaktív) tény szövege soha nem íródik újra.</li>
 *   <li>Supersede-not-append: a {@link PersonFactEntity#VOLATILE_KINDS} fajtáknál az új tény a
 *       régi aktív azonos-fajta sorokat deaktiválja.</li>
 *   <li>Érzékeny fajta ({@code sensitivity}): owner-döntés 2026-09-26 (spec §S5 delta) —
 *       FELÜLBÍRÁLVA: az S5 {@code ProactiveMemoryBlock} a kényes tényeket is fogyasztja
 *       proaktív üzenetben, kötelező tapintat-instrukcióval kísérve. A {@link
 *       #PROACTIVE_EXCLUDED_KINDS} konstans megmarad azoknak a fogyasztóknak, akik a
 *       konzervatív szűrést továbbra is szeretnék — de az S5 szándékosan NEM alkalmazza.</li>
 * </ul>
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.PEOPLE_SWITCH, havingValue = "true")
public class PersonFactService {

    /**
     * Owner-döntés 2026-09-26 (spec §S5 delta): eredetileg "kényes tény kéretlen (proaktív)
     * üzenetbe soha nem kerül". Az S5 ezt az álláspontot MEGFORDÍTOTTA — a kényes tények
     * kötelező tapintat-instrukcióval proaktívan is fogyaszthatók ({@code ProactiveMemoryBlock}
     * hívja {@code PersonFactService.promptFacts}-ot ezen kizárás NÉLKÜL). A konstans megmarad a
     * konzervatív szűrést kereső fogyasztóknak; az S5 tudatosan nem alkalmazza.
     */
    public static final Set<String> PROACTIVE_EXCLUDED_KINDS = Set.of(PersonFactEntity.KIND_SENSITIVITY);

    /** S8 (mezo-d6ivw.12): the nightly run is ONE source (nightly_day/date) — a per-source cap of 3
     *  kept 3 of 5 people's facts from a single sentence. Now 3 per person per source, 15 overall. */
    static final int MAX_FACTS_PER_PERSON_PER_SOURCE = 3;
    static final int MAX_FACTS_PER_SOURCE = 15;
    /** mezo-r36n9.485.29: how many facts one linked capture may retire by name. */
    static final int MAX_RETIRED_PER_SOURCE = 2;
    /** mezo-r36n9.485.52: how many let-go facts one person lists. */
    static final int MAX_LET_GO_PER_PERSON = 10;
    /** Of those, how many the nightly renewal may fill, so it never pushes out what a chat message let go. */
    static final int MAX_LET_GO_BY_NIGHT = 5;
    private static final Set<String> CONFIDENCES = Set.of("low", "medium", "high");
    private static final String CONFIDENCE_FALLBACK = "medium";
    private static final String STATUS_ACTIVE = "active";

    private final PersonFactRepository personFactRepository;
    private final PersonRepository personRepository;
    private final ApplicationEventPublisher eventPublisher;
    private final PeopleProperties properties;

    /** Egy kinyert tény-javaslat, ahogy a companion-oldali írók átadják. */
    public record PersonFactCapture(UUID personId, String kind, String text, String confidence,
                                    UUID replacesFactId, boolean remembered) {
        /** Not asked for by name: a fact he took back stays taken back. */
        public PersonFactCapture(UUID personId, String kind, String text, String confidence, UUID replacesFactId) {
            this(personId, kind, text, confidence, replacesFactId, false);
        }

        /** Every caller but the linked chat extractor: no named fact to retire. */
        public PersonFactCapture(UUID personId, String kind, String text, String confidence) {
            this(personId, kind, text, confidence, null);
        }
    }

    /** Aktív személy a kinyerők földeléséhez (név/alias szerinti feloldás az íróknál). */
    public record KnownPerson(UUID id, String name, List<String> aliases) {}

    /**
     * Javaslatok mentése egy forrásból. Kód dönt, az LLM sosem: fajta-whitelist, hossz-plafon,
     * normalizált dedupe + vétó, volatile-supersede, plafon személyenként és forrásonként
     * {@value #MAX_FACTS_PER_PERSON_PER_SOURCE}, forrásonként összesen {@value #MAX_FACTS_PER_SOURCE}.
     * A kihagyott javaslat néma — sosem hiba.
     */
    @Transactional
    public List<PersonFactEntity> capture(UUID userId, String sourceRefKind, String sourceRefId,
            List<PersonFactCapture> captures) {
        return capture(userId, sourceRefKind, sourceRefId, captures, false);
    }

    /**
     * {@link #capture(UUID, String, String, List)} for the linked chat extractor ({@code linked = true}): a capture
     * may name the ACTIVE fact it replaces ({@link PersonFactCapture#replacesFactId}); that fact is deactivated
     * (the row stays, so its text is never re-learned) even when the new text is a duplicate / vetoed or absent
     * (a pure retraction), and the VOLATILE-by-kind deactivation is NOT applied — only a named replacement retires.
     */
    @Transactional
    public List<PersonFactEntity> capture(UUID userId, String sourceRefKind, String sourceRefId,
            List<PersonFactCapture> captures, boolean linked) {
        Map<PersonFactCapture, PersonFactEntity> named = linked ? retireNamed(userId, sourceRefId, captures) : Map.of();
        List<PersonFactEntity> saved = new ArrayList<>();
        Map<UUID, Integer> perPerson = new java.util.HashMap<>();
        for (PersonFactCapture c : captures) {
            if (saved.size() >= MAX_FACTS_PER_SOURCE) {
                break;
            }
            if (c.personId() != null && perPerson.getOrDefault(c.personId(), 0) >= MAX_FACTS_PER_PERSON_PER_SOURCE) {
                continue;
            }
            if (c.personId() == null || c.text() == null || c.text().isBlank()
                    || c.text().trim().length() > PersonFactEntity.FACT_TEXT_MAX_CHARS
                    || !PersonFactEntity.KINDS.contains(c.kind())) {
                continue;
            }
            List<PersonFactEntity> existing = personFactRepository
                .findByCreatedByAndPersonIdAndDeletedFalseOrderByCreatedAtDesc(userId, c.personId());
            String normalized = normalize(c.text());
            List<PersonFactEntity> same = existing.stream()
                .filter(f -> normalize(f.getFactText()).equals(normalized)).toList();
            if (c.remembered() && !same.isEmpty() && same.stream().noneMatch(PersonFactEntity::isActive)) {
                // mezo-r36n9.485.24: „jegyezd meg” — a fact he once took back counts again, now from this message
                PersonFactEntity again = same.getFirst();
                again.reinstate();
                again.setSourceRefKind(sourceRefKind);
                again.setSourceRefId(sourceRefId);
                saved.add(personFactRepository.saveAndFlush(again));
                perPerson.merge(c.personId(), 1, Integer::sum);
                continue;
            }
            if (!same.isEmpty()) {
                if (named.containsKey(c)) {
                    // mezo-r36n9.485.52: what replaces it was known already
                    same.stream().filter(PersonFactEntity::isActive).findFirst()
                        .ifPresent(twin -> named.get(c).setReplacedById(twin.getId()));
                }
                continue; // aktív duplum VAGY visszavont vétó — egyik sem íródik újra
            }
            List<PersonFactEntity> replaced = new ArrayList<>();
            if (named.containsKey(c)) {
                replaced.add(named.get(c));
            }
            if (!linked && PersonFactEntity.VOLATILE_KINDS.contains(c.kind())) {
                existing.stream()
                    // mezo-r36n9.485.52: one he brought back himself is not renewed away by its kind alone
                    .filter(f -> f.isActive() && f.getKeptAt() == null && c.kind().equals(f.getKind()))
                    .forEach(f -> {
                        f.retire(PersonFactEntity.RETIRED_REPLACED, sourceRefId);
                        replaced.add(f);
                    });
            }
            PersonFactEntity fact = new PersonFactEntity();
            fact.setCreatedBy(userId);
            fact.setPersonId(c.personId());
            fact.setKind(c.kind());
            fact.setFactText(c.text().trim());
            fact.setConfidence(CONFIDENCES.contains(c.confidence()) ? c.confidence() : CONFIDENCE_FALLBACK);
            fact.setSourceRefKind(sourceRefKind);
            fact.setSourceRefId(sourceRefId);
            saved.add(personFactRepository.saveAndFlush(fact));
            replaced.forEach(f -> {
                f.setReplacedById(fact.getId());
                personFactRepository.save(f);
            });
            perPerson.merge(c.personId(), 1, Integer::sum);
        }
        named.values().stream()
            .filter(f -> f.getReplacedById() == null)
            .forEach(f -> {
                f.setRetiredHow(PersonFactEntity.RETIRED_RETRACTED); // nothing came in its place after all
                personFactRepository.save(f);
            });
        return saved;
    }

    /** The named replacements of a linked capture: an owned, live, ACTIVE fact of the capture's person; never the
     *  fact whose text the capture restates (a restated text is a duplicate and would leave nothing active). */
    private Map<PersonFactCapture, PersonFactEntity> retireNamed(UUID userId, String sourceRefId,
            List<PersonFactCapture> captures) {
        Map<PersonFactCapture, PersonFactEntity> byCapture = new java.util.HashMap<>();
        int retired = 0;
        for (PersonFactCapture c : captures) {
            if (c.replacesFactId() == null || c.personId() == null) {
                continue;
            }
            if (retired >= MAX_RETIRED_PER_SOURCE) {
                break; // one answer never empties a person's memory: a retired text is vetoed for good
            }
            PersonFactEntity named = personFactRepository
                .findByIdAndCreatedByAndPersonIdAndDeletedFalse(c.replacesFactId(), userId, c.personId())
                .filter(PersonFactEntity::isActive)
                .filter(f -> c.text() == null || !normalize(f.getFactText()).equals(normalize(c.text())))
                // a replacement retires only its own kind (a preference never retires a sensitivity); a pure
                // retraction (no text) names the fact itself
                .filter(f -> c.text() == null || f.getKind().equals(c.kind()))
                .orElse(null);
            if (named != null) {
                named.retire(c.text() == null ? PersonFactEntity.RETIRED_RETRACTED : PersonFactEntity.RETIRED_REPLACED,
                        sourceRefId);
                personFactRepository.save(named);
                byCapture.put(c, named);
                retired++;
                log.info("Person fact {} retired by a named {} from the chat", named.getId(),
                        c.text() == null ? "retraction" : "replacement");
            }
        }
        return byCapture;
    }

    // ---- mezo-r36n9.485.52: what Atlas let go can come back (switch mezo.people.way-back) ----

    /** What Atlas let go about one person, newest first; empty while the switch is off. */
    @Transactional(readOnly = true)
    public List<PersonFactEntity> letGoOf(UUID userId, UUID personId) {
        if (!properties.wayBack()) {
            return List.of();
        }
        List<PersonFactEntity> newestFirst = personFactRepository
            .findByCreatedByAndPersonIdAndDeletedFalseOrderByCreatedAtDesc(userId, personId).stream()
            .filter(PersonFactEntity::isLetGo)
            .sorted(java.util.Comparator.comparing(PersonFactEntity::getRetiredAt).reversed()).toList();
        List<PersonFactEntity> listed = new ArrayList<>();
        int nights = 0;
        for (PersonFactEntity f : newestFirst) {
            if (listed.size() < MAX_LET_GO_PER_PERSON && (!byNight(f) || nights++ < MAX_LET_GO_BY_NIGHT)) {
                listed.add(f);
            }
        }
        return listed;
    }

    /** Switched off by the nightly run: its reference is a day, a chat message's is its id. */
    private static boolean byNight(PersonFactEntity fact) {
        return fact.getRetiredByRef() != null && fact.getRetiredByRef().matches("\\d{4}-\\d{2}-\\d{2}");
    }

    /** What one chat message made Atlas let go; empty while the switch is off. Deliberately NOT {@code @Transactional},
     *  see {@link #bySourceRefs}. */
    public List<PersonFactEntity> letGoBy(UUID userId, String sourceRefId) {
        return !properties.wayBack() ? List.of()
            : personFactRepository.findByCreatedByAndRetiredByRefAndActiveFalseAndDeletedFalseOrderByRetiredAtAsc(
                userId, sourceRefId).stream().filter(PersonFactEntity::isLetGo).toList();
    }

    /** The sentence that stands in its place now, while it does. Not {@code @Transactional}, see {@link #bySourceRefs}. */
    public java.util.Optional<String> replacedByText(PersonFactEntity fact) {
        return fact.getReplacedById() == null ? java.util.Optional.empty()
            : personFactRepository.findByIdAndCreatedByAndDeletedFalse(fact.getReplacedById(), fact.getCreatedBy())
                .filter(PersonFactEntity::isActive).map(PersonFactEntity::getFactText);
    }

    /**
     * „Megint igaz”: a fact Atlas let go counts again; the newer one stays. An active fact is returned as it is (a second
     * tap). Refused when he took it back himself, when nobody recorded why it is off, or when an active fact of the
     * person already says the same.
     */
    @Transactional
    public PersonFactEntity restore(UUID userId, UUID personId, UUID factId) {
        if (!properties.wayBack()) {
            throw new SystemRuntimeErrorException(
                SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND);
        }
        // locked: a forget running at the same moment is either seen here or written after this
        PersonFactEntity fact = personFactRepository.lockOwned(factId, userId, personId)
            .orElseThrow(() -> new SystemRuntimeErrorException(
                SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
        if (fact.isActive()) {
            return fact;
        }
        boolean twin = byPerson(userId, personId).stream()
            .anyMatch(f -> normalize(f.getFactText()).equals(normalize(fact.getFactText())));
        if (twin || !fact.isLetGo()) {
            throw new SystemRuntimeErrorException(
                SystemMessage.error("PERSON_FACT_NOT_RESTORABLE").build(), HttpStatus.CONFLICT);
        }
        fact.reinstate();
        fact.setKeptAt(Instant.now());
        return personFactRepository.save(fact);
    }

    /** He forgot these messages: what Atlas had already let go from them cannot come back either. */
    @Transactional
    public void closeLetGoFrom(UUID userId, Collection<UUID> messageIds) {
        if (messageIds.isEmpty()) {
            return;
        }
        personFactRepository.findByCreatedByAndSourceRefKindAndSourceRefIdInAndActiveFalseAndDeletedFalse(userId,
                PersonFactEntity.SOURCE_CHAT_TURN, messageIds.stream().map(UUID::toString).toList())
            .forEach(f -> {
                f.retire(PersonFactEntity.RETIRED_UNDONE, null);
                personFactRepository.save(f);
            });
    }

    /** Visszavonás/nyugdíjazás: {@code active=false} — a sor megmarad vétónak. A
     *  {@link PersonFactUndoneEvent} viszi a kaszkádot (mezo-d6ivw.13: a „Rólam is" másolat is megy). */
    @Transactional
    public void undo(UUID userId, UUID personId, UUID factId) {
        PersonFactEntity fact = requireOwnedFact(userId, personId, factId);
        fact.retire(PersonFactEntity.RETIRED_UNDONE, null);
        personFactRepository.save(fact);
        eventPublisher.publishEvent(new PersonFactUndoneEvent(userId, personId, factId));
    }

    /** {@link #undo} from the person's page: also announces it in this transaction, so the companion can forget where the
     *  fact came from (mezo-r36n9.485.24). The companion's own forgets call {@link #undo} and do that themselves. */
    @Transactional
    public void undoByOwner(UUID userId, UUID personId, UUID factId) {
        // announced first: the companion takes its owner lock before this row is locked (its lock order)
        eventPublisher.publishEvent(new PersonFactUndoneByOwnerEvent(userId, factId));
        undo(userId, personId, factId);
    }

    /** mezo-d6ivw.13 („Rólam is"): the user's own ACTIVE person fact by id alone — foreign,
     *  deleted or undone ⇒ 404. The companion copies it into the user's knowledge facts. */
    @Transactional(readOnly = true)
    public PersonFactEntity ownedActiveFact(UUID userId, UUID factId) {
        return personFactRepository.findByIdAndCreatedByAndDeletedFalse(factId, userId)
            .filter(PersonFactEntity::isActive)
            .orElseThrow(() -> new SystemRuntimeErrorException(
                SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
    }

    /** The user's own person fact by id alone, active or already retired (review 2026-12-27, A1: forgetting a
     *  „Rólam is" copy finds its origin through this). Foreign or deleted: empty. */
    @Transactional(readOnly = true)
    public java.util.Optional<PersonFactEntity> ownedFact(UUID userId, UUID factId) {
        return personFactRepository.findByIdAndCreatedByAndDeletedFalse(factId, userId);
    }

    /** S6 (mezo-d6ivw.6): partial update — prompt toggle and/or the user's own text fix. */
    @Transactional
    public PersonFactEntity update(UUID userId, UUID personId, UUID factId, Boolean includeInPrompt, String factText) {
        PersonFactEntity fact = requireOwnedFact(userId, personId, factId);
        if (includeInPrompt != null) {
            fact.setIncludeInPrompt(includeInPrompt);
        }
        if (factText != null && !factText.isBlank()) {
            fact.setFactText(factText.trim());
        }
        return personFactRepository.save(fact);
    }

    /** A chip-fetch: egy forrás aktív tényei (üres, amíg a kinyerés fut — a FE ebből tud várni). */
    @Transactional(readOnly = true)
    public List<PersonFactEntity> bySourceRef(UUID userId, String sourceRefKind, String sourceRefId) {
        return personFactRepository
            .findByCreatedByAndSourceRefKindAndSourceRefIdAndActiveTrueAndDeletedFalseOrderByCreatedAtAsc(
                userId, sourceRefKind, sourceRefId);
    }

    /** Az „új" jelölések leszedése a személy oldalán: csak a még null seen_at sorokat bélyegzi. */
    @Transactional
    public void markSeen(UUID userId, UUID personId) {
        Instant now = Instant.now();
        personFactRepository.findByCreatedByAndPersonIdAndDeletedFalseOrderByCreatedAtDesc(userId, personId)
            .stream()
            .filter(f -> f.getSeenAt() == null)
            .forEach(f -> {
                f.setSeenAt(now);
                personFactRepository.save(f);
            });
    }

    /** A snapshot-blokk bemenete: aktív ÉS bekapcsolt tények az adott személyekhez. */
    @Transactional(readOnly = true)
    public List<PersonFactEntity> promptFacts(UUID userId, Collection<UUID> personIds) {
        if (personIds.isEmpty()) {
            return List.of();
        }
        return personFactRepository
            .findByCreatedByAndPersonIdInAndActiveTrueAndIncludeInPromptTrueAndDeletedFalseOrderByCreatedAtDesc(
                userId, personIds);
    }

    /** A kinyerők földelése: csak status=active személy — jelöltről/archívról nem jegyzünk tényt. */
    @Transactional(readOnly = true)
    public List<KnownPerson> knownPersons(UUID userId) {
        return personRepository.findAllByCreatedByAndDeletedFalseOrderByNameAsc(userId).stream()
            .filter(p -> STATUS_ACTIVE.equals(p.getStatus()))
            .map(p -> new KnownPerson(p.getId(), p.getName(), List.copyOf(p.getAliases())))
            .toList();
    }

    /** A személy oldala / bootstrap: az AKTÍV sorok, legfrissebb elöl. */
    @Transactional(readOnly = true)
    public List<PersonFactEntity> byPerson(UUID userId, UUID personId) {
        return personFactRepository
            .findByCreatedByAndPersonIdAndDeletedFalseOrderByCreatedAtDesc(userId, personId).stream()
            .filter(PersonFactEntity::isActive)
            .toList();
    }

    /** S8 (mezo-d6ivw.12): {@link #bySourceRef} for several sources at once — the turn-memory read.
     *  Deliberately NOT {@code @Transactional}, like {@link #personNames}: the chat turn's memory
     *  block calls it inside the turn's transaction and must stay fail-open — a throwing
     *  participating transactional method would mark the turn rollback-only past the caller's
     *  catch ({@code PeopleService#chatContextFor} lesson). Reads join the caller's transaction. */
    public List<PersonFactEntity> bySourceRefs(UUID userId, String sourceRefKind, Collection<String> sourceRefIds) {
        if (sourceRefIds.isEmpty()) {
            return List.of();
        }
        return personFactRepository
            .findByCreatedByAndSourceRefKindAndSourceRefIdInAndActiveTrueAndDeletedFalseOrderByCreatedAtAsc(
                userId, sourceRefKind, sourceRefIds);
    }

    /** S8: display names for fact chips — any non-deleted person, whatever its status. Not
     *  {@code @Transactional} — see {@link #bySourceRefs}. */
    public Map<UUID, String> personNames(UUID userId, Collection<UUID> personIds) {
        if (personIds.isEmpty()) {
            return Map.of();
        }
        Set<UUID> wanted = Set.copyOf(personIds);
        return personRepository.findAllByCreatedByAndDeletedFalseOrderByNameAsc(userId).stream()
            .filter(p -> wanted.contains(p.getId()))
            .collect(Collectors.toMap(PersonEntity::getId, PersonEntity::getName));
    }

    private PersonFactEntity requireOwnedFact(UUID userId, UUID personId, UUID factId) {
        return personFactRepository.findByIdAndCreatedByAndPersonIdAndDeletedFalse(factId, userId, personId)
            .orElseThrow(() -> new SystemRuntimeErrorException(
                SystemMessage.error("RESOURCE_NOT_FOUND").build(), HttpStatus.NOT_FOUND));
    }

    /** {@code texts} (normalized) without the ones that are a taken-back fact of someone else than {@code personId}:
     *  his „jegyezd meg” about one person says nothing about another (mezo-r36n9.485.24). */
    @Transactional(readOnly = true)
    public List<String> withoutTextsOfOthers(UUID userId, UUID personId, List<String> texts) {
        java.util.Set<String> ofOthers = personFactRepository.findByCreatedByAndDeletedFalse(userId).stream()
            .filter(f -> !f.isActive() && !f.getPersonId().equals(personId))
            .map(f -> normalize(f.getFactText())).collect(java.util.stream.Collectors.toSet());
        return texts.stream().filter(t -> !ofOthers.contains(t)).toList();
    }

    private static String normalize(String text) {
        return text.trim().toLowerCase().replaceAll("\\s+", " ");
    }

    /**
     * Atlas 2.3 follow-up (mezo-r36n9.485.29): whether any person fact — active or withdrawn — was kept from this
     * source (a chat turn's user message). Deliberately NOT {@code @Transactional}, like {@link #bySourceRefs}: the
     * chat turn's memory block calls it and must stay fail-open.
     */
    public boolean hasFactsFromSource(UUID userId, String sourceRefKind, String sourceRefId) {
        return personFactRepository.existsByCreatedByAndSourceRefKindAndSourceRefIdAndDeletedFalse(
            userId, sourceRefKind, sourceRefId);
    }
}
