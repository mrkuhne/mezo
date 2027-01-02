package io.mrkuhne.mezo.feature.lifelog.service;

import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.lifelog.ai.FreshnessPolicy.Rewrite;
import io.mrkuhne.mezo.feature.lifelog.config.FreshnessProperties;
import io.mrkuhne.mezo.feature.lifelog.context.ContextProfile;
import io.mrkuhne.mezo.feature.lifelog.context.RenderedContext;
import io.mrkuhne.mezo.feature.lifelog.entity.AiOutputState;
import io.mrkuhne.mezo.feature.lifelog.port.FactChangeListener;
import io.mrkuhne.mezo.feature.lifelog.port.FactsChangedEvent;
import io.mrkuhne.mezo.feature.lifelog.port.LearningPausePort;
import io.mrkuhne.mezo.feature.lifelog.port.RewritableText;
import io.mrkuhne.mezo.feature.lifelog.port.RewritableText.StoredText;
import io.mrkuhne.mezo.feature.lifelog.repository.AiOutputStateRepository;
import io.mrkuhne.mezo.techcore.credit.AiCreditGate;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Keeps the stored texts true to what the owner logs later (mezo-r36n9.585, spec §5.5). A change marks the texts that
 * tell about its day. Once nothing changed for a while the facts of a marked text are signed again: the same
 * signature costs nothing, another one has the text written again. The old text stays until the new one is there, and
 * a text whose facts moved while the model was writing is thrown away.
 */
@Slf4j
@Service
public class FreshnessGate implements FactChangeListener {

    private static final int TRIES_A_DAY = 3;
    /** No period is longer; how far back a row may start and still end inside the days that are kept fresh. */
    private static final int LONGEST_PERIOD = 31;

    private final Map<AiFeature, RewritableText> texts;
    private final AiOutputStates signatures;
    private final AiOutputStateRepository states;
    private final LearningPausePort pauses;
    private final AiCreditGate credit;
    private final OwnerClock clock;
    private final FreshnessProperties properties;
    private final TransactionTemplate transaction;

    public FreshnessGate(List<RewritableText> texts, AiOutputStates signatures, AiOutputStateRepository states,
                         LearningPausePort pauses, AiCreditGate credit, OwnerClock clock, FreshnessProperties properties,
                         PlatformTransactionManager transactions) {
        this.texts = texts.stream().collect(Collectors.toMap(RewritableText::feature, Function.identity()));
        this.signatures = signatures;
        this.states = states;
        this.pauses = pauses;
        this.credit = credit;
        this.clock = clock;
        this.properties = properties;
        this.transaction = new TransactionTemplate(transactions);
    }

    /** A goal, a plan or another standing thing says nothing new about a day that is over. */
    @Override
    public void onFactsChanged(FactsChangedEvent event) {
        List<AiFeature> watching = texts.keySet().stream()
            .filter(feature -> event.types().stream().anyMatch(profile(feature)::watches)).toList();
        if (watching.isEmpty()) {
            return;
        }
        List<UUID> touched = states.ofOwner(event.userId(), watching, oldest()).stream()
            .filter(state -> touches(event, state)).map(AiOutputState::id).toList();
        if (!touched.isEmpty()) {
            states.markChanged(touched, now());
        }
    }

    /** One look at every text; the job calls it every minute. */
    public void rewriteDue() {
        texts.values().forEach(this::signWhatNobodyNoted);
        for (AiOutputState state : states.changedBefore(texts.keySet(), now().minus(properties.debounce()))) {
            try {
                look(state, texts.get(state.feature()));
            } catch (RuntimeException e) {
                log.error("{} of {} could not be looked at", state.feature(), state.periodStart(), e);
            }
        }
    }

    private void look(AiOutputState state, RewritableText text) {
        LocalDate today = clock.today();
        LocalDate lastDay = text.lastDay(state.periodStart());
        if (!lastDay.isBefore(today)) {
            return; // the page that shows it refreshes it, and the mark waits for the end of the period
        }
        if (lastDay.isBefore(today.minusDays(days(state.feature()))) || paused(state, lastDay)
            || !text.stored(state.periodStart()).contains(new StoredText(state.owner(), state.periodStart()))) {
            states.settle(state.id(), state.changedAt());
            return;
        }
        if (!mayTry(state, text, today)) {
            return; // not today: this look comes every minute, so the facts are not read for it
        }
        RenderedContext facts = text.context(state.owner(), state.periodStart());
        if (facts.fingerprint() == null) {
            return; // a source is down: half of the facts would make a worse text than the old one
        }
        if (facts.fingerprint().equals(state.fingerprint())) {
            states.settle(state.id(), state.changedAt());
            return;
        }
        rewrite(state, text, facts, today);
    }

