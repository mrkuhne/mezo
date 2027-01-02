package io.mrkuhne.mezo.feature.companion.service;

import io.mrkuhne.mezo.feature.companion.CompanionLlm;
import io.mrkuhne.mezo.feature.companion.entity.AiMessageEntity;
import io.mrkuhne.mezo.feature.companion.entity.KnowledgeFactEntity;
import io.mrkuhne.mezo.feature.companion.entity.RecalledMemoriesEnvelope;
import io.mrkuhne.mezo.feature.companion.llm.AnswerMode;
import io.mrkuhne.mezo.feature.companion.repository.AiMessageRepository;
import io.mrkuhne.mezo.feature.lifelog.ai.AiFeature;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContext;
import io.mrkuhne.mezo.feature.llmlog.context.LlmCallContextHolder;
import io.mrkuhne.mezo.techcore.configuration.FeaturesConfiguration;
import io.mrkuhne.mezo.techcore.security.LlmActorContext;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/**
 * mezo-r36n9.371 („Erre építettem”): after the answer commits, a cheap model compares the answer with everything Boop
 * was given — the recalled memories stored on the answer row (including any a mid-turn tool recall merged in) and the
 * facts-always list — and returns the ones the answer actually builds on. The answer row then carries a {@code used}
 * flag on every offered memory, the used facts as {@code knowledge_fact} items, and the status {@code done}; any
 * failure or the time box leaves {@code failed} (only what was offered is known). A sibling of
 * {@link CouncilAttribution}: same after-commit start, own pool, watchdog, per-user cost context.
 */
@Slf4j
@Service
@RequiredArgsConstructor
@ConditionalOnProperty(name = FeaturesConfiguration.COMPANION_SWITCH, havingValue = "true")
public class AnswerAttribution {

    public static final String MARKER = "BOOP_ANSWER_ATTRIBUTION_V2";
    static final int MAX_MEMORIES = 20;
    static final int MAX_FACTS = 12;
    static final int MAX_OFFERED_FACTS = 200;
    static final long TIME_BOX_MS = 15_000;

    private static final Pattern HANDLE = Pattern.compile("\\b([et])(\\d{1,4})\\b");
    private static final Set<String> NOT_MEMORIES = Set.of(
            RecalledMemoriesEnvelope.KIND_PERSON, RecalledMemoriesEnvelope.KIND_KNOWLEDGE_FACT, CouncilAttribution.KIND);

    private static final String PROMPT = MARKER + """

            Egy egészség- és életmód-coach (Boop) épp válaszolt a felhasználónak. Válasz előtt megkapta az alábbi
            számozott emlékeket (e…) és tényeket (t…). Menj végig a válasz MINDEN állításán, példáján, részletén és
            tanácsán, és jelöld meg az összes emléket és tényt, amelyből bármelyik származik — akkor is, ha a válasz
            csak egy mondatban, átfogalmazva vagy összefoglalva használja, és akkor is, ha több emlék ugyanazt
            támasztja alá. Ami csak hasonló témáról szól, de a válaszban semmi nem jön belőle, az nem számít. Csak a
            jelöléseket add vissza vesszővel elválasztva (például: e3, e7, t12), a legfontosabbal kezdve, semmi mást.
            Ha egyikre sem épít, írd azt: nincs.
            """;

    private static final ExecutorService POOL = Executors.newFixedThreadPool(2, r -> {
        Thread t = new Thread(r, "answer-attribution");
        t.setDaemon(true);
        return t;
    });
    private static final ScheduledExecutorService WATCHDOG = Executors.newSingleThreadScheduledExecutor(r -> {
        Thread t = new Thread(r, "answer-attribution-watchdog");
        t.setDaemon(true);
        return t;
    });

    private final CompanionLlm companionLlm;
    private final LlmCallContextHolder callContext;
    private final KnowledgeFactService knowledgeFactService;
    private final SensitivityGate gate;
    private final AiMessageRepository messageRepository;
    private final FollowUpStore store;

    /** The 1-based memory and fact handles of one reply, in reply order. */
    record Handles(List<Integer> memories, List<Integer> facts) {}

