package io.mrkuhne.mezo.feature.lifelog.service;

import io.mrkuhne.mezo.feature.lifelog.context.ContextProfile;
import io.mrkuhne.mezo.feature.lifelog.context.RenderedContext;
import io.mrkuhne.mezo.feature.lifelog.fact.FactStatus;
import io.mrkuhne.mezo.feature.lifelog.fact.FactType;
import io.mrkuhne.mezo.feature.lifelog.fact.LifeFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingFact;
import io.mrkuhne.mezo.feature.lifelog.fact.StandingType;
import io.mrkuhne.mezo.feature.lifelog.port.FactReader;
import io.mrkuhne.mezo.feature.lifelog.port.LearningPausePort;
import io.mrkuhne.mezo.feature.lifelog.port.StandingReader;
import io.mrkuhne.mezo.techcore.exception.SystemMessage;
import io.mrkuhne.mezo.techcore.exception.SystemRuntimeErrorException;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.function.Predicate;
import java.util.function.UnaryOperator;
import java.util.stream.Collectors;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/**
 * The one place an AI feature gets the owner's life from (mezo-r36n9.585, spec §5.2). It asks every reader the
 * feature's profile does not leave out, so nobody has to remember a new kind of data; it hides what a learning pause
 * hides; and it signs the facts, which is how a written text learns that it went old.
 *
 * <p>One source that fails is said in the text and the rest is still read. Call it outside a transaction: a failed
 * query would undo the caller's own work too.
 */
@Slf4j
@Service
public class LifeContext {

    private static final Comparator<LifeFact> ORDER = Comparator.comparing(LifeFact::day)
        .thenComparing(LifeFact::at, Comparator.nullsLast(Comparator.naturalOrder()))
        .thenComparing(LifeFact::type).thenComparing(LifeFact::headline)
        .thenComparing(LifeFact::sourceId, Comparator.nullsLast(Comparator.naturalOrder()));

    private final Map<FactType, FactReader> factReaders;
    private final Map<StandingType, StandingReader> standingReaders;
    private final LearningPausePort learningPause;

    public LifeContext(List<FactReader> factReaders, List<StandingReader> standingReaders,
                       LearningPausePort learningPause) {
        this.factReaders = Readers.byType(factReaders, FactReader::type);
        this.standingReaders = Readers.byType(standingReaders, StandingReader::type);
        this.learningPause = learningPause;
    }

    /** Everything the feature reads about the owner, as of {@code anchorDay}. */
    public RenderedContext assemble(UUID user, ContextProfile profile, LocalDate anchorDay) {
        return assemble(user, profile, anchorDay, UnaryOperator.identity());
    }

    public RenderedContext assemble(UUID user, ContextProfile profile, LocalDate anchorDay,
                                    UnaryOperator<List<LifeFact>> told) {
        return assemble(user, profile, anchorDay, fact -> true, told);
    }

    /**
     * The same with the facts told as {@code told} says (a message may keep some of the owner's own words closed). The
     * fingerprint is of the facts as they are, whatever is closed.
     *
     * @param about what the text is about at all (the day up to an hour): the rest is neither told nor signed
     */
    public RenderedContext assemble(UUID user, ContextProfile profile, LocalDate anchorDay, Predicate<LifeFact> about,
                                    UnaryOperator<List<LifeFact>> told) {
        Facts read = readFacts(user, profile, anchorDay, profile::shows).only(about);
        List<String> unavailable = new ArrayList<>(read.unavailable());
        List<String> standing = readStanding(user, profile::shows, anchorDay, unavailable);
        ContextRenderer.Result result = new ContextRenderer(profile, anchorDay, standing,
            told.apply(read.shown()), unavailable,
            emptyDays(profile, anchorDay, read)).render();
        List<String> omitted = new ArrayList<>(result.omitted());
        unavailable.forEach(label -> omitted.add(label + ": nem elérhető"));
        if (!omitted.isEmpty()) {
            log.info("Context {} for {} left out {} item(s): {}", profile.name(), anchorDay, omitted.size(), omitted);
        }
        String fingerprint = unavailable.isEmpty()
            ? FactFingerprint.of(read.shown().stream().filter(f -> profile.watches(f.type())).toList()) : null;
        return new RenderedContext(result.text(), fingerprint, result.included(), List.copyOf(omitted));
    }

    /** What {@link #assemble} would sign, read cheaply: only the watched kinds. Null when one could not be read. */
    public String fingerprint(UUID user, ContextProfile profile, LocalDate anchorDay) {
        Facts read = readFacts(user, profile, anchorDay, profile::watches);
        return read.unavailable().isEmpty() ? FactFingerprint.of(read.shown()) : null;
    }

    /**
     * The facts themselves, for a number worked out from them; in the order they happened. A kind that cannot be read
     * fails the call: a number from half of the facts would be wrong without a word.
     */
    public List<LifeFact> facts(UUID user, Set<FactType> types, LocalDate from, LocalDate to) {
        return types.stream().map(factReaders::get).filter(Objects::nonNull)
            .flatMap(reader -> reader.read(user, from, to).stream()).sorted(ORDER).toList();
    }

    /**
     * The facts of a profile one by one, for a text that has to name each (evidence with an id): its windows, closed
     * words and learning pause hold here too. A kind that cannot be read is logged and left out.
     */
    public List<LifeFact> facts(UUID user, ContextProfile profile, LocalDate anchorDay) {
        return List.copyOf(readFacts(user, profile, anchorDay, profile::shows).shown());
    }