    private boolean mayTry(AiOutputState state, RewritableText text, LocalDate today) {
        boolean givenUpToday = state.failures() >= TRIES_A_DAY && today.equals(state.triedOn());
        return !givenUpToday && states.triesOn(state.owner(), today) < properties.rewritesPerDay()
            && credit.allowsBackground(state.owner(), text.credit(state.owner(), state.periodStart()), today);
    }

    private void rewrite(AiOutputState state, RewritableText text, RenderedContext facts, LocalDate today) {
        states.countTry(state.id(), today);
        Optional<Runnable> save;
        try {
            save = text.write(state.owner(), state.periodStart(), facts);
        } catch (RuntimeException e) {
            log.warn("{} of {} could not be written again", state.feature(), state.periodStart(), e);
            save = Optional.empty();
        }
        if (save.isEmpty()) {
            states.countFailure(state.id(), now());
            return;
        }
        if (!Objects.equals(text.context(state.owner(), state.periodStart()).fingerprint(), facts.fingerprint())) {
            log.info("{} of {} changed while it was written; it is written again later", state.feature(), state.periodStart());
            return;
        }
        Runnable saving = save.get();
        boolean saved = Boolean.TRUE.equals(transaction.execute(status -> {
            if (!states.asItWas(state.id(), state.fingerprint(), state.writtenAt())) {
                return false; // he asked for a new one himself meanwhile: that one stays, and is looked at next time
            }
            saving.run();
            signatures.written(state.owner(), state.feature(), state.periodStart(), facts.fingerprint());
            states.settle(state.id(), state.changedAt());
            return true;
        }));
        log.info("{} of {} was {}", state.feature(), state.periodStart(), saved ? "written again" : "renewed by its owner");
    }

    /** The texts from before this table, and those signed in an older form: from now on they are followed too. */
    private void signWhatNobodyNoted(RewritableText text) {
        try {
            LocalDate oldest = clock.today().minusDays(days(text.feature()));
            Set<StoredText> signed = states.since(List.of(text.feature()), oldest()).stream()
                .filter(state -> state.changedAt() != null || state.form().equals(AiOutputStates.FORM))
                .map(state -> new StoredText(state.owner(), state.periodStart())).collect(Collectors.toSet());
            for (StoredText stored : text.stored(oldest())) {
                if (signed.contains(stored) || text.lastDay(stored.periodStart()).isBefore(oldest)) {
                    continue;
                }
                String fingerprint = text.context(stored.user(), stored.periodStart()).fingerprint();
                if (fingerprint != null) {
                    states.stock(stored.user(), text.feature().name(), stored.periodStart(), fingerprint, AiOutputStates.FORM);
                }
            }
        } catch (RuntimeException e) {
            log.error("The texts of {} could not be signed", text.feature(), e);
        }
    }

    private boolean touches(FactsChangedEvent event, AiOutputState state) {
        ContextProfile profile = profile(state.feature());
        if (event.undated()) {
            return true;
        }
        if (event.from() == null || profile.firstDay().isEmpty() || profile.lastDay().isEmpty()) {
            return false;
        }
        LocalDate anchor = texts.get(state.feature()).lastDay(state.periodStart());
        LocalDate from = firstDay(state, anchor);
        LocalDate to = anchor.plusDays(profile.lastDay().getAsInt());
        return !event.from().isAfter(to) && (event.to() == null || !event.to().isBefore(from));
    }

    /** The first day a text tells about; it need not be the start of its period. */
    private static LocalDate firstDay(AiOutputState state, LocalDate anchor) {
        return anchor.plusDays(profile(state.feature()).firstDay().orElse(0));
    }

    private static ContextProfile profile(AiFeature feature) {
        return feature.profile().orElseThrow();
    }

    /** Every day it tells about is one nothing may be learned from. */
    private boolean paused(AiOutputState state, LocalDate lastDay) {
        LocalDate first = firstDay(state, lastDay);
        return pauses.pausedDays(state.owner(), first, lastDay).size() > ChronoUnit.DAYS.between(first, lastDay);
    }

    private LocalDate oldest() {
        return clock.today().minusDays(AiFeature.REWRITE_DAYS + LONGEST_PERIOD);
    }

    private static int days(AiFeature feature) {
        return feature.policy() instanceof Rewrite rewrite ? rewrite.days() : 0;
    }

    /** As the database keeps it, so that a mark can be compared with itself. */
    private Instant now() {
        return clock.now().truncatedTo(ChronoUnit.MICROS);
    }
}