    /** A check runs for every answer except fast mode and a blank one. */
    public static boolean applies(AnswerMode mode, String answer) {
        return mode != AnswerMode.FAST && answer != null && !answer.isBlank();
    }

    /** After the current transaction commits (at once outside one), in the background. */
    public void attributeLater(UUID userId, UUID conversationId, UUID messageId, AnswerMode mode, String question,
            String answer) {
        if (!applies(mode, answer)) {
            return;
        }
        UUID actor = LlmActorContext.capture();
        Runnable start = () -> {
            AtomicBoolean settled = new AtomicBoolean(false);
            Future<?> call = POOL.submit(() -> {
                try {
                    LlmActorContext.runAsCaptured(actor, () -> {
                        attributeAndStore(userId, conversationId, messageId, question, answer, settled);
                        return null;
                    });
                } catch (RuntimeException e) {
                    log.info("Answer attribution failed for message {}: {}", messageId, e.toString());
                    settle(settled, messageId, RecalledMemoriesEnvelope.ATTRIBUTION_FAILED, Set.of(), List.of());
                }
            });
            WATCHDOG.schedule(() -> {
                // only a check that has not settled is stopped — never interrupt a result that is being written
                if (settled.compareAndSet(false, true)) {
                    call.cancel(true);
                    POOL.submit(() -> storeQuietly(messageId, RecalledMemoriesEnvelope.ATTRIBUTION_FAILED, Set.of(),
                            List.of()));
                }
            }, TIME_BOX_MS, TimeUnit.MILLISECONDS);
        };
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    start.run();
                }
            });
        } else {
            start.run();
        }
    }

    private void attributeAndStore(UUID userId, UUID conversationId, UUID messageId, String question, String answer,
            AtomicBoolean settled) {
        AiMessageEntity row = messageRepository.findById(messageId).orElse(null);
        if (row == null) {
            return;
        }
        List<RecalledMemoriesEnvelope.Item> memories = offeredMemories(row.getRecalledMemories());
        List<KnowledgeFactEntity> facts = offeredFacts(given(row, knowledgeFactService.promptFacts(userId, question,
                recalledFacts(row.getRecalledMemories()), gate.forQuestion(userId, conversationId, question))));
        if (memories.isEmpty() && facts.isEmpty()) {
            settle(settled, messageId, RecalledMemoriesEnvelope.ATTRIBUTION_DONE, Set.of(), List.of());
            return;
        }
        String raw = callContext.runWith(LlmCallContext.of(AiFeature.CHAT_ATTRIBUTION, "answer_attribution", "conversation",
                conversationId), () -> companionLlm.complete(PROMPT, message(memories, facts, question, answer)));
        Handles handles = parse(raw, memories.size(), facts.size());
        Set<String> usedKeys = new LinkedHashSet<>();
        handles.memories().forEach(i -> usedKeys.add(memories.get(i - 1).usageKey()));
        List<RecalledMemoriesEnvelope.Item> usedFacts = new ArrayList<>();
        for (int i : handles.facts()) {
            KnowledgeFactEntity fact = facts.get(i - 1);
            usedFacts.add(new RecalledMemoriesEnvelope.Item(RecalledMemoriesEnvelope.KIND_KNOWLEDGE_FACT, fact.getId(),
                    null, fact.getCategory(), fact.getFactText(), 1.0));
        }
        if (!Thread.currentThread().isInterrupted()) {
            settle(settled, messageId, RecalledMemoriesEnvelope.ATTRIBUTION_DONE, usedKeys, usedFacts);
        }
    }

    /** Exactly one write per answer: the first of the result, a failure or the watchdog wins. */
    private void settle(AtomicBoolean settled, UUID messageId, String status, Set<String> usedKeys,
            List<RecalledMemoriesEnvelope.Item> usedFacts) {
        if (settled.compareAndSet(false, true)) {
            storeQuietly(messageId, status, usedKeys, usedFacts);
        }
    }

    private void storeQuietly(UUID messageId, String status, Set<String> usedKeys,
            List<RecalledMemoriesEnvelope.Item> usedFacts) {
        try {
            store.storeAttribution(messageId, status, usedKeys, usedFacts);
        } catch (RuntimeException e) {
            log.warn("Answer attribution could not be stored for message {}", messageId, e);
        }
    }

    /** The memories Boop was given: every recalled item except people, facts and the experts' views. */
    static List<RecalledMemoriesEnvelope.Item> offeredMemories(RecalledMemoriesEnvelope envelope) {
        if (envelope == null || envelope.items() == null) {
            return List.of();
        }
        return envelope.items().stream().filter(item -> !NOT_MEMORIES.contains(item.kind())).toList();
    }

    /** Atlas 3.1: the facts the recall brought back for this answer (with user-model on, not every fact is in the prompt). */
    static Set<UUID> recalledFacts(RecalledMemoriesEnvelope envelope) {
        if (envelope == null || envelope.items() == null) {
            return Set.of();
        }
        return envelope.items().stream()
                .filter(item -> RecalledMemoriesEnvelope.KIND_KNOWLEDGE_FACT.equals(item.kind()) && item.refId() != null)
                .map(RecalledMemoriesEnvelope.Item::refId).collect(java.util.stream.Collectors.toSet());
    }

    /** Atlas 4.1: the manifest of a turn with the picture knows which facts the prompt carried; the budget may have
     *  cut some. */
    private static List<KnowledgeFactEntity> given(AiMessageEntity row, List<KnowledgeFactEntity> facts) {
        var manifest = row.getContextManifest();
        if (manifest == null || manifest.blocks().stream()
                .noneMatch(block -> block.name().equals("picture") && block.chars() > 0)) {
            return facts;
        }
        Set<UUID> ids = manifest.items().stream().map(item -> item.id()).collect(java.util.stream.Collectors.toSet());
        return facts.stream().filter(fact -> ids.contains(fact.getId())).toList();
    }

    /** The facts Boop was given, at most {@link #MAX_OFFERED_FACTS} (the facts-always order: strongest first). */
    static List<KnowledgeFactEntity> offeredFacts(List<KnowledgeFactEntity> promptFacts) {
        return promptFacts.size() > MAX_OFFERED_FACTS ? promptFacts.subList(0, MAX_OFFERED_FACTS) : promptFacts;
    }

    private static String message(List<RecalledMemoriesEnvelope.Item> memories, List<KnowledgeFactEntity> facts,
            String question, String answer) {
        StringBuilder out = new StringBuilder("Emlékek:\n");
        for (int i = 0; i < memories.size(); i++) {
            RecalledMemoriesEnvelope.Item item = memories.get(i);
            out.append('e').append(i + 1).append(". (").append(item.label())
                    .append(item.occurredOn() == null ? "" : ", " + item.occurredOn()).append(") ")
                    .append(item.gist()).append('\n');
        }
        out.append("\nTények:\n");
        for (int i = 0; i < facts.size(); i++) {
            out.append('t').append(i + 1).append(". ").append(facts.get(i).getFactText()).append('\n');
        }
        return out.append("\nKérdés: ").append(question).append("\n\nVálasz: ").append(answer).toString();
    }

    /** The handles in the reply, in order, inside the offered range, unique, capped per kind. */
    static Handles parse(String raw, int memoryCount, int factCount) {
        Set<Integer> memories = new LinkedHashSet<>();
        Set<Integer> facts = new LinkedHashSet<>();
        if (raw != null) {
            Matcher m = HANDLE.matcher(raw.toLowerCase(java.util.Locale.ROOT));
            while (m.find()) {
                int n = Integer.parseInt(m.group(2));
                if ("e".equals(m.group(1)) && n >= 1 && n <= memoryCount && memories.size() < MAX_MEMORIES) {
                    memories.add(n);
                } else if ("t".equals(m.group(1)) && n >= 1 && n <= factCount && facts.size() < MAX_FACTS) {
                    facts.add(n);
                }
            }
        }
        return new Handles(List.copyOf(memories), List.copyOf(facts));
    }
}