    /**
     * As {@link #facts(UUID, ContextProfile, LocalDate)}, for who reads a day only once: a kind that cannot be read
     * fails the call, because what it left out would be missing for good.
     */
    public List<LifeFact> everyFact(UUID user, ContextProfile profile, LocalDate anchorDay) {
        Facts facts = readFacts(user, profile, anchorDay, profile::shows);
        if (!facts.unavailable().isEmpty()) {
            throw new SystemRuntimeErrorException(SystemMessage.error("LIFELOG_FACTS_UNREADABLE")
                .params(List.of(String.join(", ", facts.unavailable()))).build(), HttpStatus.INTERNAL_SERVER_ERROR);
        }
        return List.copyOf(facts.shown());
    }

    /** Only what holds for longer than a day, one „- címke: …” line each; "" when nothing of these does. */
    public String standing(UUID user, Set<StandingType> types, LocalDate asOf) {
        List<String> unavailable = new ArrayList<>();
        List<String> lines = readStanding(user, types::contains, asOf, unavailable);
        if (!unavailable.isEmpty()) {
            lines.add("Nem elérhető most: " + String.join(", ", unavailable) + ".");
        }
        return String.join("\n", lines);
    }

    private Facts readFacts(UUID user, ContextProfile profile, LocalDate anchorDay, Predicate<FactType> wanted) {
        if (profile.firstDay().isEmpty()) {
            return new Facts(List.of(), Set.of(), List.of());
        }
        LocalDate from = anchorDay.plusDays(profile.firstDay().getAsInt());
        LocalDate to = anchorDay.plusDays(profile.lastDay().getAsInt());
        List<LifeFact> facts = new ArrayList<>();
        List<String> unavailable = new ArrayList<>();
        factReaders.forEach((type, reader) -> {
            if (!wanted.test(type)) {
                return;
            }
            try {
                reader.read(user, from, to).stream().filter(f -> covered(profile, anchorDay, f.day()))
                    .filter(f -> !f.day().isAfter(anchorDay) || intended(f))
                    .map(f -> profile.showsNoteOf(f.type()) ? f : f.withoutNote()).forEach(facts::add);
            } catch (RuntimeException e) {
                log.warn("Reading {} for context {} failed", type, profile.name(), e);
                unavailable.add(type.label());
            }
        });
        facts.sort(ORDER);
        return profile.learning() ? withoutPaused(user, facts, from, to, unavailable)
            : new Facts(facts, Set.of(), unavailable);
    }

    private Facts withoutPaused(UUID user, List<LifeFact> facts, LocalDate from, LocalDate to,
                                List<String> unavailable) {
        Set<LocalDate> days = learningPause.pausedDays(user, from, to);
        Set<UUID> rows = learningPause.pausedRows(user, facts);
        Map<Boolean, List<LifeFact>> byPause = facts.stream()
            .collect(Collectors.partitioningBy(f -> days.contains(f.day()) || rows.contains(f.sourceId())));
        Set<LocalDate> hidden = new HashSet<>(days);
        byPause.get(true).forEach(f -> hidden.add(f.day()));
        return new Facts(byPause.get(false), hidden, unavailable);
    }

    private List<String> readStanding(UUID user, Predicate<StandingType> wanted, LocalDate asOf,
                                      List<String> unavailable) {
        List<String> lines = new ArrayList<>();
        standingReaders.forEach((type, reader) -> {
            if (!wanted.test(type)) {
                return;
            }
            try {
                for (StandingFact fact : reader.read(user, asOf)) {
                    lines.add(ContextRenderer.line(type.label() + ": " + fact.headline(), fact.detail()));
                }
            } catch (RuntimeException e) {
                log.warn("Reading standing {} failed", type, e);
                unavailable.add(type.label());
            }
        });
        return lines;
    }

    /** The days up to the anchor nothing was logged on, newest first; unknown (so none) when a source is missing. */
    private List<LocalDate> emptyDays(ContextProfile profile, LocalDate anchorDay, Facts read) {
        if (profile.firstDay().isEmpty() || !read.unavailable().isEmpty()) {
            return List.of();
        }
        Set<LocalDate> logged = read.shown().stream().filter(f -> f.status() != FactStatus.PLANNED).map(LifeFact::day)
            .collect(Collectors.toSet());
        List<LocalDate> empty = new ArrayList<>();
        for (int offset = Math.min(0, profile.lastDay().getAsInt()); offset >= profile.firstDay().getAsInt(); offset--) {
            LocalDate day = anchorDay.plusDays(offset);
            if (profile.detailAt(offset).isPresent() && !logged.contains(day) && !read.hiddenDays().contains(day)) {
                empty.add(day);
            }
        }
        return empty;
    }

    private static boolean covered(ContextProfile profile, LocalDate anchorDay, LocalDate day) {
        return profile.detailAt((int) ChronoUnit.DAYS.between(anchorDay, day)).isPresent();
    }

    /** The days ahead are told as plans: for a text about a past day, what he did after it is not its future. */
    private static boolean intended(LifeFact fact) {
        return fact.status() == FactStatus.PLANNED || fact.type() == FactType.SKIP;
    }

    /** @param hiddenDays days with paused material: neither shown nor called empty */
    private record Facts(List<LifeFact> shown, Set<LocalDate> hiddenDays, List<String> unavailable) {

        private Facts only(Predicate<LifeFact> about) {
            return new Facts(shown.stream().filter(about).toList(), hiddenDays, unavailable);
        }
    }
}
