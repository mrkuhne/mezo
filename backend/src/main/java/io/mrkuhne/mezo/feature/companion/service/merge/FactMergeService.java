package io.mrkuhne.mezo.feature.companion.service.merge;

import io.mrkuhne.mezo.feature.appnotification.domain.AppNotificationKind;
import io.mrkuhne.mezo.feature.appnotification.service.AppNotificationEmitter;
import io.mrkuhne.mezo.feature.companion.entity.FactMergeLedgerEntity;
import io.mrkuhne.mezo.feature.companion.entity.FactOwner;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.LearnedFactEntity;
import io.mrkuhne.mezo.feature.companion.repository.FactMergeLedgerRepository;
import io.mrkuhne.mezo.feature.companion.repository.KnowledgeFactRepository;
import io.mrkuhne.mezo.feature.companion.repository.LearnedFactRepository;
import io.mrkuhne.mezo.feature.companion.service.KnowledgeFactChangedEvent;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.BooleanSupplier;
import java.util.stream.Collectors;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * S9 (mezo-d6ivw.10) Task 4: the weekly fact-merge sweep — turns {@link FactMergeJudge}'s
 * per-chunk verdicts and {@link FactMergePlanner}'s decisions into writes. {@code same} groups
 * are auto-merged without asking (a loser is muted and superseded, the survivor absorbs its
 * reinforcement); {@code combine} groups become a pending {@link LearnedFactEntity} proposal the
 * candidate inbox already knows how to show. Every decision is recorded once-ever in the
 * {@link FactMergeLedgerEntity} ledger so a run is naturally idempotent.
 *
 * <p><b>One transaction per PLAN, never one per run</b> — the {@code KnowledgeRecheckService}
 * idiom, copied exactly (see its class javadoc for the full rationale). One plan's DB failure
 * must never mark a shared {@code runFor} transaction rollback-only and so silently discard
 * every other plan's already-good work. The boundary is opened explicitly with a {@link
 * TransactionTemplate} at {@code REQUIRES_NEW} rather than with {@code @Transactional}, because
 * {@link #runFor} calls {@link #apply} on the SAME bean — Spring's proxy would never see the call
 * and the annotation would be decorative. This service is NOT class-level {@code @Transactional}.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class FactMergeService {

    /** Facts are judged in chunks of at most this many per category — keeps the judge's prompt
     *  bounded even for a user with a very large Tudástár. */
    private static final int CHUNK_SIZE = 120;

    public record Outcome(int merged, int proposed) {}

    private final FactMergeJudge judge;
    private final FactMergeLedgerRepository ledgerRepository;
    private final KnowledgeFactRepository knowledgeFactRepository;
    private final LearnedFactRepository learnedFactRepository;
    private final AppNotificationEmitter appNotificationEmitter;
    private final ApplicationEventPublisher eventPublisher;
    private final PlatformTransactionManager transactionManager;
    private final io.mrkuhne.mezo.feature.companion.memory.config.AtlasMemoryProperties atlas;
    private final io.mrkuhne.mezo.feature.companion.service.OwnerToday ownerToday;
    private final io.mrkuhne.mezo.feature.companion.repository.MemorySynthesisStateQuery synthesisState;
    private final io.mrkuhne.mezo.feature.companion.repository.FactStampQuery factStamps;
    private final io.mrkuhne.mezo.feature.companion.service.ForgetVetoVectors forgetVeto;
    private final io.mrkuhne.mezo.feature.companion.service.FactOwnerLock ownerLock;

    /**
     * One weekly pass over ONE user's approved, plan-less, still-prompt-eligible facts.
     * Deliberately NOT {@code @Transactional} — see the class javadoc: each plan opens its own
     * {@code REQUIRES_NEW} transaction in {@link #applyInOwnTx}, so one plan's failure can never
     * roll back another plan's already-committed write.
     */
    public Outcome runFor(UUID userId) {
        boolean synthesis = atlas.backgroundSynthesis();
        // Atlas 3.2 stale-input guard: the stamps are taken BEFORE the work list is read, once for the whole run. A
        // change the owner makes at any later moment (while this or an earlier group is being judged, or between
        // the two reads) leaves a stale stamp behind, and the plan that rests on the old text is refused.
        Map<UUID, String> stamps = synthesis ? factStamps.stampsOf(userId) : Map.of();
        List<KnowledgeFactEntity> live = mergeable(userId, synthesis);
        Set<String> blocked = ledgerRepository.findByCreatedByAndDeletedFalse(userId).stream()
                .map(FactMergeLedgerEntity::getMemberKey).collect(Collectors.toCollection(HashSet::new));
        int merged = 0;
        int proposed = 0;
        Map<String, List<KnowledgeFactEntity>> judged = new LinkedHashMap<>();
        Set<String> unsettled = new HashSet<>();
        for (Map.Entry<String, List<KnowledgeFactEntity>> scoped : chunksByCategory(live).entrySet()) {
            List<KnowledgeFactEntity> chunk = scoped.getValue();
            if (chunk.size() < 2) {
                continue;
            }
            List<FactMergeJudge.JudgedGroup> verdicts;
            if (synthesis) {
                // Atlas 3.2: the judge is asked only about a group that changed since it last answered for it
                String seen = synthesisState.lastSeen(userId,
                        io.mrkuhne.mezo.feature.companion.repository.MemorySynthesisStateQuery.STEP_MERGE,
                        scoped.getKey()).orElse(null);
                if (digestOf(chunk).equals(seen)) {
                    continue;
                }
                var answered = judge.judgeAnswered(userId, chunk);
                if (answered.isEmpty()) {
                    continue; // no answer: not recorded, asked again next week
                }
                verdicts = answered.get().groups();
                judged.put(scoped.getKey(), chunk);
                if (answered.get().wordingDropped()) {
                    unsettled.add(scoped.getKey());
                }
            } else {
                verdicts = judge.judge(userId, chunk);
            }
            for (FactMergePlanner.Plan plan : FactMergePlanner.plan(chunk, verdicts, blocked, atlas.decisionEngine())) {
                try {
                    if (applyInOwnTx(userId, plan, stamps)) {
                        if (plan instanceof FactMergePlanner.AutoMerge) {
                            merged++;
                        } else {
                            proposed++;
                        }
                    } else {
                        unsettled.add(scoped.getKey()); // refused or overtaken: the group is asked about again
                    }
                } catch (Exception e) {
                    unsettled.add(scoped.getKey());
                    log.warn("Fact merge plan failed for user {} — the sweep continues", userId, e);
                }
                blocked.add(keyOf(plan));
            }
        }
        if (!judged.isEmpty()) {
            recordJudged(userId, judged, unsettled);
        }
        notify(userId, merged, proposed);
        return new Outcome(merged, proposed);
    }

    /** The user's approved, still-prompt-eligible, not superseded facts that no undecided merge proposal claims. */
    private List<KnowledgeFactEntity> mergeable(UUID userId, boolean synthesis) {
        Set<UUID> pendingProposalMembers = pendingProposalMembers(userId);
        LocalDate today = ownerToday.today();
        return knowledgeFactRepository
                .findByCreatedByAndDeletedFalseOrderByReinforcementCountDescCreatedAtDesc(userId).stream()
                .filter(f -> f.isIncludeInPrompt() && f.getSupersededBy() == null)
                // Atlas 3.2: an ended (or not yet valid) fact is history — never merged into a current one
                .filter(f -> !synthesis || io.mrkuhne.mezo.feature.companion.service.CurrentFactRule.isCurrent(f, today))
                .filter(f -> !pendingProposalMembers.contains(f.getId()))
                .toList();
    }

    /** What the judge reads of a group, digested: which facts, in which wording. */
    private static String digestOf(List<KnowledgeFactEntity> chunk) {
        return io.mrkuhne.mezo.feature.companion.service.synthesis.SynthesisDigest.of(chunk.stream()
                .sorted(java.util.Comparator.comparing(KnowledgeFactEntity::getId))
                .map(f -> f.getId() + ":" + f.getFactText()).toArray(String[]::new));
    }

    /**
     * Atlas 3.2: a judged group is recorded as WHAT THE JUDGE READ, minus the members its plans took out (merge losers,
     * proposal members), so an unchanged next week asks the model nothing. Recorded with the judged wording, not the
     * wording after the run: a fact the owner edited, added or moved meanwhile makes next week's digest differ, and the
     * group is judged again. A group with a refused or failed plan is not recorded at all (asked again next week), and
     * one that is down to a single fact has nothing to remember.
     */
    private void recordJudged(UUID userId, Map<String, List<KnowledgeFactEntity>> judged, Set<String> unsettled) {
        Set<UUID> still = mergeable(userId, true).stream().map(KnowledgeFactEntity::getId).collect(Collectors.toSet());
        String step = io.mrkuhne.mezo.feature.companion.repository.MemorySynthesisStateQuery.STEP_MERGE;
        for (Map.Entry<String, List<KnowledgeFactEntity>> group : judged.entrySet()) {
            List<KnowledgeFactEntity> left = group.getValue().stream().filter(f -> still.contains(f.getId())).toList();
            if (unsettled.contains(group.getKey()) || left.size() < 2) {
                synthesisState.forget(userId, step, group.getKey());
            } else {
                synthesisState.record(userId, step, group.getKey(), digestOf(left));
            }
        }
    }

    /** Final-review I2a: every member of the user's UNDECIDED merge proposals (snoozed ones
     *  included) — such a fact is already spoken for; merging it elsewhere now would make a later
     *  „Összevonom” fold in a stale member. */
    private Set<UUID> pendingProposalMembers(UUID userId) {
        return learnedFactRepository
                .findByCreatedByAndUserDecisionIsNullAndDeletedFalseOrderByCreatedAtDesc(userId).stream()
                .filter(c -> LearnedFactEntity.SOURCE_MERGE.equals(c.getSource()) && c.getMergeMemberIds() != null)
                .flatMap(c -> c.getMergeMemberIds().stream())
                .collect(Collectors.toSet());
    }

    /** Facts grouped by category (a merge never crosses categories — {@code FactMergePlanner}'s
     *  own rule), each group further sliced to at most {@link #CHUNK_SIZE} facts per judge call. Keyed by the
     *  group's ledger scope ({@code category#index}), in encounter order. */
    private Map<String, List<KnowledgeFactEntity>> chunksByCategory(List<KnowledgeFactEntity> facts) {
        Map<String, List<KnowledgeFactEntity>> byCategory = facts.stream()
                .collect(Collectors.groupingBy(KnowledgeFactEntity::getCategory,
                        LinkedHashMap::new, Collectors.toList()));
        Map<String, List<KnowledgeFactEntity>> chunks = new LinkedHashMap<>();
        for (Map.Entry<String, List<KnowledgeFactEntity>> group : byCategory.entrySet()) {
            for (int from = 0; from < group.getValue().size(); from += CHUNK_SIZE) {
                chunks.put(group.getKey() + "#" + from / CHUNK_SIZE,
                        group.getValue().subList(from, Math.min(from + CHUNK_SIZE, group.getValue().size())));
            }
        }
        return chunks;
    }

    /** Opens this plan's own {@code REQUIRES_NEW} transaction — see the class javadoc. */
    private boolean applyInOwnTx(UUID userId, FactMergePlanner.Plan plan, Map<UUID, String> stamps) {
        TransactionTemplate own = new TransactionTemplate(transactionManager);
        own.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
        BooleanSupplier body = () -> apply(userId, plan, stamps);
        return Boolean.TRUE.equals(own.execute(status -> body.getAsBoolean()));
    }

    private boolean apply(UUID userId, FactMergePlanner.Plan plan, Map<UUID, String> stamps) {
        if (!stamps.isEmpty() && plan instanceof FactMergePlanner.Proposal proposed && restatesForgotten(userId, proposed.sentence())) {
            // Atlas 3.2: a background write that creates text is checked against the forget tombstones first, before
            // any row lock (the check may call the embedding service)
            log.info("Fact merge proposal refused for user {} — its sentence may restate a forgotten fact", userId);
            return false;
        }
        ownerLock.lock(userId); // after the embedding call above, before any row lock (see FactOwnerLock)
        if (!stamps.isEmpty() && !membersUnchanged(userId, plan, stamps)) {
            // Atlas 3.2 stale-input guard: the owner edited, muted, closed or forgot a member after the judge read
            // it — the verdict is about a text that no longer stands; nothing is written (and nothing is blocked:
            // the changed group is judged again next week)
            log.info("Fact merge plan refused for user {} — a member changed while it was being judged", userId);
            return false;
        }
        if (plan instanceof FactMergePlanner.AutoMerge auto) {
            return applyAutoMerge(userId, auto);
        }
        return applyProposal(userId, (FactMergePlanner.Proposal) plan);
    }

    /** Closed on doubt: a sentence that restates a forgotten fact, or that cannot be checked right now, is not written. */
    private boolean restatesForgotten(UUID userId, String sentence) {
        var check = forgetVeto.check(userId, sentence);
        return check == io.mrkuhne.mezo.feature.companion.service.ForgetVetoVectors.Check.RESTATES
                || check == io.mrkuhne.mezo.feature.companion.service.ForgetVetoVectors.Check.UNKNOWN;
    }

    /** The plan's members still carry the stamps taken before the judge call; locks them for this transaction. */
    private boolean membersUnchanged(UUID userId, FactMergePlanner.Plan plan, Map<UUID, String> stamps) {
        List<KnowledgeFactEntity> members = new ArrayList<>();
        if (plan instanceof FactMergePlanner.AutoMerge auto) {
            members.add(auto.survivor());
            members.addAll(auto.losers());
        } else {
            members.addAll(((FactMergePlanner.Proposal) plan).members());
        }
        Map<UUID, String> expected = new java.util.HashMap<>();
        for (KnowledgeFactEntity member : members) {
            String stamp = stamps.get(member.getId());
            if (stamp == null) {
                return false;
            }
            expected.put(member.getId(), stamp);
        }
        return factStamps.unchanged(userId, expected);
    }

    /** Re-reads survivor + losers by id+owner inside THIS transaction — a stale copy from the
     *  work-list read (taken before the judge call, possibly long before this plan's own turn in
     *  the loop) must never be written back. Bails (false, no write at all) if any member is gone,
     *  muted or superseded since the read — another plan in the same run, or a concurrent user
     *  action, may have already touched it. */
    private boolean applyAutoMerge(UUID userId, FactMergePlanner.AutoMerge plan) {
        KnowledgeFactEntity survivor = reread(userId, plan.survivor().getId());
        if (survivor == null) {
            return false;
        }
        List<KnowledgeFactEntity> losers = new ArrayList<>();
        for (KnowledgeFactEntity loserRef : plan.losers()) {
            KnowledgeFactEntity loser = reread(userId, loserRef.getId());
            if (loser == null) {
                return false;
            }
            losers.add(loser);
        }

        Instant now = Instant.now();
        Instant maxReinforcedAt = survivor.getLastReinforcedAt();
        int absorbedReinforcement = 0;
        for (KnowledgeFactEntity loser : losers) {
            absorbedReinforcement += loser.getReinforcementCount();
            if (loser.getLastReinforcedAt() != null
                    && (maxReinforcedAt == null || loser.getLastReinforcedAt().isAfter(maxReinforcedAt))) {
                maxReinforcedAt = loser.getLastReinforcedAt();
            }
            loser.mute(KnowledgeFactEntity.MUTED_MERGED, now);
            loser.replaceBy(survivor.getId());
        }
        survivor.setReinforcementCount(survivor.getReinforcementCount() + absorbedReinforcement);
        survivor.setLastReinforcedAt(maxReinforcedAt);

        List<UUID> loserIds = losers.stream().map(KnowledgeFactEntity::getId).toList();
        List<LearnedFactEntity> repointed = learnedFactRepository
                .findByCreatedByAndPromotedFactIdInAndDeletedFalse(userId, loserIds);
        repointed.forEach(candidate -> candidate.setPromotedFactId(survivor.getId()));

        knowledgeFactRepository.save(survivor);
        knowledgeFactRepository.saveAll(losers);
        learnedFactRepository.saveAll(repointed);

        FactMergeLedgerEntity ledger = new FactMergeLedgerEntity();
        ledger.setCreatedBy(userId);
        ledger.setMemberKey(plan.memberKey());
        ledger.setKind(FactMergeLedgerEntity.KIND_AUTO);
        ledgerRepository.save(ledger);

        eventPublisher.publishEvent(new KnowledgeFactChangedEvent(userId, survivor.getId()));
        losers.forEach(loser -> eventPublisher.publishEvent(new KnowledgeFactChangedEvent(userId, loser.getId())));
        return true;
    }

    /** Re-reads every member inside THIS transaction (see {@link #applyAutoMerge}'s javadoc);
     *  bails if any is gone, muted or superseded. The source facts themselves are NEVER touched —
     *  a proposal only mints a pending candidate for the user to judge. */
    private boolean applyProposal(UUID userId, FactMergePlanner.Proposal plan) {
        for (KnowledgeFactEntity memberRef : plan.members()) {
            if (reread(userId, memberRef.getId()) == null) {
                return false;
            }
        }

        LearnedFactEntity candidate = new LearnedFactEntity();
        candidate.setCreatedBy(userId);
        candidate.setSource(LearnedFactEntity.SOURCE_MERGE);
        candidate.setCandidateText(plan.sentence());
        candidate.setCategory(plan.category());
        candidate.setOwner(FactOwner.forCategory(plan.category()));
        candidate.setMergeMemberIds(plan.members().stream().map(KnowledgeFactEntity::getId).toList());
        candidate = learnedFactRepository.saveAndFlush(candidate);

        FactMergeLedgerEntity ledger = new FactMergeLedgerEntity();
        ledger.setCreatedBy(userId);
        ledger.setMemberKey(plan.memberKey());
        ledger.setKind(FactMergeLedgerEntity.KIND_PROPOSAL);
        ledger.setLearnedFactId(candidate.getId());
        ledgerRepository.save(ledger);
        return true;
    }

    /** {@code null} unless the fact is still live, still in the prompt, and not superseded. */
    private KnowledgeFactEntity reread(UUID userId, UUID factId) {
        KnowledgeFactEntity fact = knowledgeFactRepository
                .findByIdAndCreatedByAndDeletedFalse(factId, userId).orElse(null);
        if (fact == null || !fact.isIncludeInPrompt() || fact.getSupersededBy() != null) {
            return null;
        }
        return fact;
    }

    private static String keyOf(FactMergePlanner.Plan plan) {
        if (plan instanceof FactMergePlanner.AutoMerge auto) {
            return auto.memberKey();
        }
        return ((FactMergePlanner.Proposal) plan).memberKey();
    }

    /** Nothing when the run did nothing at all — a silent sweep is not news. Otherwise one line
     *  built from whichever half is non-zero, joined with ", " (the {@code KnowledgeRecheckService}
     *  "code decides, the model phrases" posture needs no model here — the copy is fixed). */
    private void notify(UUID userId, int merged, int proposed) {
        if (merged == 0 && proposed == 0) {
            return;
        }
        List<String> parts = new ArrayList<>();
        if (merged > 0) {
            parts.add("%d ismétlést összevontam".formatted(merged));
        }
        if (proposed > 0) {
            parts.add("%d javaslat vár rád".formatted(proposed));
        }
        String body = String.join(", ", parts);
        AppNotificationKind kind = proposed > 0
                ? AppNotificationKind.FACT_CANDIDATE : AppNotificationKind.FACT_REINFORCED;
        appNotificationEmitter.emit(userId, kind, "Rendet raktam", body, kind.deeplink(), null,
                "fact_merge:" + userId + ":" + LocalDate.now());
    }
}
